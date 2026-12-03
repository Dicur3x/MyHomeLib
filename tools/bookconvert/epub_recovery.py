"""Recover EPUB entries and readable fragments into a private copy."""

from codecs import getincrementaldecoder
from contextlib import closing
from datetime import datetime, timezone
from itertools import combinations, islice
import mmap
import posixpath
import re
import shutil
import struct
from urllib.parse import quote, unquote, urlsplit
from xml.parsers import expat
from zipfile import BadZipFile, ZIP_DEFLATED, ZIP_STORED, ZipFile
import zlib


CONTAINER = 'META-INF/container.xml'
MIME = b'application/epub+zip'
MEDIA = {
    '.css': 'text/css', '.gif': 'image/gif', '.jpeg': 'image/jpeg',
    '.jpg': 'image/jpeg', '.png': 'image/png', '.svg': 'image/svg+xml',
}


def restore_metadata(api, data, allowed_open, error):
    """Complete an XML suffix only when every missing token is a closing tag."""
    if len(data) > 4 * 1024 * 1024 or b'\x00' in data:
        raise error
    stack = []
    parser = expat.ParserCreate()

    def opened(name, attributes):
        if len(stack) >= 128:
            raise error
        stack.append(name)

    def doctype(name, system, public, internal):
        if internal:
            raise error

    parser.StartElementHandler = opened
    parser.EndElementHandler = lambda name: stack.pop()
    parser.StartDoctypeDeclHandler = doctype
    try:
        parser.Parse(data, True)
    except expat.ExpatError as parse_error:
        if parse_error.code not in (expat.errors.codes[expat.errors.XML_ERROR_UNCLOSED_TOKEN],
                                    expat.errors.codes[expat.errors.XML_ERROR_NO_ELEMENTS]):
            raise error
        position = parser.ErrorByteIndex
        if not stack or any(not name.isascii() or name.rsplit(':', 1)[-1] not in allowed_open for name in stack):
            raise error
        suffix = ''.join(f'</{name}>' for name in reversed(stack)).encode('ascii')
        if not suffix.startswith(data[position:]):
            raise error
        repaired = data[:position] + suffix
        return api.xml(repaired), repaired
    raise error


def repair_package_punctuation(api, data):
    """Translate legacy punctuation in UTF-8 metadata text, preserving resource addresses."""
    if len(data) > 4 * 1024 * 1024:
        return None
    try:
        encoding = api.epub_xhtml_encoding(data).lower()
    except UnicodeError:
        return None
    if encoding not in {'utf-8', 'utf8', 'utf-8-sig'}:
        return None
    text = data.decode('utf-8', 'surrogateescape')
    metadata = re.search(r'<(?P<prefix>(?:[\w.-]+:)?)metadata\b[^>]*>(.*?)</(?P=prefix)metadata\s*>',
                         text, re.S)
    if metadata is None:
        return None
    punctuation = str.maketrans({chr(0xdc00 + code): bytes([code]).decode('cp1252')
                                 for code in (0x85, 0x91, 0x92, 0x93, 0x94, 0x96, 0x97)})
    chunks = re.split(r'''(<(?:[^<>"']|"[^"]*"|'[^']*')*>)''', metadata[2])
    chunks[::2] = [part.translate(punctuation) for part in chunks[::2]]
    fixed = ''.join(chunks)
    if fixed == metadata[2]:
        return None
    try:
        return (text[:metadata.start(2)] + fixed + text[metadata.end(2):]).encode('utf-8')
    except UnicodeError:
        return None


