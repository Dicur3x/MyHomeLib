"""Recover an unencrypted classic PDF whose cross-reference table was lost."""

from io import BytesIO
import mmap
import os
from pathlib import Path
import re
import shutil
import sys


MAX_SOURCE = 512 * 1024 * 1024
MAX_OBJECTS = 100_000
MAX_DICTIONARY = 128 * 1024
MAX_PAGES = 5000
PDF_SPACE = b'\x00\t\n\x0c\r '
OBJECT = re.compile(rb'(?m)^([1-9][0-9]{0,5})[ \t]+([0-9]{1,5})[ \t]+obj(?=[\x00\t\n\x0c\r <\[])')
STREAM = re.compile(rb'(?m)^stream[ \t]*\r?\n')
LENGTH = re.compile(rb'/Length\s+(\d{1,10})\b(?:\s+(\d{1,5})\s+R\b)?')
STRUCTURE = re.compile(rb'/Type\s*/(?:Catalog|Page|Pages)\b')
UNSUPPORTED = re.compile(rb'/Type\s*/(?:ObjStm|XRef|Sig)\b|/(?:Encrypt|Linearized|ByteRange)\b')
WARNING = 'Структура PDF восстановлена из сохранившихся объектов.'
WHEEL = Path(__file__).with_name('pdf-runtime') / 'pypdf.whl'


class InvalidStructure(Exception):
    pass


def read_objects(data, check):
    starts = []
    for match in OBJECT.finditer(data):
        starts.append(match)
        if len(starts) > MAX_OBJECTS:
            return None
        if check is not None and len(starts) % 512 == 0:
            check()
    locations, scalars, structures, streams = {}, {}, {}, []
    prefix_end = 0
    for index, match in enumerate(starts):
        if check is not None and index % 256 == 0:
            check()
        number, generation = map(int, match.groups())
        if number in locations or number > MAX_OBJECTS or generation >= 65535:
            return None
        start = match.end()
        end = starts[index + 1].start() if index + 1 < len(starts) else len(data)
        while end > start and data[end - 1] in PDF_SPACE:
            end -= 1
        if end - start < 6 or data[end - 6:end] != b'endobj':
            if index + 1 == len(starts):
                break  # Only the last object's bytes may end in mid-stream.
            return None
        prefix_end = end
        end -= 6
        header = data[start:min(end, start + MAX_DICTIONARY)]
        stream = STREAM.search(header)
        metadata = header[:stream.start()] if stream else header
        if UNSUPPORTED.search(metadata):
            return None
        locations[number] = (match.start(), generation)
        identity = (number, generation)
        if stream:
            length = LENGTH.search(metadata)
            if not length:
                return None
            while end > start and data[end - 1] in PDF_SPACE:
                end -= 1
            if data[end - 9:end] != b'endstream':
                return None
            streams.append((int(length[1]), int(length[2]) if length[2] is not None else None,
                            start + stream.end(), end - 9))
        elif len(metadata) < MAX_DICTIONARY:
            metadata = metadata.strip(PDF_SPACE)
            if metadata.isdigit() and len(metadata) <= 10:
                scalars[identity] = int(metadata)
            elif STRUCTURE.search(metadata):
                structures[identity] = metadata
        else:
            return None
    for length, generation, start, end in streams:
        length = length if generation is None else scalars.get((length, generation))
        if length is None or end - start - length not in (0, 1, 2):
            return None
        if data[start + length:end] not in (b'', b'\r', b'\n', b'\r\n'):
            return None
    return locations, structures, prefix_end


