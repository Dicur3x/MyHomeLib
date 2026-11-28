"""Incremental, source-preserving collection packing (optional HomeLib module).

The application supplies an immutable SQLite plan, never a live user database.
The default preserves book bytes. Optional illustration profiles use the
HomeLibre export processor for FB2 and EPUB and can reduce layered DjVu scans.
"""
from __future__ import annotations

import argparse
import base64
import binascii
from collections import Counter
from contextlib import closing, contextmanager
from dataclasses import asdict, dataclass
import hashlib
import importlib.util
import json
import mmap
import os
from pathlib import Path
import re
import shutil
import sqlite3
import struct
import subprocess
import tempfile
import time
import uuid
from xml.parsers import expat
import zipfile
import zlib

API_VERSION = 1
MAX_BOOK = 512 * 1024 * 1024
MAX_IMAGE_BOOK = 64 * 1024 * 1024
MAX_SOURCE_BOOKS = 100000
BLOCK = 256 * 1024
ARCHIVE_SUFFIXES = {'.zip', '.7z', '.rar', '.tar', '.gz', '.bz2', '.xz'}
TEXT_SUFFIXES = {'.fb2', '.txt', '.rtf', '.html', '.htm', '.xml', '.md', '.csv'}
ADAPTIVE_PPMD_SUFFIXES = {'.xhtml', '.shtml', '.mht', '.mhtml', '.markdown', '.mobi', '.azw3', '.pdb'}
ADAPTIVE_LZMA_SUFFIXES = {'.doc', '.dot', '.ppt', '.pps', '.pot', '.xls', '.xlt', '.rgo', '.tif', '.tiff'}
ADAPTIVE_COMPRESSION_LIMIT = 64 * 1024 * 1024
IMAGE_SUFFIXES = {'.fb2', '.epub', '.docx', '.odt', '.cbz'}
DJVU_SUFFIXES = {'.djvu', '.djv', '.dju', '.djm', '.djvm'}
IMAGE_ENGINES = ('illustrations-ppmd', 'illustrations-gray-ppmd')
JPEG_XL_ENGINE = 'jpeg-xl-7z'
FB2_NAMESPACE = 'http://www.gribuser.ru/xml/fictionbook/2.0|'
XLINK_HREF = 'http://www.w3.org/1999/xlink|href'
EPUB_IMAGE_INDEX = 'FLibraryImageIndex.json'
MAX_EPUB_IMAGE_INDEX = 1024 * 1024
SEVENZIP_MAGIC = b"7z\xbc\xaf'\x1c"
PACKED_PDF_MAGIC = b'HLPDFXL1'
PACKED_PDF_HEADER = struct.Struct('<8sI32sI')
PACKED_PDF_PART = struct.Struct('<III')
PDF_JPEG_MIN = 32 * 1024
PDF_JPEG_MAX = 16 * 1024 * 1024
PDF_JPEG_LIMIT = 256
PDF_MAP_LIMIT = 128 * 1024 * 1024
PDF_WHITESPACE = b'\x00\t\n\f\r '
PDF_JPEG_STREAM = re.compile(rb'(?<=[\x00\t\n\f\r >])stream(?:\r\n|[\r\n])(?=\xff\xd8\xff)')
DJVU_LIMIT = 128 * 1024 * 1024
DJVU_MIN_SAVINGS = 16 * 1024
DJVU_MIN_BACKGROUND_SLICES = 87


class PackingError(ValueError):
    pass


class Canceled(PackingError):
    pass


@dataclass
class Result:
    sources: int = 0
    reused: int = 0
    books: int = 0
    input_bytes: int = 0
    output_bytes: int = 0
    opaque_sources: int = 0
    image_books_optimized: int = 0
    image_books_skipped: int = 0
    generation: str = ''


def canonical(path):
    return os.path.normcase(os.path.realpath(path))


@contextmanager
def process_working_directory(path):
    """Use a temporary directory junction when CreateProcess cannot use cwd.

    The alias contains no book copy. Its handle prevents replacement while the
    child runs. Windows deletes only this reparse point when the handle closes,
    including process termination, without relying on Python's finally block.
    """
    if path is None or os.name != 'nt' or len(os.path.abspath(path)) < 248:
        yield path
        return
    import ctypes
    from ctypes import wintypes
    target = Path(path).resolve(strict=True)
    parent = target
    while len(str(parent)) > 160:
        parent = parent.parent
    alias = Path(tempfile.mkdtemp(prefix='HomeLibre-cwd-', dir=parent))
    owned = alias.stat(follow_symlinks=False)
    kernel = ctypes.WinDLL('kernel32', use_last_error=True)
    create = kernel.CreateFileW
    create.argtypes = [wintypes.LPCWSTR, wintypes.DWORD, wintypes.DWORD, wintypes.LPVOID,
                       wintypes.DWORD, wintypes.DWORD, wintypes.HANDLE]
    create.restype = wintypes.HANDLE
    control = kernel.DeviceIoControl
    control.argtypes = [wintypes.HANDLE, wintypes.DWORD, wintypes.LPVOID, wintypes.DWORD,
                        wintypes.LPVOID, wintypes.DWORD, ctypes.POINTER(wintypes.DWORD), wintypes.LPVOID]
    control.restype = wintypes.BOOL
    close = kernel.CloseHandle
    close.argtypes, close.restype = [wintypes.HANDLE], wintypes.BOOL
    # DELETE access + FILE_FLAG_DELETE_ON_CLOSE apply to the opened reparse
    # point, never its target (FILE_FLAG_OPEN_REPARSE_POINT). Denying delete
    # sharing pins its identity until the child and this lease are finished.
    handle = create(str(alias), 0x40010000, 3, None, 3, 0x06200000, None)
    if handle == wintypes.HANDLE(-1).value:
        error = ctypes.WinError(ctypes.get_last_error())
        current = alias.stat(follow_symlinks=False)
        if (current.st_dev, current.st_ino) != (owned.st_dev, owned.st_ino):
            raise PackingError('Временный путь архиватора изменился; очистка остановлена.') from error
        os.rmdir(alias)
        raise error
    try:
        current = alias.stat(follow_symlinks=False)
        if (current.st_dev, current.st_ino) != (owned.st_dev, owned.st_ino):
            raise PackingError('Временный путь архиватора изменился; обработка остановлена.')
        value = str(target)
        native = '\\??\\UNC\\' + value[2:] if value.startswith('\\\\') else '\\??\\' + value
        substitute, display = native.encode('utf-16-le'), str(target).encode('utf-16-le')
        paths = substitute + b'\0\0' + display + b'\0\0'
        body = struct.pack('<HHHH', 0, len(substitute), len(substitute) + 2, len(display)) + paths
        data = struct.pack('<IHH', 0xA0000003, len(body), 0) + body
        buffer, returned = ctypes.create_string_buffer(data), wintypes.DWORD()
        if not control(handle, 0x900A4, buffer, len(data), None, 0, ctypes.byref(returned), None):
            raise ctypes.WinError(ctypes.get_last_error())
        if alias.resolve(strict=True) != target:
            raise PackingError('Временный путь архиватора не соответствует рабочей папке.')
        yield str(alias)
    finally:
        if not close(handle):
            raise ctypes.WinError(ctypes.get_last_error())


def digest_file(path, check=lambda: None):
    digest = hashlib.sha256()
    with Path(path).open('rb') as stream:
        while chunk := stream.read(BLOCK):
            check()
            digest.update(chunk)
    return digest.hexdigest()


def book_signature(path, check):
    digest, crc, size = hashlib.sha256(), 0, 0
    with Path(path).open('rb') as stream:
        while chunk := stream.read(BLOCK):
            check(); digest.update(chunk); crc = zlib.crc32(chunk, crc); size += len(chunk)
    return dict(payload_sha256=digest.hexdigest(), payload_crc32=crc, payload_size=size)


def is_zip_container(path):
    # is_zipfile also accepts ZIP data embedded in another file. A stored 7z
    # member can be an entire EPUB ZIP; its primary container still wins.
    with Path(path).open('rb') as stream:
        if stream.read(len(SEVENZIP_MAGIC)) == SEVENZIP_MAGIC:
            return False
    return zipfile.is_zipfile(path)


def atomic_json(path, value, replace=True):
    path = Path(path)
    partial = path.with_name(path.name + '.' + uuid.uuid4().hex + '.partial')
    try:
        with partial.open('x', encoding='utf-8') as stream:
            json.dump(value, stream, ensure_ascii=False, indent=2)
            stream.write('\n')
            stream.flush()
            os.fsync(stream.fileno())
        if replace:
            os.replace(partial, path)
        elif os.name == 'nt':
            os.rename(partial, path)
        else:
            os.link(partial, path)
    finally:
        partial.unlink(missing_ok=True)


def checked_relative(root, name):
    value = Path(name)
    if value.is_absolute() or value.drive or not name or any(p in ('..', '') for p in value.parts):
        raise PackingError('Недопустимый путь в журнале сжатия.')
    target = Path(root) / value
    if os.path.commonpath([canonical(root), canonical(target)]) != canonical(root):
        raise PackingError('Путь выходит за папку сжатой копии.')
    return target


def book_location(archive, item):
    folder = str(Path(archive).parent) + os.sep if item.get('fbd') or item.get('loose') else archive
    return folder, item['filename'], item['ext'], item['inside_no']


def catalogue_book_size(item, engine):
    # A separated JPEG XL payload is a storage surrogate. Its size must not
    # replace the size of the complete book reconstructed by the reader.
    size = item.get('book_size')
    if size is None and not (engine == JPEG_XL_ENGINE and item.get('image_result') == 'optimized'):
        size = item.get('payload_size')
    # Old byte-exact/opaque journal entries have no per-book measurement.
    # NULL keeps the existing catalogue size instead of inventing one.
    if size is not None and (type(size) is not int or not 0 <= size <= 2**63 - 1):
        raise PackingError('Некорректный размер книги в журнале сжатия.')
    return size