def restore_navigation_links(api, archive, ncx, navigation, chapters, parts, warnings, check):
    """Use matching labels and anchors from the book's declared NCX to repair dead links."""
    def address(origin, reference):
        try:
            if not reference or urlsplit(reference).query:
                return None, ''
            return archive.resolve(origin, reference)
        except (ValueError, api.ConversionError):
            return None, ''

    def title(node):
        return ' '.join(api.plain(node).split()).casefold() if node is not None else ''

    def chapter(path):
        if check is not None:
            check()
        notices = set()
        try:
            data = parts[path] if path in parts else archive.read(path)
            document = api.read_epub_content(data, notices, part=path, allow_partial_epub=True)
        except (api.ConversionError, api.zipfile.BadZipFile):
            return None, notices
        return document, notices

    lookup, anchors = {}, {}
    for point in navigation.iter():
        if api.tag(point) != 'navPoint':
            continue
        content, label = api.first(point, 'content'), title(api.first(point, 'navLabel'))
        target, fragment = address(ncx, content.get('src')) if content is not None else (None, '')
        if target in chapters and fragment and label:
            lookup.setdefault((fragment, label), set()).add(target)
    if not lookup:
        return

    for path in sorted(chapters):
        document, notices = chapter(path)
        if document is None:
            continue
        fixed = 0
        for link in document.iter():
            if api.tag(link) != 'a':
                continue
            missing, fragment = address(path, link.get('href'))
            if not missing or missing in archive.names or not fragment:
                continue
            candidates = lookup.get((fragment, title(link)), ())
            if len(candidates) != 1:
                continue
            target, = candidates
            key = (target, fragment)
            if key not in anchors:
                target_document = document if target == path else chapter(target)[0]
                body = api.first(target_document, 'body') if target_document is not None else None
                anchors[key] = body is not None and sum(node.get('id') == fragment or
                    (api.tag(node) == 'a' and node.get('name') == fragment) for node in body.iter()) == 1
            if anchors[key]:
                relative = quote(posixpath.relpath(target, posixpath.dirname(path) or '.')) if target != path else ''
                link.set('href', relative + '#' + quote(fragment, safe=''))
                fixed += 1
        if fixed:
            parts[path] = api.serialized(document)
            warnings.update(notices)
            warnings.add(f'Восстановлены переходы EPUB в «{posixpath.basename(path)[:100]}»: {fixed}. '
                         'Цели подтверждены по исходному оглавлению.')


def restore_cover_spine_reference(api, archive, package_name, package, manifest, spine):
    entries = api.children(spine, 'itemref')
    guide = api.first(package, 'guide')
    linear_entries = [entry for entry in entries if entry.get('linear', 'yes').lower() != 'no']
    if not linear_entries or guide is None:
        return False
    opening = linear_entries[0]
    opening_id = opening.get('idref', '')
    items = api.children(manifest, 'item')
    item_ids = {item.get('id') for item in items}
    if (opening_id in item_ids or not re.search(r'(?:^|[_.-])cover(?:$|[_.-])', opening_id, re.I) or
            sum(entry.get('idref') == opening_id for entry in entries) != 1):
        return False
    covers = [ref for ref in api.children(guide, 'reference') if ref.get('type', '').lower() == 'cover']
    if len(covers) != 1:
        return False
    path, fragment = archive.resolve(package_name, covers[0].get('href', ''))
    if path not in archive.names or fragment:
        return False
    candidates = [item.get('id') for item in items
                  if item.get('media-type') in api.EPUB_XHTML_TYPES and
                  archive.resolve(package_name, item.get('href', '')) == (path, '')]
    if len(candidates) != 1 or not candidates[0]:
        return False
    cover_id = candidates[0]
    if sum(item.get('id') == cover_id for item in items) != 1 or any(entry.get('idref') == cover_id for entry in linear_entries):
        return False
    opening.set('idref', cover_id)
    return True