def page_tree(structures, locations, read_object, classes, check):
    ArrayObject, DictionaryObject, IndirectObject, NumberObject = classes
    class ReferencesOnly:
        strict = True

        def get_object(self, reference):
            raise InvalidStructure('Unexpected indirect lookup while checking the PDF page tree')

    context = ReferencesOnly()
    dictionaries = {}
    for identity, data in structures.items():
        try:
            value = read_object(BytesIO(data + b'\nendobj\n'), context)
        except ValueError as error:
            raise InvalidStructure('Invalid PDF dictionary') from error
        if not isinstance(value, DictionaryObject):
            return None
        dictionaries[identity] = value
    catalogs = [(identity, node) for identity, node in dictionaries.items() if node.get('/Type') == '/Catalog']
    if len(catalogs) != 1:
        return None
    catalog, root = catalogs[0]
    missing, visited = {}, set()
    page_number = 0

    def visit(reference, parent, depth):
        nonlocal page_number
        if check is not None:
            check()
        if not isinstance(reference, IndirectObject) or depth > 64:
            raise InvalidStructure('Invalid PDF page reference')
        identity = reference.idnum, reference.generation
        if identity in visited or len(visited) > 2 * MAX_PAGES:
            raise InvalidStructure('Repeated PDF page reference')
        visited.add(identity)
        node = dictionaries.get(identity)
        if node is None:
            if parent is None or identity[0] in locations or not 0 < identity[0] <= MAX_OBJECTS:
                raise InvalidStructure('Unresolved PDF page tree')
            page_number += 1
            missing[identity] = (parent, page_number)
            return 1
        if parent is not None:
            declared = node.get('/Parent')
            if not isinstance(declared, IndirectObject) or (declared.idnum, declared.generation) != parent:
                raise InvalidStructure('Incorrect PDF page parent')
        if node.get('/Type') == '/Page' and parent is not None:
            if '/Kids' in node:
                raise InvalidStructure('Invalid PDF page')
            page_number += 1
            return 1
        children, count = node.get('/Kids'), node.get('/Count')
        if node.get('/Type') != '/Pages' or not isinstance(children, ArrayObject) or not (
                isinstance(count, NumberObject) and 0 < len(children) <= count <= MAX_PAGES):
            raise InvalidStructure('Invalid PDF page subtree')
        actual = sum(visit(child, identity, depth + 1) for child in children)
        if actual != count:
            raise InvalidStructure('Unverified PDF page numbers')
        return actual

    count = visit(root.get('/Pages'), None, 0)
    if len(missing) >= count:
        return None
    if len({number for number, _ in missing}) != len(missing):
        return None
    return catalog, count, missing


def write_copy(original, destination, prefix_end, locations, catalog, count, missing, check):
    numbers = sorted(page for _, page in missing.values())
    with destination.open('xb') as output:
        try:
            remaining = prefix_end
            while remaining:
                if check is not None:
                    check()
                block = original.read(min(remaining, 1024 * 1024))
                if not block:
                    raise OSError('PDF changed during recovery')
                output.write(block)
                remaining -= len(block)
            output.write(b'\n')
            for (ident, generation), ((parent, parent_generation), _) in missing.items():
                locations[ident] = (output.tell(), generation)
                output.write(f'{ident} {generation} obj\n<< /Type /Page /Parent {parent} {parent_generation} R '
                             '/MediaBox [0 0 595 842] /Resources << >> >>\nendobj\n'.encode('ascii'))
            xref = output.tell()
            count_objects = max(locations) + 1
            output.write(f'xref\n0 {count_objects}\n'.encode('ascii'))
            for number in range(count_objects):
                entry = locations.get(number)
                output.write(b'%010d %05d n \n' % entry if entry else b'0000000000 65535 f \n')
            root, generation = catalog
            marks = ','.join(map(str, numbers))
            output.write(f'trailer\n<< /Size {count_objects} /Root {root} {generation} R >>\n'
                         f'% HomeLibre PDF recovery: {count};{marks}\nstartxref\n{xref}\n%%EOF\n'.encode('ascii'))
        except BaseException:
            output.close()
            destination.unlink(missing_ok=True)
            raise


def prepare(source, destination, check=None, *, wheel=WHEEL):
    """Return the checked page count and missing ordinals, or leave no output."""
    if not wheel.is_file() or not 32 < source.stat().st_size <= MAX_SOURCE:
        return None
    sys.path.insert(0, str(wheel))
    try:
        from pypdf.errors import PyPdfError
        from pypdf.generic import ArrayObject, DictionaryObject, IndirectObject, NumberObject, read_object
    except ImportError:
        return None
    finally:
        sys.path.pop(0)
    try:
        with source.open('rb') as stream:
            original = os.fstat(stream.fileno())
            if not 32 < original.st_size <= MAX_SOURCE:
                return None
            with mmap.mmap(stream.fileno(), 0, access=mmap.ACCESS_READ) as data:
                if not re.match(rb'%PDF-1\.[0-7][\r\n]', data) or data.find(b'startxref') >= 0:
                    return None
                if not (objects := read_objects(data, check)):
                    return None
                locations, structures, prefix_end = objects
                if not (tree := page_tree(structures, locations, read_object,
                                          (ArrayObject, DictionaryObject, IndirectObject, NumberObject), check)):
                    return None
            catalog, count, missing = tree
            if shutil.disk_usage(destination.parent).free <= prefix_end + 4 * 1024 * 1024:
                return None
            write_copy(stream, destination, prefix_end, locations, catalog, count, missing, check)
            copied = os.fstat(stream.fileno())
            if (copied.st_size, copied.st_mtime_ns) != (original.st_size, original.st_mtime_ns):
                destination.unlink(missing_ok=True)
                return None
        return count, {number for _, number in missing.values()}
    except (OSError, InvalidStructure, PyPdfError, RecursionError, MemoryError):
        return None


if __name__ == '__main__':
    if prepare(Path(sys.argv[1]), Path(sys.argv[2])) is None:
        sys.exit(1)