def can_stage_extension(extension):
    # The generated member starts with 32 ASCII characters. Allow unusual
    # catalogue extensions as long as the resulting Windows filename is safe.
    return (len(extension.encode('utf-16-le')) <= 2 * (255 - 32) and
            not extension.endswith(('.', ' ')) and
            not any(ord(char) < 32 or char in '<>:"/\\|?*' for char in extension))


def copy_exact(source, target, check):
    digest = hashlib.sha256()
    with Path(source).open('rb') as reader, Path(target).open('xb') as writer:
        while chunk := reader.read(BLOCK):
            check()
            digest.update(chunk)
            writer.write(chunk)
        writer.flush()
        os.fsync(writer.fileno())
    return digest.hexdigest()


def reserve_space(directory, bytes_needed):
    # Leave room for the OS and other applications even when a book workspace
    # is on another drive. Never use the last free megabytes as working space.
    if os.name == 'nt':
        system_root = os.environ.get('SystemDrive', 'C:') + '\\'
        if shutil.disk_usage(system_root).free < 8 * 1024**3:
            raise PackingError('Недостаточно свободного места на системном диске: осталось меньше 8 ГБ. Обработка остановлена; освободите место или перенесите временные данные.')
    if shutil.disk_usage(directory).free < bytes_needed + 512 * 1024 * 1024:
        raise PackingError('Недостаточно свободного места в выбранной папке для текущего архива. Исходники сохранены; готовые архивы доступны для продолжения.')


@contextmanager
def temporary_work_directory(parent, prefix):
    parent = Path(parent).resolve(strict=True)
    reserve_space(parent, 0)
    directory = Path(tempfile.mkdtemp(prefix=prefix, dir=parent))
    owned = directory.resolve(strict=True)
    identity = directory.stat(follow_symlinks=False)
    try:
        yield directory
    finally:
        for attempt in range(6):
            # Never follow a replaced directory/junction during cleanup.
            try:
                current = directory.stat(follow_symlinks=False)
            except FileNotFoundError:
                break
            if (directory.resolve() != owned or directory.parent != parent or
                    (current.st_dev, current.st_ino) != (identity.st_dev, identity.st_ino)):
                raise PackingError('Временная папка изменила расположение; автоматическая очистка остановлена.')
            try:
                shutil.rmtree(directory)
                break
            except OSError as error:
                # After a cancelled external process has exited, Windows can
                # briefly retain its working-directory handle. Retry only that
                # bounded sharing/access failure; retain persistent errors.
                if getattr(error, 'winerror', None) not in (5, 32, 33) or attempt == 5:
                    raise
                time.sleep(.05 * (attempt + 1))


class SevenZip:
    def __init__(self, executable, check):
        self.executable = Path(executable).absolute()
        if not self.executable.is_file():
            raise PackingError('Для упаковки нужен компонент 7-Zip.')
        self.check = check

    def run(self, arguments, cwd=None, output=None, limit=MAX_BOOK):
        self.check()
        arguments = list(arguments)
        if not any(argument.lower().startswith('-scc') for argument in arguments[1:]):
            arguments.insert(1, '-sccUTF-8')
        # File-backed output is bounded and avoids pipe deadlock. Temporary
        # data lives on the selected destination drive, never in the C: cache.
        with tempfile.TemporaryFile(dir=cwd) as log, process_working_directory(cwd) as child_cwd:
            process = subprocess.Popen(
                [str(self.executable), *arguments], cwd=child_cwd,
                stdin=subprocess.DEVNULL, stdout=output if output is not None else log, stderr=log,
                creationflags=getattr(subprocess, 'CREATE_NO_WINDOW', 0),
            )
            started = time.monotonic()
            try:
                while process.poll() is None:
                    self.check()
                    if time.monotonic() - started > 3600:
                        raise PackingError('Обработка одного архива превысила час.')
                    if os.fstat(log.fileno()).st_size > 4 * 1024 * 1024:
                        raise PackingError('Слишком большой отчёт архиватора.')
                    if output is not None and os.fstat(output.fileno()).st_size > limit:
                        raise PackingError(f'Извлечённые данные превышают допустимый размер {limit // (1024 * 1024)} МБ.')
                    time.sleep(.05)
                if process.returncode:
                    log.seek(0)
                    detail = log.read(3000).decode('utf-8', 'replace')
                    raise PackingError('Архиватор не смог обработать книгу: ' + detail)
            finally:
                if process.poll() is None:
                    process.kill()
                process.wait()
        self.check()

    def extract(self, archive, member, target, work):
        with target.open('xb') as output:
            self.run(['x', '-so', '-spd', '-ssc', '-y', '--', str(archive), member], cwd=work, output=output)
        if target.stat().st_size > MAX_BOOK:
            raise PackingError('Одна книга превышает допустимый размер 512 МБ.')
        if target.stat().st_size == 0:
            raise PackingError('Книга не найдена в архиве или пуста: ' + member)

    def flibrary_image_index(self, archive, stage):
        with tempfile.TemporaryFile(dir=stage) as output:
            self.run(['e', '-so', '-y', str(archive), '-ir!' + EPUB_IMAGE_INDEX],
                     cwd=stage, output=output, limit=MAX_EPUB_IMAGE_INDEX)
            output.seek(0)
            return output.read(MAX_EPUB_IMAGE_INDEX + 1)

    def pack(self, stage, target, names_by_method):
        for method, names in names_by_method.items():
            if not names:
                continue
            listing = stage.parent / 'entries.txt'
            listing.write_text('\n'.join(names) + '\n', encoding='utf-8')
            # Independent ZIP members preserve random access; no solid blocks.
            # Upstream ZIP PPMd defaults keep the decoder's memory modest.
            options = ['-mx=0'] if method == 'Copy' else []
            self.run(['a', '-tzip', '-mm=' + method, '-mmt=2', '-scsUTF-8', '-y',
                      *options, str(target), '@' + str(listing)], cwd=stage)

    def pack_separated(self, stage, target, names):
        if names:
            listing = stage.parent / 'entries.txt'
            listing.write_text('\n'.join(names) + '\n', encoding='utf-8')
            self.run(['a', '-t7z', '-m0=LZMA2', '-md=16m', '-ms=off', '-mmt=2',
                      '-scsUTF-8', '-y', str(target), '@' + str(listing)], cwd=stage)


def pdf_jpeg_ranges(pdf, check):
    """Find directly stored JPEG streams without interpreting PDF objects."""
    offset = 0
    for _ in range(PDF_JPEG_LIMIT):
        check()
        match = PDF_JPEG_STREAM.search(pdf, offset)
        if match is None:
            break
        start = offset = match.end()
        terminator = pdf.find(b'endstream', start, start + PDF_JPEG_MAX + 32)
        if terminator < 0:
            continue
        tail = pdf[max(start, terminator - 32):terminator]
        trimmed = tail.rstrip(PDF_WHITESPACE)
        end = terminator - (len(tail) - len(trimmed))
        if PDF_JPEG_MIN <= end - start <= PDF_JPEG_MAX and trimmed.endswith(b'\xff\xd9'):
            yield start, end
            offset = terminator + len(b'endstream')


def iff_chunks(data, start, end, check):
    while start < end:
        check()
        if end - start < 8:
            raise ValueError('truncated IFF header')
        size = struct.unpack_from('>I', data, start + 4)[0]
        payload = start + 8
        limit = payload + size
        if limit > end:
            raise ValueError('truncated IFF payload')
        yield data[start:start + 4], payload, limit
        start = limit + (size & 1)