def recover_metadata(api, source, check, *, allow_large_jpeg=False, permitted=False, maximum_total=None):
    """Recover malformed metadata in complete ZIP members."""
    archive = api.EpubArchive(source, maximum_total, allow_large_jpeg=allow_large_jpeg)
    parts, warnings, navigations, truncated = {}, set(), [], []

    def read(name, root, allowed_open, optional=False):
        if check is not None:
            check()
        try:
            data = archive.read(name)
        except (api.ConversionError, api.zipfile.BadZipFile):
            if optional:
                return None
            raise
        try:
            return api.xml(data, namespace_warnings=set())
        except api.ConversionError as error:
            try:
                repaired = None
                if (permitted and root == 'package' and
                        getattr(error.__cause__, 'code', None) == expat.errors.codes[expat.errors.XML_ERROR_INVALID_TOKEN]):
                    repaired = repair_package_punctuation(api, data)
                if repaired is None:
                    document, repaired = restore_metadata(api, data, allowed_open, error)
                    truncated.append(name)
                else:
                    document = api.xml(repaired, namespace_warnings=warnings)
                    warnings.add(api.EPUB_METADATA_ENCODING_REPAIR)
            except api.ConversionError:
                if optional:
                    return None
                raise
        if api.tag(document) != root:
            raise api.ConversionError('Неполные метаданные EPUB не удалось проверить.')
        parts[name] = repaired
        return document

    try:
        container = read(CONTAINER, 'container', {'container', 'rootfiles'})
        rootfiles = [n for n in container.iter() if api.tag(n) == 'rootfile']
        for entry in rootfiles:
            package_name, _ = archive.resolve('container.xml', entry.get('full-path', ''))
            if not package_name:
                continue
            package = read(package_name, 'package', {'package', 'guide'})
            manifest, spine = api.first(package, 'manifest'), api.first(package, 'spine')
            if package_name in parts and (manifest is None or spine is None or not len(spine) or
                                          api.first(package, 'metadata') is None):
                raise api.ConversionError('Не удалось подтвердить исходный порядок страниц EPUB.')
            if manifest is None or spine is None:
                continue
            if permitted and restore_cover_spine_reference(api, archive, package_name, package, manifest, spine):
                parts[package_name] = api.serialized(package)
                warnings.add('Восстановлена ссылка на обложку в порядке чтения EPUB. Использована обложка, указанная в книге.')
            ncx = None
            chapters = set()
            for item in manifest:
                if item.get('media-type') in api.EPUB_XHTML_TYPES:
                    path, fragment = archive.resolve(package_name, item.get('href', ''))
                    if path in archive.names and not fragment:
                        chapters.add(path)
                if (item.get('media-type') == 'application/x-dtbncx+xml' and item.get('id') == spine.get('toc')):
                    ncx, _ = archive.resolve(package_name, item.get('href', ''))
            if ncx in archive.names:
                navigation = read(ncx, 'ncx', {'ncx', 'navMap', 'navPoint'}, optional=True)
                if navigation is not None:
                    navigations.append((ncx, navigation, chapters))
        if not parts:
            return parts, warnings
        if not rootfiles:
            raise api.ConversionError('В повреждённом EPUB отсутствует адрес основного пакета.')
        if not permitted:
            raise api.ConversionError('Архив EPUB повреждён. Для сохранения доступной части нужно подтверждение.')
        if truncated:
            labels = ', '.join(posixpath.basename(name) for name in truncated)
            warnings.add(f'Архив EPUB повреждён. Восстановлены оборванные закрывающие теги: {labels}. '
                         'Использованы сохранившиеся порядок чтения и оглавление.')
        for ncx, navigation, chapters in navigations:
            restore_navigation_links(api, archive, ncx, navigation, chapters, parts, warnings, check)
        return parts, warnings
    finally:
        archive.close()


def safe_name(name):
    return bool(name) and not any(c in name for c in '\\:\0') and all(
        part not in {'', '.', '..'} for part in name.rstrip('/').split('/'))


def wrapped_epub_root(api, source):
    """Confirm an EPUB saved as a ZIP of its containing directory."""
    try:
        archive = api.EpubArchive(source)
    except (api.ConversionError, BadZipFile):
        return ''
    try:
        markers = [name for name in archive.names if name.endswith('/'+CONTAINER) and safe_name(name)]
        if len(markers) != 1:
            return ''
        marker = markers[0]
        prefix = marker[:-len(CONTAINER)]
        if any(name.startswith(prefix) and name != prefix and not safe_name(name[len(prefix):])
               for name in archive.names):
            return ''
        container = api.xml(archive.read(marker), 4 * 1024 * 1024)
        if container.tag != f'{{{api.CN}}}container':
            return ''
        rootfiles = [unquote(node.get('full-path','')) for node in container.iter(f'{{{api.CN}}}rootfile')]
        if not rootfiles:
            return ''
        for name in rootfiles:
            if not safe_name(name) or not name.lower().endswith('.opf'):
                return ''
            package = api.xml(archive.read(prefix+name), 4 * 1024 * 1024)
            if package.tag != f'{{{api.OP}}}package' or api.first(package, 'metadata') is None:
                return ''
            manifest, spine = api.first(package, 'manifest'), api.first(package, 'spine')
            if manifest is None or spine is None or not len(spine):
                return ''
        return prefix
    except (api.ConversionError, BadZipFile, OSError):
        return ''
    finally:
        archive.close()


def unwrap_epub(source, output, prefix, check):
    with ZipFile(source) as original, ZipFile(output, 'x', compression=ZIP_DEFLATED) as archive:
        archive.writestr('mimetype', MIME, compress_type=ZIP_STORED)
        for member in original.infolist():
            if check is not None:
                check()
            name = member.filename.removeprefix(prefix)
            if not member.filename.startswith(prefix) or not name or member.is_dir() or name == 'mimetype':
                continue
            with original.open(member) as content, archive.open(name, 'w') as destination:
                shutil.copyfileobj(content, destination, length=1024 * 1024)


def recoverable_entries(api, source, check):
    total, seen = 0, set()
    with source.open('rb') as stream:
        while True:
            if check is not None:
                check()
            header = stream.read(30)
            if len(header) != 30 or header[:4] != b'PK\x03\x04':
                return
            _, flags, method, _, _, crc, packed, size, name_len, extra_len = struct.unpack('<5H3I2H', header[4:])
            if flags & ~0x806 or method not in (ZIP_STORED, ZIP_DEFLATED):
                raise api.ConversionError('Повреждённый EPUB использует неподдерживаемые записи ZIP.')
            if packed > api.MAX_FILE or size > api.MAX_FILE or total + size > api.MAX_TOTAL or len(seen) >= api.MAX_ENTRIES:
                raise api.ConversionError('Доступные части повреждённого EPUB слишком велики.')
            raw_name = stream.read(name_len)
            if len(raw_name) != name_len or len(stream.read(extra_len)) != extra_len:
                return
            name = raw_name.decode('utf-8' if flags & 0x800 else 'cp437')
            if not safe_name(name) or name in seen:
                raise api.ConversionError('В повреждённом EPUB есть повторяющиеся или некорректные пути.')
            data = stream.read(packed)
            if len(data) != packed:
                if method == ZIP_DEFLATED and posixpath.splitext(name)[1].lower() in ('.html', '.htm', '.xhtml', '.xml'):
                    try:
                        decoder = zlib.decompressobj(-15)
                        prefix = decoder.decompress(data, size + 1)
                        if prefix and len(prefix) <= size and not decoder.unused_data and not decoder.unconsumed_tail:
                            yield name, prefix, False
                    except zlib.error:
                        pass
                return
            data = checked_zip_payload(data, method, size, crc)
            if data is None:
                continue
            total += size
            seen.add(name)
            yield name, data, True


def checked_zip_payload(data, method, size, crc):
    if method == ZIP_DEFLATED:
        try:
            decoder = zlib.decompressobj(-15)
            data = decoder.decompress(data, size + 1)
            if not decoder.eof or decoder.unused_data or decoder.unconsumed_tail:
                return None
        except zlib.error:
            return None
    return data if len(data) == size and zlib.crc32(data) == crc else None


def displaced_zip_records(api, archive, source, check):
    """Find local headers using the directory, even when earlier records are shorter."""
    entries = sorted(archive.infolist(), key=lambda entry: entry.header_offset)
    if not entries or len(entries) > api.MAX_ENTRIES:
        return []
    shift = -entries[0].header_offset
    if not 0 < shift <= 65536 or sum(entry.file_size for entry in entries) > api.MAX_TOTAL:
        return []
    records, seen = [], set()
    with source.open('rb') as stream, mmap.mmap(stream.fileno(), 0, access=mmap.ACCESS_READ) as data:
        for entry in entries:
            if check is not None:
                check()
            name, flags = entry.orig_filename, entry.flag_bits
            if (not safe_name(name) or name in seen or flags & ~0x816 or
                    entry.compress_type not in (ZIP_STORED, ZIP_DEFLATED) or
                    max(entry.compress_size, entry.file_size) > api.MAX_FILE):
                return []
            raw_name = name.encode('utf-8' if flags & 0x800 else 'cp437')
            lower = max(0, entry.header_offset, records[-1][2] if records else 0)
            upper = min(archive.start_dir - 30, entry.header_offset + shift)
            matches = []
            position = data.find(b'PK\x03\x04', lower, upper + 4)
            while position != -1:
                if check is not None:
                    check()
                _, found_flags, method, _, _, crc, packed, size, name_len, extra_len = struct.unpack_from(
                    '<5H3I2H', data, position + 4)
                end = position + 30 + name_len + extra_len
                if (end <= archive.start_dir and
                        (found_flags, method, crc, packed, size) ==
                        (flags, entry.compress_type, entry.CRC, entry.compress_size, entry.file_size) and
                        data[position + 30:position + 30 + name_len] == raw_name):
                    matches.append((position, entry, end))
                    if len(matches) > 1:
                        return []
                position = data.find(b'PK\x03\x04', position + 1, upper + 4)
            if not matches or (not records and matches[0][0] != 0):
                return []
            seen.add(name)
            records.extend(matches)
    return [(entry, start, records[index + 1][0] if index + 1 < len(records) else archive.start_dir)
            for index, (_, entry, start) in enumerate(records)]