def djvu_page_refinement(data, start, end, check):
    chunks = iff_chunks(data, start, end, check)
    info = next(chunks, None)
    if info is None or info[0] != b'INFO' or info[2] - info[1] < 10:
        return None
    width, height = struct.unpack_from('>HH', data, info[1])
    wavelets = []
    has_mask = False
    for kind, payload, limit in chunks:
        if kind == b'Sjbz':
            if has_mask or limit == payload:
                return None
            has_mask = True
        elif kind == b'BG44':
            if len(wavelets) == 256:
                return None
            wavelets.append((payload, limit))
        elif kind in (b'BGjp', b'BG2k', b'HLbg'):
            # Another background representation, or an already optimized page.
            return None
    if not has_mask or len(wavelets) < 2:
        return None
    first, limit = wavelets[0]
    if limit - first < 9 or data[first + 2] & 0x7f != 1:
        return None
    bg_width, bg_height = struct.unpack_from('>HH', data, first + 4)
    if not (0 < bg_width <= (width + 1) // 2 and 0 < bg_height <= (height + 1) // 2):
        return None
    slices = 0
    for serial, (payload, limit) in enumerate(wavelets):
        if limit - payload < 3 or data[payload] != serial or not data[payload + 1]:
            return None
        slices += data[payload + 1]
    payload, limit = wavelets[-1]
    if slices - data[payload + 1] < DJVU_MIN_BACKGROUND_SLICES:
        return None
    return payload - 8, payload, limit


def djvu_refinements(data, check, pages=None):
    if data[:8] != b'AT&TFORM' or len(data) < 16:
        return []
    try:
        form, = iff_chunks(data, 4, len(data), check)
        _, payload, limit = form
        kind = data[payload:payload + 4]
        if kind == b'DJVU':
            region = djvu_page_refinement(data, payload + 4, limit, check)
            if region and pages is not None:
                pages.append((1, *struct.unpack_from('>HH', data, payload + 12)))
            return [region] if region else []
        if kind != b'DJVM':
            return []
        components = iff_chunks(data, payload + 4, limit, check)
        directory = next(components, None)
        if not directory or directory[0] != b'DIRM' or directory[2] - directory[1] < 3:
            return []
        start, end = directory[1:]
        if data[start] != 0x81:  # Bundled DjVu 3, directory version 1.
            return []
        count = struct.unpack_from('>H', data, start + 1)[0]
        if count == 0 or start + 3 + count * 4 >= end:
            return []
        directory_order = [struct.unpack_from('>I', data, offset)[0]
                           for offset in range(start + 3, start + 3 + count * 4, 4)]
        offsets = set(directory_order)
        if len(offsets) != count:
            return []
        ranges = []
        page_shapes = {}
        for chunk, start, end in components:
            if chunk == b'FORM':
                offsets.remove(start - 8)
                if data[start:start + 4] == b'DJVU':
                    region = djvu_page_refinement(data, start + 4, end, check)
                    if pages is not None:
                        page_shapes[start - 8] = struct.unpack_from('>HH', data, start + 12) if region else None
                    if region:
                        ranges.append(region)
        if offsets:
            return []
        if pages is not None:
            # Logical page order comes from DIRM. Dictionaries do not occupy page numbers.
            ordered = (page_shapes[key] for key in directory_order if key in page_shapes)
            pages.extend((number, *shape) for number, shape in enumerate(ordered, 1) if shape)
        return ranges
    except Canceled:
        raise
    except (KeyError, struct.error, ValueError):
        return []


def djvu_blocks(data, start, end):
    for offset in range(start, end, BLOCK):
        yield data[offset:min(offset + BLOCK, end)]


def djvu_candidate_blocks(data, ranges):
    start = 0
    zeroes = bytes(BLOCK)
    for header, payload, end in ranges:
        yield from djvu_blocks(data, start, header)
        # IFF permits readers to skip unrecognized chunks. Retaining the
        # length keeps DIRM offsets, page metadata and other chunks intact.
        yield b'HLbg' + data[header + 4:payload]
        for offset in range(payload, end, BLOCK):
            yield zeroes[:min(BLOCK, end - offset)]
        start = end
    yield from djvu_blocks(data, start, len(data))


def deflate_size(blocks, check, output=None):
    encoder = zlib.compressobj(wbits=-15)
    size = 0
    for block in blocks:
        check()
        size += len(encoder.compress(block))
        if output is not None:
            output.write(block)
    return size + len(encoder.flush())


def write_pdf_range(pdf, output, start, end, check):
    for offset in range(start, end, BLOCK):
        check()
        output.write(pdf[offset:min(end, offset + BLOCK)])


def run_bounded_codec(executable, arguments, directory, output, limit, check, timeout=60):
    check()
    with process_working_directory(directory) as child_cwd, subprocess.Popen([str(executable), *arguments], cwd=child_cwd,
                          stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                          creationflags=getattr(subprocess, 'CREATE_NO_WINDOW', 0)) as process:
        started = time.monotonic()
        try:
            while process.poll() is None:
                check()
                if (time.monotonic() - started > timeout or
                        (output.exists() and output.stat().st_size > limit)):
                    return False
                time.sleep(.025)
            check()
            return process.returncode == 0 and output.is_file() and output.stat().st_size <= limit
        finally:
            if process.poll() is None:
                process.kill()
            process.wait()

class JpegXL:
    def __init__(self, encoder, decoder, check, reader_fb2_namespaces=False):
        self.encoder = Path(encoder).absolute() if encoder else None
        self.decoder = Path(decoder).absolute() if decoder else None
        if not all(tool and tool.is_file() for tool in (self.encoder, self.decoder)):
            raise PackingError('Для этого режима нужен JPEG XL с кодировщиком и декодером.')
        self.check = check
        self.reader_fb2_namespaces = reader_fb2_namespaces is True

    def encode(self, image, directory):
        if len(image) > 16 * 1024 * 1024 or not image.startswith(b'\xff\xd8\xff'):
            return None
        original, encoded, restored = (directory / name for name in ('input.jpg', 'output.jxl', 'decoded.jpg'))
        try:
            original.write_bytes(image)
            if not run_bounded_codec(self.encoder, ['input.jpg', 'output.jxl', '-e', '3', '--num_threads=1'],
                            directory, encoded, len(image) - 1, self.check):
                return None
            if not run_bounded_codec(self.decoder, ['output.jxl', 'decoded.jpg', '--reconstruct_jpeg', '--num_threads=1'],
                            directory, restored, len(image), self.check) or restored.read_bytes() != image:
                return None
            return encoded.read_bytes()
        finally:
            for file in (original, encoded, restored):
                file.unlink(missing_ok=True)

    def pack_pdf(self, source, target, scratch, original_sha256):
        size = source.stat().st_size
        if not PDF_JPEG_MIN <= size <= PDF_MAP_LIMIT:
            return False
        with source.open('rb') as stream:
            if stream.read(5) != b'%PDF-':
                return False
            # Map rather than copy the complete PDF into the 32-bit worker.
            try:
                pdf = mmap.mmap(stream.fileno(), 0, access=mmap.ACCESS_READ)
            except OSError:
                return False
            with pdf:
                with target.open('xb') as output:
                    output.write(PACKED_PDF_HEADER.pack(PACKED_PDF_MAGIC, size,
                                                       bytes.fromhex(original_sha256), 0))
                    copied, count = 0, 0
                    for start, end in pdf_jpeg_ranges(pdf, self.check):
                        encoded = self.encode(pdf[start:end], scratch)
                        if encoded is None:
                            continue
                        output.write(PACKED_PDF_PART.pack(start - copied, len(encoded), end - start))
                        write_pdf_range(pdf, output, copied, start, self.check)
                        output.write(encoded)
                        copied = end
                        count += 1
                    if count:
                        write_pdf_range(pdf, output, copied, size, self.check)
                        output.seek(0)
                        output.write(PACKED_PDF_HEADER.pack(PACKED_PDF_MAGIC, size,
                                                           bytes.fromhex(original_sha256), count))
        if count and target.stat().st_size < size:
            return True
        target.unlink()
        return False

    def separate_fb2(self, source, destination, scratch):
        data = source.read_bytes()
        # Use Expat to locate only direct binary children. Copy the untouched
        # XML bytes so the body, namespaces, comments and inline assets survive.
        parser = expat.ParserCreate(namespace_separator='|')
        stack, binaries, covers, used_ids = [], [], set(), Counter()
        root_end = None

        def start(name, attrs):
            self.check()
            if 'id' in attrs:
                used_ids[attrs['id'].casefold()] += 1
            if name == FB2_NAMESPACE + 'image' and FB2_NAMESPACE + 'coverpage' in stack:
                covers.add(attrs.get(XLINK_HREF, '').lstrip('#').casefold())
            if (stack == [FB2_NAMESPACE + 'FictionBook'] and name == FB2_NAMESPACE + 'binary' and
                    set(attrs) == {'id', 'content-type'} and attrs['content-type'].lower() in ('image/jpeg', 'image/jpg') and
                    re.fullmatch(r'[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,127}', attrs['id'])):
                binaries.append([attrs['id'], parser.CurrentByteIndex, None])
            stack.append(name)

        def end(name):
            nonlocal root_end
            if len(stack) == 1:
                root_end = parser.CurrentByteIndex
            if (len(stack) == 2 and name == FB2_NAMESPACE + 'binary' and binaries and binaries[-1][2] is None):
                binaries[-1][2] = parser.CurrentByteIndex
            stack.pop()

        parser.StartElementHandler, parser.EndElementHandler = start, end
        def reject_doctype(*_):
            raise expat.ExpatError('Unsupported FB2 document type')
        parser.StartDoctypeDeclHandler = reject_doctype
        try:
            parser.Parse(data, True)
        except (expat.ExpatError, LookupError):
            return {}
        # Expat has already checked names and namespaces. Locate the exact
        # qualified tags in the source instead of assuming an unprefixed FB2.
        root_close = re.compile(rb'</(?:[^\s<>/:]+:)?FictionBook[\t\r\n ]*>')
        closing = root_close.match(data, root_end) if root_end is not None else None
        if closing is None or data[closing.end():].strip():
            return {}
        # Older hosts can install a newer Python module independently. Only a
        # reader that advertises qualified FB2 reconstruction may strip these.
        if not self.reader_fb2_namespaces and closing[0] != b'</FictionBook>':
            return {}
        binary_open = re.compile(rb'<((?:[^\s<>/:]+:)?binary)(?=[\t\r\n />])')
        binary_close = re.compile(rb'</((?:[^\s<>/:]+:)?binary)[\t\r\n ]*>')
        images, cursor = {}, 0
        with destination.open('xb') as output:
            for identity, begin, end_at in binaries:
                self.check()
                if (identity.casefold() in covers or identity.casefold() == 'cover' or
                        used_ids[identity.casefold()] != 1 or end_at is None):
                    continue
                opening, closing = binary_open.match(data, begin, end_at), binary_close.match(data, end_at)
                if opening is None or closing is None or opening[1] != closing[1]:
                    continue
                body_at = data.find(b'>', begin, end_at)
                if body_at < 0:
                    continue
                content = data[body_at + 1:end_at]
                if not re.fullmatch(rb'[a-zA-Z0-9+/=\r\n\t ]+', content):
                    continue
                try:
                    image = base64.b64decode(b''.join(content.split()), validate=True)
                except binascii.Error:
                    continue
                encoded = self.encode(image, scratch)
                if encoded is not None:
                    images[identity] = encoded
                    output.write(data[cursor:begin])
                    cursor = closing.end()
            output.write(data[cursor:])
        if images:
            remaining = destination.read_bytes()
            if any(b'id="' + identity.encode('ascii') + b'"' in remaining for identity in images):
                return {}
        return images

    def separate_epub(self, source, destination, scratch):
        if not is_zip_container(source):
            return {}
        with zipfile.ZipFile(source) as archive:
            entries = archive.infolist()
            names = {entry.filename.casefold() for entry in entries}
            if (len(names) != len(entries) or 'meta-inf/container.xml' not in names or
                    any(name.endswith(EPUB_IMAGE_INDEX.casefold()) for name in names) or
                    names.intersection({'meta-inf/encryption.xml', 'meta-inf/signatures.xml'}) or
                    sum(entry.file_size for entry in entries) > MAX_IMAGE_BOOK or
                    any(entry.flag_bits & 1 or '\\' in entry.filename or ':' in entry.filename or
                        any(part in ('', '.', '..') for part in entry.filename.rstrip('/').split('/'))
                        for entry in entries)):
                return {}
            if archive.read('mimetype') != b'application/epub+zip':
                return {}
            images, index = {}, []
            with zipfile.ZipFile(destination, 'x') as stripped:
                for entry in entries:
                    self.check()
                    data = archive.read(entry)
                    if Path(entry.filename).suffix.lower() in ('.jpeg', '.jpg'):
                        encoded = self.encode(data, scratch)
                        if encoded is not None:
                            # Reserve zero for FLibrary's EPUB cover shortcut.
                            number = len(index) + 1
                            images[str(number)] = encoded
                            index.append(dict(id=entry.filename, num=number))
                            continue
                    stripped.writestr(entry, data)
                if index:
                    stripped.writestr(EPUB_IMAGE_INDEX, json.dumps(index, ensure_ascii=False), zipfile.ZIP_DEFLATED)
            return images

    def separate(self, source, destination, scratch):
        if source.stat().st_size > MAX_IMAGE_BOOK or source.suffix not in {'.fb2', '.epub'}:
            return {}
        try:
            if source.suffix == '.fb2':
                return self.separate_fb2(source, destination, scratch)
            return self.separate_epub(source, destination, scratch)
        except (zipfile.BadZipFile, KeyError, NotImplementedError):
            return {}


class Packer:
    def __init__(self, job, notify=lambda value: None, canceled=lambda: False):
        self.engine = job.get('engine')
        self.images = job.get('images', 'original')
        if job.get('version') != API_VERSION or self.engine not in ('reversible-ppmd', JPEG_XL_ENGINE, *IMAGE_ENGINES):
            raise PackingError('Неизвестная версия или режим сжатия коллекции.')
        if self.engine in ('reversible-ppmd', JPEG_XL_ENGINE) and self.images != 'original':
            raise PackingError('Этот режим сохраняет изображения без изменений. Для изменения качества нужен соответствующий режим сжатия.')
        if (self.engine in IMAGE_ENGINES and self.images not in ('balanced', 'economy', 'maximum')
                and not (self.engine == 'illustrations-gray-ppmd' and self.images == 'original')):
            raise PackingError('Выберите качество иллюстраций для сжатой копии.')
        self.grayscale = self.engine == 'illustrations-gray-ppmd'
        self.keep_loose = job.get('keep_loose') is True
        self.job, self.notify, self.canceled = job, notify, canceled
        self.root = Path(job['output']).absolute()
        self.plan = Path(job['plan']).absolute()
        self.dataset = job['dataset']
        if not isinstance(self.dataset, str) or not self.dataset or len(self.dataset) > 200:
            raise PackingError('Не задана исходная коллекция.')
        self.result = Result(generation=uuid.uuid4().hex)
        self.db = None
        self.started = time.monotonic()
        self.next_space_check = 0.0
        self.last_sent = 0.0
        self.last_event = None
        self.progress = {}
        self.seven = SevenZip(job['seven_zip'], self.check)
        self.jpeg_xl = JpegXL(job.get('jpeg_xl_encoder'), job.get('jpeg_xl_decoder'), self.check,
                             job.get('reader_fb2_namespaces')) if self.engine == JPEG_XL_ENGINE else None
        self.pack_pdf_jpeg_xl = self.jpeg_xl is not None and job.get('pdf_jpeg_xl') is True
        self.converter = None
        self.tools_root = Path(job.get('tools_root') or Path(__file__).resolve().parents[1]).resolve()

    def load_image_processor(self):
        script = self.tools_root / 'bookconvert' / 'convert_book.py'
        if not script.is_file() or not script.with_name('image_quality.py').is_file():
            raise PackingError('Для сжатия иллюстраций нужен модуль подготовки книг HomeLibre BookProcessing.')
        spec = importlib.util.spec_from_file_location('homelibre_pack_book_converter', script)
        converter = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(converter)
        image_processor_path = getattr(converter, 'image_processor_path', None)
        if image_processor_path is None:
            raise PackingError('Для сжатия иллюстраций обновите модуль подготовки книг HomeLibre BookProcessing.')
        tool = image_processor_path(self.tools_root)
        if not tool.is_file():
            raise PackingError('Для сжатия иллюстраций нужен модуль HomeLibre Images.')
        if self.images == 'maximum' or self.grayscale:
            capability = 'чёрно-белого режима' if self.grayscale else 'максимальной экономии'
            if getattr(converter, 'PACKING_IMAGE_API', 0) < (2 if self.grayscale else 1):
                raise PackingError(f'Для {capability} обновите модуль подготовки книг HomeLibre BookProcessing.')
            self.check()
            try:
                profiles = subprocess.run([str(tool), '--packing-image-profiles'],
                    capture_output=True, timeout=5, creationflags=getattr(subprocess, 'CREATE_NO_WINDOW', 0))
            except (OSError, subprocess.TimeoutExpired) as error:
                raise PackingError('Не удалось проверить модуль HomeLibre Images.') from error
            expected = {b'maximum'} if self.images == 'maximum' else set()
            if self.grayscale: expected.add(b'grayscale')
            if profiles.returncode or not expected.issubset(profiles.stdout.split()):
                raise PackingError(f'Для {capability} обновите модуль HomeLibre Images.')
            self.check()
        self.converter = converter

    def optimize_djvu(self, target, stage, entry, *, report_pages=False):
        size = target.stat().st_size
        if not 0 < size <= DJVU_LIMIT:
            return dict(image_result='skipped')
        candidate = stage / 'image-candidate.djvu'
        try:
            with target.open('rb') as stream, mmap.mmap(stream.fileno(), 0, access=mmap.ACCESS_READ) as data:
                pages = [] if report_pages else None
                ranges = djvu_refinements(data, self.check, pages)
                if sum(end - payload for _, payload, end in ranges) < DJVU_MIN_SAVINGS:
                    return {}
                reserve_space(stage, size)
                baseline = min(size, deflate_size(djvu_blocks(data, 0, size), self.check))
                if entry is not None:
                    baseline = min(baseline, entry.compress_size)
                with candidate.open('xb') as output:
                    packed = deflate_size(djvu_candidate_blocks(data, ranges), self.check, output)
                if baseline - packed < max(DJVU_MIN_SAVINGS, baseline // 100):
                    return {}
                original_sha256 = digest_file(target, self.check)
            candidate.replace(target)
            result = dict(image_result='optimized', original_sha256=original_sha256)
            if report_pages:
                result['djvu_pages'] = pages
            return result
        finally:
            candidate.unlink(missing_ok=True)

    def optimize_book(self, target, stage, entry=None, *, image_history=None, collect_image_history=False):
        if self.images == 'maximum' and target.suffix in DJVU_SUFFIXES:
            return self.optimize_djvu(target, stage, entry)
        if self.converter is None or target.suffix not in IMAGE_SUFFIXES:
            return {}
        size = target.stat().st_size
        if size > MAX_IMAGE_BOOK:
            return dict(image_result='skipped')
        self.check()
        converter = self.converter
        history_updates = []
        if collect_image_history and getattr(converter, 'PACKING_IMAGE_API', 0) < 3:
            raise PackingError('Для досжатия без повторной обработки изображений обновите HomeLibre BookProcessing.')
        def history_result(retained=False):
            if not history_updates: return {}
            report = history_updates[-1]
            return dict(image_outputs=report['retained_outputs' if retained else 'outputs'],
                        images_reused=report['reused'], images_processed=report['processed'])
        candidate = stage / ('image-candidate' + target.suffix)
        try:
            if converter.detect_input(target) != target.suffix:
                return dict(image_result='skipped')
            reserve_space(stage, 3 * size)
            history_options = (dict(packing_image_history=image_history, packing_image_report=history_updates.append)
                               if collect_image_history else {})
            convert = converter.convert_book
            if target.suffix in {'.docx', '.odt', '.cbz'}:
                convert = getattr(converter, 'compress_image_container', None)
                if not callable(convert) or getattr(converter, 'PACKING_IMAGE_API', 0) < 4:
                    raise PackingError('Для сжатия ODT, DOCX и CBZ обновите HomeLibre BookProcessing.')
            convert(target, candidate, image_quality=self.images,
                                   image_container='fb2-zip' if target.suffix == '.fb2' else None,
                                   tools_root=self.tools_root, cancel_check=self.check,
                                   packing_grayscale=self.grayscale and self.images != 'original',
                                   grayscale=self.grayscale and self.images == 'original', **history_options)
            self.check()
            if candidate.stat().st_size >= size:
                return history_result(retained=True)
            original_sha256 = digest_file(target, self.check)
            candidate.replace(target)
            return dict(image_result='optimized', original_sha256=original_sha256, **history_result())
        except converter.ComponentRequired as error:
            raise PackingError(str(error)) from error
        except (converter.ConversionError, binascii.Error, zipfile.BadZipFile) as error:
            return dict(image_result='skipped', image_reason=str(error)[:240])
        finally:
            candidate.unlink(missing_ok=True)

    def count_image_result(self, status):
        if status == 'optimized':
            self.result.image_books_optimized += 1
        elif status == 'skipped':
            self.result.image_books_skipped += 1

    def check(self):
        if self.canceled():
            raise Canceled('Сжатие отменено. Готовые архивы можно использовать при продолжении.')
        # Long archive operations and streaming copies still report activity.
        # The UI must not guess a percentage while 7-Zip is compressing.
        now = time.monotonic()
        if now >= self.next_space_check:
            directory = self.root
            while not directory.exists(): directory = directory.parent
            reserve_space(directory, 0)
            self.next_space_check = now+1
        if self.last_event is not None and now - self.last_sent >= 1.0:
            self.last_sent = now
            self.notify(dict(self.last_event, elapsed_seconds=now - self.started))

    def event(self, stage, **values):
        now = time.monotonic()
        previous = self.last_event
        self.last_event = dict(self.progress, stage=stage, **values,
                               elapsed_seconds=now - self.started)
        # Fast extraction can produce thousands of members per second. Keep
        # first/final updates and stage changes; do not flood the native pipe.
        if (stage == 'books' and previous is not None and previous['stage'] == stage
                and values.get('current', 0) < values.get('total', 0)
                and now - self.last_sent < .15):
            return
        self.last_sent = now
        self.notify(self.last_event.copy())

    def open(self):
        self.check()
        if self.root.exists() and not self.root.is_dir():
            raise PackingError('Путь сжатой копии не является папкой.')
        self.root.mkdir(parents=True, exist_ok=True)
        marker = self.root / 'HomeLibre-compressed.json'
        previous_marker = marker if marker.exists() else self.root / 'HomeLibRu-compressed.json'
        if previous_marker.exists():
            previous = json.loads(previous_marker.read_text(encoding='utf-8-sig'))
            if (previous.get('dataset'), previous.get('engine'), previous.get('version'),
                    previous.get('images', 'original')) != (self.dataset, self.engine, API_VERSION, self.images):
                raise PackingError('В этой папке другая коллекция или другие настройки сжатия. Выберите новую папку.')
            if previous_marker != marker:
                with self.lock():
                    if marker.is_file():
                        if json.loads(marker.read_text(encoding='utf-8-sig')) != previous:
                            raise PackingError('Настройки сжатой копии изменились во время проверки.')
                    else:
                        atomic_json(marker, previous, replace=False)
                    previous_marker.unlink(missing_ok=True)
        else:
            if any(self.root.iterdir()):
                raise PackingError('Для новой сжатой копии нужна пустая папка.')
            try:
                atomic_json(marker, dict(version=API_VERSION, dataset=self.dataset, engine=self.engine,
                                        images=self.images), replace=False)
            except FileExistsError as error:
                raise PackingError('Другая операция уже задала настройки для этой папки сжатой копии.') from error
    def open_journal(self):
        self.db = sqlite3.connect(self.root / 'packing.sqlite')
        self.db.execute('PRAGMA journal_mode=WAL')
        self.db.execute('PRAGMA synchronous=FULL')
        self.db.executescript('''
            CREATE TABLE IF NOT EXISTS sources(
                id TEXT PRIMARY KEY, stamp TEXT NOT NULL, folder TEXT NOT NULL,
                members TEXT NOT NULL, artifacts TEXT NOT NULL, input_bytes INTEGER NOT NULL,
                opaque INTEGER NOT NULL,source_hashes TEXT NOT NULL DEFAULT '[]');
            CREATE TABLE IF NOT EXISTS runs(
                id TEXT PRIMARY KEY, started TEXT NOT NULL, finished INTEGER NOT NULL DEFAULT 0);
            CREATE TABLE IF NOT EXISTS stages(path TEXT PRIMARY KEY,dataset TEXT NOT NULL);
            CREATE TABLE IF NOT EXISTS payloads(
                package TEXT PRIMARY KEY,folder TEXT NOT NULL UNIQUE,source_id TEXT NOT NULL,stamp TEXT NOT NULL,
                members TEXT NOT NULL,artifacts TEXT NOT NULL,input_bytes INTEGER NOT NULL,
                opaque INTEGER NOT NULL,source_hashes TEXT NOT NULL);
        ''')
        if 'source_hashes' not in {row[1] for row in self.db.execute('PRAGMA table_info(sources)')}:
            self.db.execute("ALTER TABLE sources ADD COLUMN source_hashes TEXT NOT NULL DEFAULT '[]'")
        # The latest source cache is replaceable; the immutable payload ledger
        # is not. An old registered catalogue may still reference an earlier
        # payload after a newer run was prepared but never applied.
        for row in self.db.execute('SELECT id,stamp,folder,members,artifacts,input_bytes,opaque,source_hashes FROM sources'):
            self.remember_payload(*row)
        self.db.execute('INSERT INTO runs(id,started) VALUES(?,datetime(\'now\'))', (self.result.generation,))
        self.db.commit()

    def remember_payload(self, identity, stamp, folder, members, artifacts, input_bytes, opaque, source_hashes):
        file = checked_relative(self.root, folder)
        package = str(file.parent.relative_to(self.root))
        if Path(package).parts[:1] != ('archives',) or len(Path(package).parts) != 3:
            raise PackingError('Некорректный пакет в журнале сжатия.')
        values = (folder, identity, stamp, members, artifacts, input_bytes, opaque, source_hashes)
        old = self.db.execute('SELECT folder,source_id,stamp,members,artifacts,input_bytes,opaque,source_hashes FROM payloads WHERE package=?', (package,)).fetchone()
        if old is not None and old != values:
            raise PackingError('Неизменяемый пакет в журнале сжатия был заменён.')
        self.db.execute('INSERT OR IGNORE INTO payloads VALUES(?,?,?,?,?,?,?,?,?)', (package, *values))

    def invalid_artifact(self, artifacts):
        if not artifacts:
            return ''
        for item in artifacts:
            self.check()
            file = checked_relative(self.root, item['path'])
            if not file.is_file():
                return item['path']
            stat = file.stat()
            if stat.st_size != item['size']:
                return item['path']
            if self.job.get('verify_outputs', False) or stat.st_mtime_ns != item.get('mtime_ns'):
                if digest_file(file, self.check) != item['sha256']:
                    return item['path']
        return None

    def retain_payloads(self, plan, mapping, payload_column):
        for (folder,) in plan.execute(f'SELECT DISTINCT {payload_column} FROM retained ORDER BY {payload_column}'):
            self.check()
            checked_relative(self.root, folder)
            row = self.db.execute('SELECT members,artifacts,input_bytes,opaque FROM payloads WHERE folder=?', (folder,)).fetchone()
            if row is None:
                raise PackingError('Готовый архив не найден в журнале сжатия: ' + folder)
            artifacts = json.loads(row[1])
            invalid = self.invalid_artifact(artifacts)
            if invalid is not None:
                raise PackingError('Ранее созданный архив или его иллюстрации не прошли проверку: ' +
                                   str(self.root / (invalid or folder)))
            members = {book_location(folder, item): item for item in json.loads(row[0]).values()}
            count = 0
            with mapping:
                for book in plan.execute(f'SELECT book_id,folder,filename,ext,inside_no FROM retained WHERE {payload_column}=? ORDER BY book_id', (folder,)):
                    self.check()
                    if tuple(book)[1:] not in members:
                        raise PackingError('Расположение книги не совпадает с готовым архивом: ' + folder)
                    item = members[tuple(book)[1:]]
                    mapping.execute('INSERT INTO locations VALUES(?,?,?,?,?,?)',
                                    (*book, catalogue_book_size(item, self.engine)))
                    self.count_image_result(item.get('image_result'))
                    count += 1
            self.result.sources += 1; self.result.reused += 1; self.result.books += count
            self.result.input_bytes += row[2]
            self.result.output_bytes += sum(item['size'] for item in artifacts)
            self.result.opaque_sources += int(row[3])
            self.update_progress()
            self.event('retained', current=self.result.sources, total=self.progress['sources_total'], source=Path(folder).name)

    def update_progress(self):
        self.progress.update(sources_done=self.result.sources, books_done=self.result.books,
                             input_bytes=self.result.input_bytes, output_bytes=self.result.output_bytes,
                             reused=self.result.reused)

    def clear_interrupted_stages(self):
        for name, dataset in self.db.execute('SELECT path,dataset FROM stages').fetchall():
            self.check()
            stage = checked_relative(self.root, name)
            if stage.parent != self.root or not stage.name.startswith('.packing-') or dataset != self.dataset:
                raise PackingError('Некорректная запись временной папки в журнале.')
            if stage.exists():
                if stage.is_symlink() or canonical(stage.parent) != canonical(self.root):
                    raise PackingError('Временная папка заменена ссылкой.')
                marker = stage / 'HomeLibre-stage.json'
                if not marker.is_file():
                    marker = stage / 'HomeLibRu-stage.json'
                if not marker.is_file() or json.loads(marker.read_text(encoding='utf-8')).get('dataset') != self.dataset:
                    raise PackingError('Нельзя подтвердить принадлежность временной папки.')
                shutil.rmtree(stage)
            with self.db:
                self.db.execute('DELETE FROM stages WHERE path=?', (name,))
        for (identity,) in self.db.execute('SELECT id FROM runs WHERE finished=0 AND id<>?', (self.result.generation,)).fetchall():
            if len(identity) != 32 or any(c not in '0123456789abcdef' for c in identity):
                raise PackingError('Некорректная запись незавершённой операции.')
            generation = checked_relative(self.root, str(Path('generations') / identity))
            if generation.exists() and not (generation / 'prepared.json').is_file():
                if generation.is_symlink():
                    raise PackingError('Незавершённая операция заменена ссылкой.')
                entries = list(generation.iterdir())
                if any(entry.name not in ('locations.sqlite', 'locations.sqlite-journal') or
                       not entry.is_file() or entry.is_symlink() for entry in entries):
                    raise PackingError('В незавершённой операции появились посторонние файлы.')
                for entry in entries: entry.unlink()
                generation.rmdir()
            with self.db:
                self.db.execute('UPDATE runs SET finished=-1 WHERE id=?', (identity,))

    @contextmanager
    def working_stage(self):
        with temporary_work_directory(self.root, '.packing-') as stage:
            atomic_json(stage / 'HomeLibre-stage.json', dict(dataset=self.dataset))
            with self.db:
                self.db.execute('INSERT INTO stages VALUES(?,?)', (stage.name, self.dataset))
            # The temporary directory closes before we remove its
            # registry row, so hard process termination remains recoverable.
            yield stage
        with self.db:
            self.db.execute('DELETE FROM stages WHERE path=?', (stage.name,))

    @contextmanager
    def lock(self):
        # The operating-system lock is released on a crash; a marker alone is
        # not sufficient because an interrupted process must be resumable.
        stream = (self.root / 'packing.lock').open('a+b')
        try:
            stream.seek(0)
            if os.fstat(stream.fileno()).st_size == 0:
                stream.write(b'1'); stream.flush()
            stream.seek(0)
            try:
                if os.name == 'nt':
                    import msvcrt
                    msvcrt.locking(stream.fileno(), msvcrt.LK_NBLCK, 1)
                else:
                    import fcntl
                    fcntl.flock(stream.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
            except OSError as error:
                raise PackingError('Эта сжатая копия уже обрабатывается другим процессом.') from error
            yield
        finally:
            stream.close()

    def source_artifacts(self, source):
        # Existing FLibrary books may depend on sibling covers/images. They
        # remain an opaque, byte-exact unit, including their original names.
        companions = []
        if source.suffix.lower() in ('.zip', '.7z'):
            for kind in ('covers', 'images'):
                for suffix in ('.zip', '.7z'):
                    candidate = source.parent / kind / (source.stem + suffix)
                    if candidate.is_file():
                        companions.append((kind + '/' + source.stem + suffix, candidate))
        return companions

    def stamp(self, source, companions):
        values = []
        root = Path(canonical(self.root))
        for file in (source, *(file for _, file in companions)):
            self.check()
            resolved = Path(canonical(file))
            for location, base in ((file, self.root), (resolved, root)):
                if not location.is_relative_to(base):
                    continue
                relative = location.relative_to(base)
                name = relative.parts[0].lower() if relative.parts else ''
                # New downloads can live beside existing generations when
                # repacking this catalogue. Managed files must go via retention.
                if (self.job.get('allow_copy_inputs') is not True or not name or
                        name in ('archives', 'generations', 'homelibre-compressed.json', 'homelibru-compressed.json',
                                 'homelibre-native-packing.lock', 'homelibru-native-packing.lock', 'packing.lock') or
                        name.startswith(('.packing-', '.job-', 'packing.sqlite')) or
                        (name.startswith('collection') and '.hlc2' in name)):
                    raise PackingError('Исходный файл находится в служебной части сжатой копии: ' + str(file))
            if not file.is_file():
                raise PackingError('Исходный файл не найден: ' + str(file))
            stat = file.stat()
            values.append([str(resolved), stat.st_size, stat.st_mtime_ns])
        return hashlib.sha256(json.dumps(values).encode()).hexdigest()

    def cached(self, identity, stamp, source, companions):
        row = self.db.execute('SELECT folder,members,artifacts,input_bytes,opaque,source_hashes FROM sources WHERE id=? AND stamp=?',
                              (identity, stamp)).fetchone()
        if row is None:
            return None
        if self.job.get('verify_sources', False):
            expected = json.loads(row[5])
            actual = [digest_file(file, self.check) for file in (source, *(p for _, p in companions))]
            if expected != actual:
                return None
        artifacts = json.loads(row[2])
        if self.invalid_artifact(artifacts) is not None:
            return None
        return row[0], json.loads(row[1]), artifacts, row[3], row[4]

    def previous_optimized_books(self, identity):
        # An INPX update can add a member to an existing archive or replace
        # that archive without changing most of its books. Reuse the checked
        # image payloads, not a second lossy conversion of those illustrations.
        if self.engine not in IMAGE_ENGINES:
            return None
        row = self.db.execute('SELECT folder,members,artifacts FROM sources WHERE id=?',
                              (identity,)).fetchone()
        if row is None or self.invalid_artifact(json.loads(row[2])) is not None:
            return None
        books = {locator: item for locator, item in json.loads(row[1]).items()
                 if item.get('image_result') == 'optimized' and
                 re.fullmatch('[0-9a-f]{64}', item.get('original_sha256', '')) and
                 re.fullmatch('[0-9a-f]{64}', item.get('payload_sha256', '')) and
                 re.fullmatch('[0-9a-f]{32}', item.get('filename', '')) and
                 not item.get('fbd') and not item.get('loose') and
                 isinstance(item.get('payload_size'), int) and 0 < item['payload_size'] <= MAX_BOOK}
        return (checked_relative(self.root, row[0]), books) if books else None

    def reuse_optimized_book(self, previous, locator, target, stage):
        if previous is None:
            return None
        archive, books = previous
        old = books.get(locator)
        if old is None or old.get('ext') != target.suffix:
            return None
        incoming = digest_file(target, self.check)
        if incoming not in (old['original_sha256'], old['payload_sha256']):
            return None
        candidate = stage / ('reused-image-book' + target.suffix)
        reserve_space(stage, old['payload_size'])
        try:
            self.check()
            member = old['filename'] + old['ext']
            try:
                with zipfile.ZipFile(archive) as directory, directory.open(member) as reader, candidate.open('xb') as writer:
                    while chunk := reader.read(BLOCK):
                        self.check()
                        if writer.tell() + len(chunk) > old['payload_size']:
                            return None
                        writer.write(chunk)
            except NotImplementedError:
                candidate.unlink(missing_ok=True)
                self.seven.extract(archive, member, candidate, stage)
            signature = book_signature(candidate, self.check)
            if any(signature[key] != old.get(key) for key in signature):
                return None
            candidate.replace(target)
            return dict(image_result='optimized', original_sha256=old['original_sha256'])
        except Canceled:
            raise
        except (PackingError, OSError, KeyError, zipfile.BadZipFile):
            # A stale or damaged cache is optional. The original extraction
            # remains intact and will be processed and checked normally.
            return None
        finally:
            candidate.unlink(missing_ok=True)

    def pack_with_jpeg_xl(self, files, stage, package, mappings, maximum_size):
        transformed = stage / 'separated'; transformed.mkdir()
        scratch = stage / 'codec'; scratch.mkdir()
        sidecar = stage / 'pictures.zip'
        expected_images, replacements, untouched = {}, {}, []
        with zipfile.ZipFile(sidecar, 'x', zipfile.ZIP_STORED) as pictures:
            for locator, item in mappings.items():
                self.check()
                name = item['filename'] + item['ext']
                original, candidate = files / name, transformed / name
                if item['ext'] == '.pdf' and self.pack_pdf_jpeg_xl:
                    size = original.stat().st_size
                    if PDF_JPEG_MIN <= size <= PDF_MAP_LIMIT:
                        reserve_space(stage, size + 2 * min(size, PDF_JPEG_MAX))
                    changed = self.jpeg_xl.pack_pdf(original, candidate, scratch, item['payload_sha256'])
                    images = {}
                else:
                    if item['ext'] in IMAGE_SUFFIXES and original.stat().st_size <= MAX_IMAGE_BOOK:
                        reserve_space(stage, 3 * original.stat().st_size)
                    images = self.jpeg_xl.separate(original, candidate, scratch)
                    changed = bool(images)
                if not changed:
                    candidate.unlink(missing_ok=True)
                    untouched.append(name)
                    continue
                replacements[locator] = dict(item, **book_signature(candidate, self.check),
                    image_result='optimized', original_sha256=item['payload_sha256'],
                    book_size=item['payload_size'])
                for identity, encoded in images.items():
                    self.check()
                    entry = item['filename'] + '/' + identity
                    pictures.writestr(entry, encoded)
                    expected_images[entry] = hashlib.sha256(encoded).hexdigest()
        sidecar_size = sidecar.stat().st_size if expected_images else 0
        if not replacements or sidecar_size >= maximum_size:
            return None

        # Both candidate archives stay private until they jointly beat the
        # ordinary copy and pass extraction and payload verification.
        archive = stage / 'books.7z'
        reserve_space(stage, sum(item['payload_size'] for item in mappings.values()))
        self.seven.pack_separated(files, archive, untouched)
        self.seven.pack_separated(transformed, archive,
            [item['filename'] + item['ext'] for item in replacements.values()])
        if archive.stat().st_size + sidecar_size >= maximum_size:
            return None
        with zipfile.ZipFile(sidecar) as pictures:
            if set(pictures.namelist()) != set(expected_images):
                raise PackingError('Не совпадает список вынесенных иллюстраций.')
            for entry, expected in expected_images.items():
                self.check()
                if hashlib.sha256(pictures.read(entry)).hexdigest() != expected:
                    raise PackingError('Архив иллюстраций не прошёл проверку.')
        destination = package / archive.name
        archive.rename(destination)
        if expected_images:
            (package / 'images').mkdir()
            sidecar.rename(package / 'images' / 'books.zip')
        mappings.update(replacements)
        return destination

    def check_flibrary_epub(self, book, member, source, stage, companion_kinds):
        # FLibrary's EPUB index records which archive supplies each image.
        # A nested 7z EPUB needs its original outer 7z even without images,
        # because that is what activates reconstruction in the catalogue.
        with book.open('rb') as stream:
            nested = stream.read(len(SEVENZIP_MAGIC)) == SEVENZIP_MAGIC
        index = b''
        if nested:
            index = self.seven.flibrary_image_index(book, stage)
        elif is_zip_container(book):
            with zipfile.ZipFile(book) as epub:
                entry = next((entry for entry in epub.infolist()
                              if Path(entry.filename).name.lower() == EPUB_IMAGE_INDEX.lower()), None)
                if entry is not None:
                    if entry.file_size > MAX_EPUB_IMAGE_INDEX:
                        raise PackingError('Слишком большой список иллюстраций EPUB: ' + member)
                    index = epub.read(entry)
        if not index:
            return nested
        try:
            if len(index) > MAX_EPUB_IMAGE_INDEX:
                raise ValueError('oversized image index')
            images = json.loads(index)
            if not isinstance(images, list):
                raise ValueError('not an image list')
            required = {'covers' if image['num'] == -1 else 'images' for image in images}
        except (ValueError, KeyError, TypeError) as error:
            raise PackingError('Не удалось прочитать список вынесенных иллюстраций EPUB: ' + member) from error
        missing = sorted(required - companion_kinds)
        if missing:
            names = ', '.join(f'{kind}/{source.stem}.zip' for kind in missing)
            raise PackingError(f'Для книги {member} отсутствует архив иллюстраций рядом с {source.name}: {names}.')
        return nested

    def original_book_item(self, source, row):
        filename, extension, inside = row['filename'], row['ext'], row['inside_no']
        if row['fbd']:
            return dict(filename=source.name, ext=extension, inside_no=inside, fbd=True)
        if self.keep_loose and not row['member']:
            if not extension:
                filename = source.name
            elif source.name[-len(extension):].lower() == extension.lower():
                filename = source.name[:-len(extension)]
                extension = source.name[-len(extension):]
            else:
                filename, extension = os.path.splitext(source.name)
            return dict(filename=filename, ext=extension, inside_no=-1, loose=True)
        return dict(filename=filename, ext=extension, inside_no=inside)

    def process(self, source, rows, stage, identity, stamp, companions):
        artifacts, mappings, copied_hashes = [], {}, {}
        zip_source = is_zip_container(source)
        # Generation files are immutable. A changed source cannot replace an
        # archive referenced by the previously published catalogue.
        relative = Path('archives') / identity[:20] / stamp[:20]
        publish = checked_relative(self.root, str(relative))
        if publish.exists() or self.db.execute('SELECT 1 FROM payloads WHERE package=?', (str(relative),)).fetchone():
            # A crash after publishing files but before committing the journal
            # leaves an unreferenced immutable generation. Do not overwrite it.
            relative = relative.with_name(relative.name + '-' + uuid.uuid4().hex[:8])
            publish = checked_relative(self.root, str(relative))
        package = stage / 'package'; package.mkdir()
        input_bytes = source.stat().st_size + sum(p.stat().st_size for _, p in companions)
        compare_original = source.suffix.lower() in ARCHIVE_SUFFIXES or self.keep_loose
        fbd_rows = [row for row in rows if row['fbd']]
        if fbd_rows:
            if source.suffix.lower() != '.zip' or not zip_source:
                raise PackingError('В плане сжатия неверно указан архив книги с описанием FBD.')
            with zipfile.ZipFile(source) as directory:
                entries = set(directory.namelist())
                for row in fbd_rows:
                    if not row['member'] or row['member'] not in entries:
                        raise PackingError('Книга с описанием FBD отсутствует в архиве: ' + row['member'])
        companion_kinds = {name.split('/', 1)[0] for name, _ in companions}
        check_flibrary = source.suffix.lower() == '.7z' and companion_kinds != {'covers', 'images'}
        unsafe_extension = next((row['ext'] for row in rows if not can_stage_extension(row['ext'].lower())), None)
        if unsafe_extension is not None and not self.keep_loose and any(not row['member'] for row in rows):
            raise PackingError('Нельзя подготовить отдельный файл с таким расширением: ' + unsafe_extension)
        preserve_container = bool(companions) or bool(fbd_rows) or unsafe_extension is not None
        if unsafe_extension is not None and any(row['member'] for row in rows) and zip_source:
            with zipfile.ZipFile(source) as directory:
                entries = set(directory.namelist())
                for row in rows:
                    if row['member'] and row['member'] not in entries:
                        raise PackingError('Книга отсутствует в архиве: ' + row['member'])
        if not preserve_container and any(row['member'] for row in rows) and zip_source:
            with zipfile.ZipFile(source) as directory:
                preserve_container = any(entry.file_size > MAX_BOOK for entry in directory.infolist() if not entry.is_dir())
        if preserve_container:
            if check_flibrary:
                # Only potentially incomplete sets need per-book inspection.
                for member in {row['member'] for row in rows if row['ext'].lower() == '.epub'}:
                    self.check()
                    book = stage / 'check.epub'
                    self.seven.extract(source, member, book, stage)
                    self.check_flibrary_epub(book, member, source, stage, companion_kinds)
                    book.unlink()
            reserve_space(stage, input_bytes)
            destination = package / source.name
            copied_hashes[destination] = copy_exact(source, destination, self.check)
            folder = str(relative / source.name)
            for name, file in companions:
                destination = package / name; destination.parent.mkdir(exist_ok=True)
                copied_hashes[destination] = copy_exact(file, destination, self.check)
            mappings = {row['locator']: self.original_book_item(source, row) for row in rows}
        else:
            files = stage / 'books'; files.mkdir()
            previous = self.previous_optimized_books(identity)
            names_by_method = {'PPMd': [], 'LZMA': [], 'Deflate': [], 'Copy': []}
            adaptive = {}
            original = None
            keep_source = False
            try:
                if zip_source:
                    original = zipfile.ZipFile(source)
                entries, folded = {}, {}
                if original:
                    for entry in original.infolist():
                        if entry.is_dir():
                            continue
                        if entry.filename in entries:
                            raise PackingError('Повторяется точное имя файла внутри архива: ' + entry.filename)
                        entries[entry.filename] = entry
                        folded.setdefault(entry.filename.casefold(), []).append(entry)
                for index, row in enumerate(rows):
                    self.check()
                    locator, member = row['locator'], row['member']
                    if locator in mappings:
                        continue
                    extension = row['ext'].lower()
                    stem = hashlib.sha256(locator.encode('utf-8')).hexdigest()[:32]
                    name = stem + extension
                    target = files / name
                    entry = None
                    if not member:
                        # A loose original is copied in bounded chunks; its
                        # size is not a decoder/memory limit.
                        reserve_space(stage, source.stat().st_size)
                        copy_exact(source, target, self.check)
                    elif original is not None:
                        entry = entries.get(member)
                        if entry is None:
                            candidates = folded.get(member.casefold(), [])
                            if len(candidates) > 1:
                                raise PackingError('Неоднозначное имя книги в архиве: ' + member)
                            entry = candidates[0] if candidates else None
                        if entry is None:
                            raise PackingError('Книга отсутствует в архиве: ' + member)
                        if entry.file_size > MAX_BOOK:
                            raise PackingError('Одна книга превышает допустимый размер 512 МБ.')
                        reserve_space(stage, entry.file_size)
                        try:
                            with original.open(entry) as reader, target.open('xb') as writer:
                                while chunk := reader.read(BLOCK):
                                    self.check(); writer.write(chunk)
                        except NotImplementedError:
                            target.unlink(missing_ok=True)
                            self.seven.extract(source, entry.filename, target, stage)
                    else:
                        self.seven.extract(source, member, target, stage)
                    if check_flibrary and extension == '.epub' and member:
                        if self.check_flibrary_epub(target, member, source, stage, companion_kinds):
                            keep_source = True
                    if extension == '.pdf' and member and source.suffix.lower() == '.7z':
                        with target.open('rb') as document:
                            if document.read(len(PACKED_PDF_MAGIC)) == PACKED_PDF_MAGIC:
                                keep_source = True
                    image_result = {} if keep_source else self.reuse_optimized_book(previous, locator, target, stage)
                    if image_result is None:
                        image_result = self.optimize_book(target, stage, entry)
                    mappings[locator] = dict(filename=stem, ext=extension, inside_no=-1, **image_result,
                                             **book_signature(target, self.check))
                    if ((extension in DJVU_SUFFIXES and image_result.get('image_result') == 'optimized') or
                        (entry is not None and entry.compress_size < entry.file_size)):
                        method = 'Deflate'
                    else:
                        method = 'Copy'
                    size = mappings[locator]['payload_size']
                    if extension in TEXT_SUFFIXES:
                        method = 'PPMd'
                    elif (16 * 1024 <= size <= ADAPTIVE_COMPRESSION_LIMIT and
                          (extension in ADAPTIVE_PPMD_SUFFIXES or extension in ADAPTIVE_LZMA_SUFFIXES)):
                        baseline = min(entry.compress_size, size) if entry is not None else size
                        adaptive[name] = baseline, method
                        method = 'PPMd' if extension in ADAPTIVE_PPMD_SUFFIXES else 'LZMA'
                    names_by_method[method].append(name)
                    self.event('books', source=source.name, current=index + 1, total=len(rows))
                if not mappings:
                    raise PackingError('В исходном архиве нет выбранных книг.')
                archive = package / 'books.zip'
                separated = None
                packed_names = {name for names in names_by_method.values() for name in names}
                if not keep_source:
                    self.event('compressing', source=source.name, books=len(mappings))
                    reserve_space(stage, sum(p.stat().st_size for p in files.iterdir()))
                    self.seven.pack(files, archive, names_by_method)
                    if adaptive:
                        # 7-Zip's add command rewrites just the listed members
                        # and retains the other members' compressed streams.
                        fallback = {'Deflate': [], 'Copy': []}
                        fallback_code = {'Deflate': zipfile.ZIP_DEFLATED, 'Copy': zipfile.ZIP_STORED}
                        with zipfile.ZipFile(archive) as directory:
                            for name, (baseline, method) in adaptive.items():
                                self.check()
                                entry = directory.getinfo(name)
                                gain = baseline - entry.compress_size
                                if entry.compress_type != fallback_code[method] and gain < max(256, baseline // 100):
                                    fallback[method].append(name)
                        self.seven.pack(files, archive, fallback)
                    if self.jpeg_xl:
                        maximum_size = archive.stat().st_size
                        if compare_original:
                            maximum_size = min(maximum_size, input_bytes)
                        separated = self.pack_with_jpeg_xl(files, stage, package, mappings, maximum_size)
                    if separated is None:
                        with zipfile.ZipFile(archive) as verification:
                            if set(verification.namelist()) != packed_names:
                                raise PackingError('Не совпадает список книг в созданном архиве.')
                            for item in mappings.values():
                                info = verification.getinfo(item['filename'] + item['ext'])
                                if (info.CRC, info.file_size) != (item['payload_crc32'], item['payload_size']):
                                    raise PackingError('Содержимое книги в созданном архиве отличается от подготовленной копии.')
                    else:
                        archive.unlink()
                        archive = separated
                folder = str(relative / archive.name)
                # Keep the original if the container overhead costs more
                # than the compression saves. Legacy clients expect an archive.
                if keep_source or (separated is None and compare_original and
                                   archive.stat().st_size >= input_bytes):
                    archive.unlink(missing_ok=True)
                    destination = package / source.name
                    reserve_space(stage, input_bytes)
                    copied_hashes[destination] = copy_exact(source, destination, self.check)
                    folder = str(relative / source.name)
                    preserve_container = True
                    mappings = {row['locator']: self.original_book_item(source, row) for row in rows}
                else:
                    self.event('verifying', source=source.name)
                    # Reclaim the original extraction space before decoding the
                    # result. Only these generated names were given to 7-Zip.
                    for name in packed_names:
                        self.check()
                        (files / name).unlink()
                    reserve_space(stage, sum(item['payload_size'] for item in mappings.values()))
                    self.seven.run(['x', '-y', '-bb0', '-o' + str(files), '--', str(archive)], cwd=stage)
                    if {file.name for file in files.iterdir()} != packed_names:
                        raise PackingError('Не совпадает список книг в созданном архиве.')
                    for item in mappings.values():
                        decoded = files / (item['filename'] + item['ext'])
                        if not decoded.is_file() or digest_file(decoded, self.check) != item['payload_sha256']:
                            raise PackingError('Содержимое книги в созданном архиве отличается от подготовленной копии.')
            finally:
                if original is not None:
                    original.close()
        self.check()
        self.event('verifying', source=source.name)
        for file in package.rglob('*'):
            if file.is_file():
                sha256 = digest_file(file, self.check)
                if copied_hashes and copied_hashes.get(file) != sha256:
                    raise PackingError('Побайтовая копия архива или иллюстраций не совпала с исходником: ' + file.name)
                artifacts.append(dict(path=str(relative / file.relative_to(package)), size=file.stat().st_size,
                                      mtime_ns=file.stat().st_mtime_ns, sha256=sha256))
        source_hashes = [digest_file(file, self.check) for file in (source, *(p for _, p in companions))]
        if copied_hashes and (list(copied_hashes.values()) != source_hashes or len(copied_hashes) != len(artifacts)):
            raise PackingError('Побайтовая копия архива или иллюстраций не совпала с исходником: ' + str(source))
        # Byte equality cannot tell whether the original side archive was
        # already damaged. Test its contents once before recording the copy.
        for name, original in companions:
            try:
                self.seven.run(['t', '-bb0', '-bso0', '-bsp0', '-mmt=2', '--',
                                str(package / name)], cwd=stage)
            except Canceled:
                raise
            except PackingError as error:
                raise PackingError('Не удалось проверить исходный архив иллюстраций: ' + str(original)) from error
        if self.stamp(source, self.source_artifacts(source)) != stamp:
            raise PackingError('Во время сжатия изменился исходный архив или архив иллюстраций: ' + str(source))
        packed = folder, mappings, artifacts, input_bytes, preserve_container
        # Write-ahead recovery: a crash before the rename leaves an invalid
        # cache row (repack); a crash after it leaves a fully reusable row.
        # No published archive can become an untracked orphan in between.
        with self.db:
            self.remember_payload(identity, stamp, folder, json.dumps(mappings), json.dumps(artifacts),
                                  input_bytes, int(preserve_container), json.dumps(source_hashes))
            self.db.execute('INSERT OR REPLACE INTO sources VALUES(?,?,?,?,?,?,?,?)',
                            (identity, stamp, folder, json.dumps(mappings), json.dumps(artifacts),
                             input_bytes, int(preserve_container), json.dumps(source_hashes)))
        publish.parent.mkdir(parents=True, exist_ok=True)
        os.rename(package, publish)
        return packed

    def execute(self):
        generation, prepared = None, False
        try:
            if self.engine in IMAGE_ENGINES:
                self.load_image_processor()
            self.open()
            with self.lock(), closing(sqlite3.connect(self.plan.as_uri() + '?mode=ro', uri=True)) as plan:
                self.open_journal()
                self.clear_interrupted_stages()
                plan.row_factory = sqlite3.Row
                if plan.execute('SELECT value FROM metadata WHERE key=\'api\'').fetchone()[0] != str(API_VERSION):
                    raise PackingError('Неизвестный план сжатия.')
                dataset = plan.execute('SELECT value FROM metadata WHERE key=\'dataset\'').fetchone()
                if dataset is None or dataset[0] != self.dataset:
                    raise PackingError('План относится к другой исходной коллекции.')
                fbd_column = '' if any(row[1] == 'fbd' for row in plan.execute('PRAGMA table_info(books)')) else ',0 AS fbd'
                retained_columns = {row[1] for row in plan.execute('PRAGMA table_info(retained)')}
                retained = bool(retained_columns)
                payload_column = 'payload' if 'payload' in retained_columns else 'folder'
                generation = self.root / 'generations' / self.result.generation
                generation.mkdir(parents=True)
                mapping = sqlite3.connect(generation / 'locations.sqlite')
                try:
                    mapping.execute('CREATE TABLE locations(book_id INTEGER PRIMARY KEY,folder TEXT NOT NULL,filename TEXT NOT NULL,ext TEXT NOT NULL,inside_no INTEGER NOT NULL,book_size INTEGER CHECK(book_size>=0))')
                    retained_sources = plan.execute(f'SELECT count(DISTINCT {payload_column}) FROM retained').fetchone()[0] if retained else 0
                    retained_books = plan.execute('SELECT count(*) FROM retained').fetchone()[0] if retained else 0
                    if retained and plan.execute('SELECT 1 FROM books JOIN retained USING(book_id) LIMIT 1').fetchone():
                        raise PackingError('Одна запись книги одновременно включена в новую и готовую часть.')
                    total = plan.execute('SELECT count(DISTINCT source) FROM books').fetchone()[0] + retained_sources
                    if total == 0:
                        raise PackingError('В плане сжатия нет книг.')
                    self.progress = dict(sources_done=0, sources_total=total, books_done=0,
                                         books_total=plan.execute('SELECT count(*) FROM books').fetchone()[0]+retained_books,
                                         input_bytes=0, output_bytes=0, reused=0)
                    if retained:
                        self.retain_payloads(plan, mapping, payload_column)
                    source_rows = plan.execute('SELECT DISTINCT source FROM books ORDER BY source')
                    for number, (name,) in enumerate(source_rows):
                        self.check()
                        source = Path(name).absolute()
                        rows = plan.execute(f'SELECT *{fbd_column} FROM books WHERE source=? ORDER BY book_id',
                                            (name,)).fetchmany(MAX_SOURCE_BOOKS + 1)
                        if len(rows) > MAX_SOURCE_BOOKS:
                            raise PackingError('В одном исходном архиве больше 100 000 записей. Эта операция не была опубликована; исходные файлы сохранены.')
                        if not rows:
                            continue
                        companions = self.source_artifacts(source)
                        identity = hashlib.sha256(canonical(source).encode('utf-8')).hexdigest()
                        stamp = self.stamp(source, companions)
                        self.event('source', current=number+retained_sources, total=total, source=source.name)
                        packed = self.cached(identity, stamp, source, companions)
                        if packed is not None and not any(row['member'] for row in rows):
                            copied_loose = any(item.get('loose') for item in packed[1].values())
                            if (copied_loose and not self.keep_loose or
                                self.keep_loose and not copied_loose and
                                    sum(item['size'] for item in packed[2]) >= packed[3]):
                                packed = None
                        # New catalogue rows may reference more members from an
                        # otherwise unchanged source. Reuse requires all locators.
                        if packed is not None and all(row['locator'] in packed[1] and
                                bool(packed[1][row['locator']].get('fbd')) == bool(row['fbd']) for row in rows):
                            self.result.reused += 1
                        else:
                            with self.working_stage() as stage:
                                packed = self.process(source, rows, stage, identity, stamp, companions)
                        folder, members, artifacts, input_bytes, opaque = packed
                        with mapping:
                            for row in rows:
                                item = members[row['locator']]
                                mapping.execute('INSERT INTO locations VALUES(?,?,?,?,?,?)',
                                                (row['book_id'], *book_location(folder, item),
                                                 catalogue_book_size(item, self.engine)))
                                self.count_image_result(item.get('image_result'))
                        self.result.sources += 1; self.result.books += len(rows)
                        self.result.input_bytes += input_bytes
                        self.result.output_bytes += sum(a['size'] for a in artifacts)
                        self.result.opaque_sources += int(opaque)
                        self.update_progress()
                        self.event('source', current=number+retained_sources+1, total=total, source=source.name, **asdict(self.result))
                    self.check()
                    count = mapping.execute('SELECT count(*) FROM locations').fetchone()[0]
                    if count != self.progress['books_total']:
                        raise PackingError('Не все книги получили новое расположение. Сжатая копия не опубликована.')
                finally:
                    mapping.close()
                # The app still has to remap and validate a cloned catalogue.
                # This prepared pointer must never be interpreted as a usable
                # registered collection until that final native step succeeds.
                atomic_json(generation / 'prepared.json', dict(version=API_VERSION, dataset=self.dataset,
                            locations='locations.sqlite', **asdict(self.result)))
                prepared = True
                with self.db:
                    self.db.execute('UPDATE runs SET finished=1 WHERE id=?', (self.result.generation,))
                self.event('prepared', **asdict(self.result))
                return self.result
        finally:
            if self.db is not None:
                self.db.close()
            if generation is not None and not prepared:
                # Only this run's private, unregistered locator database.
                # A previous usable generation is never changed or deleted.
                if generation.parent == self.root / 'generations' and generation.name == self.result.generation:
                    for name in ('locations.sqlite', 'locations.sqlite-journal'):
                        (generation / name).unlink(missing_ok=True)
                    if not any(generation.iterdir()):
                        generation.rmdir()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--job', type=Path, required=True)
    parser.add_argument('--cancel', type=Path)
    options = parser.parse_args()
    try:
        job = json.loads(options.job.read_text(encoding='utf-8-sig'))
        result = Packer(job, lambda event: print(json.dumps(event, ensure_ascii=False), flush=True),
                        lambda: bool(options.cancel and options.cancel.exists())).execute()
        return 0 if result.sources else 2
    except Canceled as error:
        print(json.dumps(dict(stage='canceled', error=str(error)), ensure_ascii=False), flush=True)
        return 3
    except (PackingError, OSError, sqlite3.Error, zipfile.BadZipFile, KeyError, TypeError, json.JSONDecodeError) as error:
        print(json.dumps(dict(stage='error', error=str(error)), ensure_ascii=False), flush=True)
        return 1


if __name__ == '__main__':
    raise SystemExit(main())