def recover_displaced_zip(source, records, warnings, check):
    # Restore a CR removed before LF only when both the original size and CRC
    # agree. Reserve the work first for the package, reading order and text.
    text_extensions = {'.opf', '.xml', '.ncx', '.html', '.htm', '.xhtml', '.css'}
    records.sort(key=lambda record: posixpath.splitext(record[0].filename)[1].lower() not in text_extensions)
    budget = 256 * 1024 * 1024
    restored = verified = 0
    with source.open('rb') as stream:
        for entry, start, end in records:
            if check is not None:
                check()
            method, size, crc = entry.compress_type, entry.file_size, entry.CRC
            stream.seek(start)
            packed = stream.read(min(entry.compress_size, end - start))
            shortage = entry.compress_size - len(packed)
            if not shortage:
                recovered = checked_zip_payload(packed, method, size, crc)
            else:
                recovered = None
                remaining = min(budget, 24 * 1024 * 1024)
                cost = max(len(packed), size, 1)
                if shortage <= 2 and remaining >= cost:
                    positions = [match.start() for match in islice(
                        re.finditer(rb'\n', packed), remaining // cost + shortage)]
                    for trial in combinations(positions, shortage):
                        if remaining < cost:
                            break
                        if check is not None:
                            check()
                        budget -= cost
                        remaining -= cost
                        offsets = (0, *trial, len(packed))
                        candidate = b'\r'.join(packed[left:right] for left, right in zip(offsets, offsets[1:]))
                        recovered = checked_zip_payload(candidate, method, size, crc)
                        if recovered is not None:
                            restored += 1
                            break
            if recovered is not None:
                verified += 1
                yield entry.filename, recovered, True
    warnings.add(f'Архив EPUB повреждён. По контрольным суммам подтверждено файлов: {verified} из {len(records)}; '
                 f'восстановлено после исправления переводов строк: {restored}.')


def rebuild_scanned_package(api, archive, package_name, warnings, metadata, check):
    """Rebuild a spine only for the recognisable ABBYY scan layout."""
    directory = posixpath.dirname(package_name)
    prefix = directory + '/' if directory else ''
    candidates = [(name, name[len(prefix):]) for name in archive.namelist()
                  if name.startswith(prefix) and name.lower().endswith(('.html', '.htm', '.xhtml'))]
    no_order = 'В повреждённом EPUB отсутствует порядок чтения. Его нельзя надёжно восстановить.'
    pages, parts, reading_order = {}, [], []
    referenced_images, cover = set(), None
    for name, relative in candidates:
        match = re.fullmatch(r'(leaf|part)([0-9]{4})\.html', relative)
        if not match and relative != 'intro.html':
            raise api.ConversionError(no_order)
        kind = match[1] if match else 'intro'
        if archive.getinfo(name).file_size > (api.MAX_FILE if kind == 'part' else 65536):
            raise api.ConversionError(no_order)
        chapter = api.xhtml(archive.read(name))
        has_generator = any(api.tag(n) == 'meta' and n.get('name') == 'generator'
                            and n.get('content', '').casefold().startswith('abbyy to epub tool')
                            for n in chapter.iter())
        if not has_generator:
            raise api.ConversionError(no_order)
        if kind == 'part':
            number = int(match[2])
            if parts and number <= parts[-1]:
                raise api.ConversionError(no_order)
            parts.append(number)
        elif kind == 'leaf':
            pages[int(match[2])] = name
        for node in chapter.iter():
            if api.tag(node) == 'img':
                url = urlsplit(node.get('src', ''))
                if not url.scheme and not url.netloc:
                    image = posixpath.normpath(posixpath.join(directory, unquote(url.path)))
                    referenced_images.add(image)
                    if (not reading_order and kind == 'leaf' and
                            image == prefix + 'images/cover-image.jpg'):
                        cover = image
        reading_order.append(name)
    if not (pages or parts) or (pages and max(pages) - min(pages) >= 5000):
        raise api.ConversionError(no_order)
    mixed = bool(parts) or prefix + 'intro.html' in reading_order
    if mixed and list(pages) != sorted(pages):
        # The writer numbers the scan leaves globally, even when the printed
        # page numbers inside the text start again at the next volume.
        raise api.ConversionError(no_order)

    title = metadata.get('title') or metadata['source_name']
    package = api.element(api.OP, 'package', version='3.0', **{'unique-identifier': 'recovered-id'})
    info = api.element(api.OP, 'metadata')
    package.append(info)
    info.append(api.element(api.DC, 'identifier', 'urn:homelibre:recovered:' + metadata['source_digest'], id='recovered-id'))
    info.append(api.element(api.DC, 'title', title))
    info.append(api.element(api.DC, 'language', metadata.get('language') or 'und'))
    info.append(api.element(api.OP, 'meta', datetime.now(timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ'),
                            property='dcterms:modified'))
    if metadata.get('author'):
        info.append(api.element(api.DC, 'creator', metadata['author']))
    manifest, spine = api.element(api.OP, 'manifest'), api.element(api.OP, 'spine')
    package.extend((manifest, spine))

    def add(name, mime, **attributes):
        identity = f'recovered-{len(manifest)}'
        manifest.append(api.element(api.OP, 'item', id=identity,
                                    href=quote(posixpath.relpath(name, directory or '.')),
                                    **{'media-type': mime}, **attributes))
        return identity

    extra_images = []
    for name in sorted(archive.namelist()):
        if name.startswith(prefix) and (mime := MEDIA.get(posixpath.splitext(name)[1].lower())):
            attributes = {'properties': 'cover-image'} if name == cover else {}
            add(name, mime, **attributes)
            if mime.startswith('image/') and name not in referenced_images:
                extra_images.append(name)

    missing = []
    if not mixed:
        reading_order = []
        for number in range(min(pages), max(pages) + 1):
            if number in pages:
                name = pages[number]
            else:
                missing.append(number)
                basename = f'leaf{number:04}.html'
                name = prefix + basename
                page = api.element(api.XH, 'html')
                head, body = api.element(api.XH, 'head'), api.element(api.XH, 'body')
                head.append(api.element(api.XH, 'title', 'Утраченная страница'))
                body.append(api.element(api.XH, 'p', f'[Исходная страница {basename} отсутствует.]'))
                page.extend((head, body))
                archive.writestr(name, api.serialized(page))
            reading_order.append(name)
    for name in reading_order:
        identity = add(name, 'application/xhtml+xml')
        spine.append(api.element(api.OP, 'itemref', idref=identity))

    if extra_images:
        gallery = api.element(api.XH, 'html')
        head, body = api.element(api.XH, 'head'), api.element(api.XH, 'body')
        caption = 'Иллюстрации без привязки к странице'
        head.append(api.element(api.XH, 'title', caption))
        body.append(api.element(api.XH, 'p', caption))
        for image in extra_images:
            body.append(api.element(api.XH, 'img', alt=posixpath.basename(image),
                                    src=quote(posixpath.relpath(image, directory or '.'))))
        gallery.extend((head, body))
        name = prefix + 'homelibre-recovered-images.xhtml'
        archive.writestr(name, api.serialized(gallery))
        spine.append(api.element(api.OP, 'itemref', idref=add(name, 'application/xhtml+xml')))
        warnings.add(f'Архив EPUB повреждён. Иллюстрации без привязки к странице вынесены в конец книги: {len(extra_images)}.')

    nav = api.element(api.XH, 'html')
    head, body = api.element(api.XH, 'head'), api.element(api.XH, 'body')
    head.append(api.element(api.XH, 'title', 'Оглавление'))
    section = api.element(api.XH, 'nav', **{'{' + api.EP + '}type': 'toc'})
    listing = api.element(api.XH, 'ol')
    entry = api.element(api.XH, 'li')
    entry.append(api.element(api.XH, 'a', title,
                             href=quote(posixpath.relpath(reading_order[0], directory or '.')),
                             **{api.EPUB_START_ONLY: '1'}))
    listing.append(entry)
    section.append(listing)
    body.append(section)
    nav.extend((head, body))
    name = prefix + 'homelibre-recovered-nav.xhtml'
    add(name, 'application/xhtml+xml', properties='nav')
    archive.writestr(name, api.serialized(nav))
    archive.writestr(package_name, api.serialized(package))
    if mixed:
        warnings.add('Архив EPUB повреждён. Исходные метаданные, оглавление и порядок чтения утрачены. '
                     'Доступные файлы текста и сканов расположены в порядке записей архива.')
    else:
        warnings.add('Архив EPUB повреждён. Исходные метаданные и оглавление утрачены. Страницы расположены по номерам файлов.')
    if missing:
        examples = ', '.join(f'leaf{n:04}.html' for n in missing[:20])
        rest = f' и ещё {len(missing) - 20}' if len(missing) > 20 else ''
        warnings.add(f'Архив EPUB повреждён. Отсутствуют файлы страниц: {examples}{rest}. На их месте стоят отметки.')


def recover_chapter_prefix(api, name, data, warnings):
    """Keep the decodable text and HTML from the last, incomplete ZIP record."""
    try:
        encoding = api.epub_xhtml_encoding(data)
        prefix = getincrementaldecoder(encoding)().decode(data, final=False).encode(encoding)
        try:
            document = api.xhtml(prefix)
        except api.ConversionError:
            document = api.html5_epub_document(prefix)
    except (LookupError, UnicodeError, api.ConversionError):
        return None
    body = api.first(document, 'body')
    if api.tag(document) != 'html' or body is None or not (
            api.plain(body) or any(api.tag(node) in {'img', 'svg'} for node in body.iter())):
        return None
    body.append(api.element(api.XH, 'p', f'[Конец раздела EPUB «{name}» отсутствует в архиве.]'))
    warnings.add(f'Архив EPUB повреждён. Сохранено доступное начало раздела «{name}». '
                 'Полную контрольную сумму раздела проверить нельзя.')
    return api.serialized(document)


def recover_declared_package(api, archive, package_name, last_entry, warnings, check):
    """Keep the surviving manifest and mark gaps in the original spine."""
    data = archive.read(package_name)
    package = api.xml(data)
    manifest, spine = api.first(package, 'manifest'), api.first(package, 'spine')
    if manifest is None or spine is None:
        raise api.ConversionError('В повреждённом EPUB не сохранился порядок чтения.')
    paths = {}
    for item in api.children(manifest, 'item'):
        if check is not None:
            check()
        path, fragment = archive.resolve(package_name, item.get('href', ''))
        if path is not None and (not safe_name(path) or any(ord(character) < 32 for character in path)):
            raise api.ConversionError('В повреждённом EPUB есть некорректный адрес ресурса.')
        if path is not None and not fragment:
            paths[item.get('id')] = (path, item)

    linear = dict.fromkeys(entry.get('idref') for entry in api.children(spine, 'itemref')
                           if entry.get('linear', '').lower() != 'no')
    chapters = dict.fromkeys(paths[identity][0] for identity in linear if identity in paths and
                             paths[identity][1].get('media-type') in api.EPUB_XHTML_TYPES and
                             'nav' not in paths[identity][1].get('properties', '').split())
    additions = {}
    if last_entry is not None and last_entry[0] in chapters:
        name, prefix = last_entry
        if recovered := recover_chapter_prefix(api, name, prefix, warnings):
            additions[name] = recovered

    missing = [name for name in chapters if name not in archive.names and name not in additions]
    if not additions and not any(name in archive.names for name in chapters):
        raise api.ConversionError('В повреждённом EPUB не сохранилось ни одной главы для чтения.')
    if len(archive.names) + len(additions) + len(missing) > api.MAX_ENTRIES:
        raise api.ConversionError('В EPUB слишком много разделов для восстановления.')
    metadata = api.first(package, 'metadata')
    cover_ids = ({meta.get('content') for meta in api.children(metadata, 'meta') if meta.get('name') == 'cover'}
                 if metadata is not None else set())
    cover = next((path for identity, (path, item) in paths.items() if path in archive.names and
                  (identity in cover_ids or 'cover-image' in item.get('properties', '').split()) and
                  item.get('media-type', '').startswith('image/') and
                  item.get('media-type') not in api.EPUB_MISLABELED_XHTML_TYPES), None)
    cover_pages = set()
    guide = api.first(package, 'guide')
    if cover and guide is not None:
        for item in api.children(guide, 'reference'):
            if item.get('type') == 'cover':
                try:
                    path, fragment = archive.resolve(package_name, item.get('href', ''))
                except (api.ConversionError, ValueError):
                    continue
                if path in missing and not fragment:
                    cover_pages.add(path)
    for name in missing:
        document = api.element(api.XH, 'html')
        head, body = api.element(api.XH, 'head'), api.element(api.XH, 'body')
        head.append(api.element(api.XH, 'title', 'Раздел EPUB отсутствует'))
        if name in cover_pages:
            body.append(api.element(api.XH, 'img', alt='Сохранившаяся обложка EPUB',
                                    src=quote(posixpath.relpath(cover, posixpath.dirname(name) or '.'))))
        body.append(api.element(api.XH, 'p', f'[В архиве EPUB отсутствует раздел «{name}».]'))
        document.extend((head, body))
        additions[name] = api.serialized(document)
    if missing:
        warnings.add(f'В архиве EPUB отсутствуют файлы из порядка чтения ({len(missing)}). '
                     'В книге отмечены следующие пропуски: ' + ', '.join(missing) + '.')

    removed = {identity: path for identity, (path, _) in paths.items()
               if path not in archive.names and path not in additions}
    if not removed:
        return additions, {}
    for identity in removed:
        manifest.remove(paths[identity][1])
    for entry in api.children(spine, 'itemref'):
        if entry.get('idref') in removed:
            spine.remove(entry)
    if spine.get('toc') in removed:
        del spine.attrib['toc']
    for item in api.children(manifest, 'item'):
        for name in ('fallback', 'fallback-style', 'media-overlay'):
            if item.get(name) in removed:
                del item.attrib[name]
    warnings.add('Архив EPUB повреждён. Отсутствуют ресурсы: ' + ', '.join(dict.fromkeys(removed.values())) + '.')
    return additions, {package_name: api.serialized(package)}


def recover(api, source, output, warnings, metadata, check=None, *, displaced_records=()):
    verified = output.with_name('verified.epub')
    names, last_entry = set(), None
    entries = (recover_displaced_zip(source, displaced_records, warnings, check) if displaced_records else
               recoverable_entries(api, source, check))
    with closing(entries), ZipFile(verified, 'x', compression=ZIP_DEFLATED) as archive:
        archive.writestr('mimetype', MIME, compress_type=ZIP_STORED)
        for name, data, complete in entries:
            if not complete:
                last_entry = (name, data)
                break
            if name == 'mimetype':
                if data != MIME:
                    raise api.ConversionError('Не удалось подтвердить формат повреждённого EPUB.')
            else:
                archive.writestr(name, data)
            names.add(name)
    if 'mimetype' not in names and CONTAINER not in names:
        raise api.ConversionError('Не удалось подтвердить формат повреждённого EPUB.')
    archive = api.EpubArchive(verified)
    try:
        recovered_container = CONTAINER not in names
        if recovered_container:
            packages = [name for name in names if name.lower().endswith('.opf')]
            if len(packages) != 1:
                raise api.ConversionError('В повреждённом EPUB отсутствует описание контейнера и нельзя однозначно определить основной пакет.')
            package = packages[0]
            document = api.xml(archive.read(package))
            if document.tag != f'{{{api.OP}}}package' or api.first(document, 'metadata') is None:
                raise api.ConversionError('В повреждённом EPUB не найден основной пакет книги.')
        else:
            container = api.xml(archive.read(CONTAINER))
            packages = [unquote(node.get('full-path', '')) for node in container.iter() if api.tag(node) == 'rootfile']
            if len(packages) != 1 or not safe_name(packages[0]) or not packages[0].endswith('.opf'):
                raise api.ConversionError('В повреждённом EPUB не найден основной пакет книги.')
            package = packages[0]
            if 'mimetype' not in names:
                if container.tag != f'{{{api.CN}}}container' or package not in names:
                    raise api.ConversionError('Не удалось подтвердить формат повреждённого EPUB.')
                document = api.xml(archive.read(package))
                if document.tag != f'{{{api.OP}}}package' or api.first(document, 'metadata') is None:
                    raise api.ConversionError('В повреждённом EPUB не найден основной пакет книги.')
                warnings.add('Архив EPUB повреждён. Тип книги подтверждён по сохранившемуся контейнеру и пакету.')
        additions, replacements = (recover_declared_package(api, archive, package, last_entry, warnings, check)
                                   if package in names else ({}, {}))
    finally:
        archive.close()
    if recovered_container:
        container = api.element(api.CN, 'container', version='1.0')
        rootfiles = api.element(api.CN, 'rootfiles')
        rootfiles.append(api.element(api.CN, 'rootfile', **{'full-path': quote(package),
                                                           'media-type': 'application/oebps-package+xml'}))
        container.append(rootfiles)
        additions[CONTAINER] = api.serialized(container)
        warnings.add('Архив EPUB повреждён. Описание контейнера восстановлено из сохранившегося пакета книги.')
    if package not in names:
        with ZipFile(verified, 'a', compression=ZIP_DEFLATED) as archive:
            rebuild_scanned_package(api, archive, package, warnings, metadata, check)
    if additions or replacements:
        api.copy_epub_with_repaired_markup(verified, output, {}, check, additions=additions, replacements=replacements)
    else:
        verified.rename(output)
    if not displaced_records:
        warnings.add('Архив EPUB повреждён. Сохранены записи с подтверждённой контрольной суммой. Конец книги мог не сохраниться.')
