"""Optional export image compression; local Windows codec, no source changes (MIT)."""
import base64
import copy
import hashlib
import importlib.util
import json
from pathlib import Path
import posixpath
import re
import subprocess
import tempfile
import time
import zipfile
import zlib

PROFILES = ('high', 'balanced', 'economy')
PACKING_PROFILES = (*PROFILES, 'maximum')
SCAN_PROFILES = ('original', *PACKING_PROFILES)
OMITTED_IMAGE = '[Изображение не включено в эту копию]'


class NoTextContent(ValueError):
    pass


def deflated_blocks_size(blocks):
    encoder = zlib.compressobj(6, zlib.DEFLATED, -15)
    written = sum(len(encoder.compress(block)) for block in blocks)
    return written + len(encoder.flush())


def deflated_size(source):
    """Count raw ZIP deflate bytes without a second full-size temporary file."""
    if isinstance(source, (bytes, bytearray)):
        return deflated_blocks_size(source[at:at+256*1024] for at in range(0,len(source),256*1024))
    with Path(source).open('rb') as stream:
        return deflated_blocks_size(iter(lambda: stream.read(256*1024), b''))


def remove_nodes(root, predicate, replacement=None):
    """Keep the text following an inline picture, including its exact spaces."""
    removed = 0
    for parent in root.iter():
        for child in list(parent):
            if predicate(child):
                at = list(parent).index(child)
                substitute = replacement(parent,child) if replacement is not None else None
                if substitute is not None:
                    substitute.tail = child.tail
                    parent.remove(child); parent.insert(at,substitute)
                    removed += 1
                    continue
                if child.tail:
                    if at: parent[at-1].tail = (parent[at-1].tail or '') + child.tail
                    else: parent.text = (parent.text or '') + child.tail
                parent.remove(child); removed += 1
    return removed


def image_note(api, parent, fb2, text=OMITTED_IMAGE):
    if fb2 and api.tag(parent) == 'coverpage': return None
    namespace = api.FB if fb2 else api.XH
    inline = {'p','strong','emphasis','style','a','strikethrough','sub','sup','code','v','text-author',
              'subtitle','td','th','span','em','b','i','small','label'}
    note = api.element(namespace,'emphasis' if fb2 else 'em',text)
    if api.tag(parent) in inline: return note
    paragraph = api.element(namespace,'p'); paragraph.append(note)
    if fb2 and api.tag(parent) == 'body':
        section = api.element(namespace,'section'); section.append(paragraph)
        return section
    return paragraph


def readable_text(api, root, fb2):
    # A cover, page heading, image alt label or hidden SVG text is not a book's
    # textual body. Never turn an image-only book into an apparently valid stub.
    excluded = {'title','image','binary'} if fb2 else {
        'h1','h2','h3','h4','h5','h6','img','svg','picture','script','style','nav','head'}

    def has_text(node):
        return bool((node.text or '').strip()) or any(
            (child.tail or '').strip() or (api.tag(child) not in excluded and has_text(child))
            for child in node)

    return any(has_text(node) for node in root.iter() if api.tag(node) == 'body')


def fb2_encoding(data):
    declaration = re.match(br'\s*<\?xml[^>]*encoding=[\'\"]([^\'\"]+)',data.lstrip(b'\xef\xbb\xbf'))
    return declaration[1].decode('ascii') if declaration else 'utf-8'


def strip_fb2_css_images(api, stylesheet, references, remove_inline):
    if not stylesheet.text:
        return
    def replace(reference, original):
        identity = reference.lstrip('#').partition('#')[0]
        if identity in references or (remove_inline and reference.lower().startswith('data:image/')):
            return 'none'
        return original
    stylesheet.text = api.rewrite_css_urls(stylesheet.text, replace)


def strip_fb2(api, root, only=None, note=OMITTED_IMAGE):
    href = '{'+api.XL+'}href'
    if only is None:
        references = {n.get(href, '').lstrip('#') for n in root.iter() if api.tag(n) == 'image'}
        references.update(n.get('id','') for n in root.iter() if api.tag(n) == 'binary' and
                          n.get('content-type','').lower().startswith('image/'))
        references.discard('')
    else:
        references = {only}
    count = remove_nodes(root, lambda n: api.tag(n) == 'image' and (only is None or n.get(href) == '#'+only),
                         lambda parent,_: image_note(api,parent,True,note))
    binaries = remove_nodes(root, lambda n: api.tag(n) == 'binary' and
                            (n.get('id') in references or (only is None and n.get('content-type','').lower().startswith('image/'))))
    count = max(count,binaries)
    remove_nodes(root, lambda n: api.tag(n) == 'coverpage' and not len(n))
    for node in root.iter():
        if api.tag(node) == 'stylesheet':
            strip_fb2_css_images(api, node, references, only is None)
    # Links to illustrations may still have useful captions. Keep that text,
    # while removing only their now missing image target. Footnotes stay links.
    for parent in list(root.iter()):
        for node in list(parent):
            target = node.get(href,'')
            if target.lstrip('#') not in references or (only is not None and target != '#'+only): continue
            at = list(parent).index(node)
            if node.text:
                if at: parent[at-1].tail = (parent[at-1].tail or '') + node.text
                else: parent.text = (parent.text or '') + node.text
            nested = list(node)
            parent.remove(node)
            for offset, child in enumerate(nested): parent.insert(at+offset,child)
            if node.tail:
                if at+len(nested): parent[at+len(nested)-1].tail = (parent[at+len(nested)-1].tail or '') + node.tail
                else: parent.text = (parent.text or '') + node.tail
    return count


def without_images(api, book, destination, target_extension, warnings=None, *, generated_fb2=False):
    """Write a complete text-only candidate; caller publishes it atomically."""
    if target_extension == '.fb2':
        if generated_fb2:
            # EPUB conversion emits only image binaries. Their references and
            # MIME types are needed to remove them, but their base64 is not.
            root = api.parse_fb2_file(book, api.MAX_LARGE_FB2_OUTPUT, keep_binary_data=False,
                                      maximum_nodes=10_000_000)
            encoding = 'utf-8'
        else:
            original = book.read_bytes()
            if warnings is None:
                root = api.xml(original, api.MAX_TOTAL)
            else:
                root, _ = api.read_fb2(original, api.MAX_TOTAL, warnings)
            encoding = fb2_encoding(original)
        has_text = readable_text(api,root,True)
        count = strip_fb2(api, root)
        if count and not has_text:
            raise NoTextContent('В книге изображения содержат сами страницы. Сохраните книгу в FB2 или EPUB с изображениями.')
        # Keep legacy Cyrillic encodings: deleting a small cover should not
        # double the text payload just because UTF-8 uses two bytes per letter.
        api.ET.ElementTree(root).write(destination, encoding=encoding, xml_declaration=True)
        return count
    with zipfile.ZipFile(book) as source:
        packages, resources, image_ids, changed, removed = {}, {}, {}, {}, set()
        covers = set()
        count = 0
        for entry in source.infolist():
            if not entry.filename.lower().endswith('.opf'): continue
            package = api.xml(source.read(entry)); packages[entry.filename] = package
            covers.update(source_name(entry.filename,n.get('href','')) for n in package.iter()
                          if api.tag(n) == 'reference' and n.get('type') == 'cover')
            image_ids[entry.filename] = set()
            for node in package.iter():
                if api.tag(node) != 'item': continue
                name = source_name(entry.filename, node.get('href',''))
                media = node.get('media-type','').lower()
                resources[name] = media
                if media.startswith('image/'):
                    removed.add(name); image_ids[entry.filename].add(node.get('id',''))
        if not packages: raise api.ConversionError('В EPUB отсутствует каталог ресурсов.')
        # Include unlisted image resources too, without guessing that a font or
        # an arbitrary attachment with a numeric name must be an illustration.
        image_suffixes = {'.png','.jpg','.jpeg','.gif','.webp','.jxl','.bmp','.tif','.tiff','.svg','.avif','.ico'}
        removed.update(e.filename for e in source.infolist()
                       if posixpath.splitext(e.filename.lower())[1] in image_suffixes)
        count += len(removed)
        # A text-only EPUB no longer depends on FLibrary's image sidecars.
        # Recognize the reserved index by structure too: similarly named
        # attachments with unrelated data must remain byte-identical.
        def unique_object(pairs):
            value = {}
            for key, item in pairs:
                if key in value: raise ValueError('Duplicate image-index field')
                value[key] = item
            return value
        def image_index(entry):
            if (posixpath.basename(entry.filename).casefold() != 'flibraryimageindex.json' or
                    entry.file_size > 1024 * 1024):
                return False
            try:
                rows = json.loads(source.read(entry).decode('utf-8-sig'), object_pairs_hook=unique_object)
            except (ValueError, UnicodeError):
                return False
            if not isinstance(rows, list): return False
            for row in rows:
                if (not isinstance(row, dict) or set(row) != {'id', 'num'} or
                        not isinstance(row['id'], str) or type(row['num']) is not int or
                        not -1 <= row['num'] <= 2**31-1):
                    return False
                # Index IDs are ZIP member names, not OPF hrefs: a literal '#'
                # or percent sign must not be decoded as a URI fragment.
                path = posixpath.normpath(row['id'])
                if (':' in path or '\\' in row['id'] or path.startswith(('/', '../')) or path in ('', '.', '..') or
                        (path not in removed and posixpath.splitext(path.lower())[1] not in image_suffixes)):
                    return False
            return True
        removed.update(entry.filename for entry in source.infolist() if image_index(entry))
        has_text = False
        documents = {}
        for name, media in resources.items():
            if media != 'application/xhtml+xml' or name in removed: continue
            root = api.xhtml(source.read(name)); documents[name] = root
            textual = readable_text(api, root, False)
            has_text = has_text or textual
            if name in covers and not textual:
                removed.add(name)
                continue
            deleted = remove_nodes(root, lambda n: api.tag(n) in {'img','svg','picture'} or
                                  (api.tag(n) in {'object','embed'} and
                                   (n.get('type','').startswith('image/') or source_name(name,n.get('data',n.get('src',''))) in removed)),
                                   lambda parent,_: image_note(api,parent,False))
            count = max(count,deleted)
        if count and not has_text:
            raise NoTextContent('В книге изображения содержат сами страницы. Сохраните книгу в FB2 или EPUB с изображениями.')
        def missing(base, value):
            return bool(value) and (source_name(base, value) in removed or value.lower().startswith('data:image/'))
        def css(text, base):
            return api.rewrite_css_urls(text, lambda ref, token: 'none' if missing(base,ref) else token)
        for name, root in documents.items():
            if name in removed: continue
            remove_nodes(root, lambda n: api.tag(n) == 'link' and missing(name,n.get('href','')))
            for node in root.iter():
                for attribute in ('href','src','poster','data','{'+api.XL+'}href'):
                    if missing(name,node.get(attribute,'')):
                        node.attrib.pop(attribute,None)
                        if api.tag(node) == 'a': node.tag = '{'+api.XH+'}span'
                if 'style' in node.attrib: node.set('style',css(node.get('style'),name))
                if api.tag(node) == 'style' and node.text: node.text = css(node.text,name)
            changed[name] = api.serialized(root)
        for name, package in packages.items():
            ids = image_ids[name]
            ids.update(n.get('id','') for n in package.iter()
                       if api.tag(n) == 'item' and missing(name,n.get('href','')))
            remove_nodes(package, lambda n:
                (api.tag(n) == 'item' and n.get('id','') in ids) or
                (api.tag(n) == 'itemref' and n.get('idref','') in ids) or
                (api.tag(n) == 'reference' and missing(name,n.get('href',''))) or
                (api.tag(n) == 'meta' and n.get('name') == 'cover' and n.get('content') in ids))
            removed_fb2_images = set()
            for node in package.iter():
                if image_metadata := api.epub_custom_metadata_value(node, api.FB2_IMAGES_METADATA):
                    saved = json.loads(image_metadata)
                    if not isinstance(saved,dict) or any(not isinstance(k,str) or not isinstance(v,str) for k,v in saved.items()):
                        raise api.ConversionError('Повреждены исходные ресурсы FB2 в EPUB.')
                    retained = {path:identity for path,identity in saved.items() if not missing(name,path)}
                    removed_fb2_images.update(set(saved.values()) - set(retained.values()))
                    api.set_epub_custom_metadata_value(node, api.FB2_IMAGES_METADATA, json.dumps(retained, ensure_ascii=False))
                if description_metadata := api.epub_custom_metadata_value(node, api.FB2_DESCRIPTION_METADATA):
                    description = api.xml(base64.b64decode(description_metadata,validate=True))
                    strip_fb2(api,description)
                    api.set_epub_custom_metadata_value(node, api.FB2_DESCRIPTION_METADATA,
                                                      base64.b64encode(api.serialized(description)).decode('ascii'))
            for node in package.iter():
                if stylesheet_metadata := api.epub_custom_metadata_value(node, api.FB2_STYLESHEETS_METADATA):
                    saved = json.loads(stylesheet_metadata)
                    if not isinstance(saved, list) or any(not isinstance(value, str) for value in saved):
                        raise api.ConversionError('Повреждены исходные таблицы стилей FB2 в EPUB.')
                    stylesheets = [api.xml(base64.b64decode(value, validate=True)) for value in saved]
                    for stylesheet in stylesheets:
                        strip_fb2_css_images(api, stylesheet, removed_fb2_images, True)
                    value = json.dumps([base64.b64encode(api.serialized(style)).decode('ascii')
                                        for style in stylesheets])
                    api.set_epub_custom_metadata_value(node, api.FB2_STYLESHEETS_METADATA, value)
            changed[name] = api.serialized(package)
        for name, media in resources.items():
            if name in removed: continue
            if media == 'application/x-dtbncx+xml':
                root = api.xml(source.read(name))
                remove_nodes(root, lambda n: api.tag(n) == 'navPoint' and
                             any(api.tag(c) == 'content' and missing(name,c.get('src','')) for c in n))
                changed[name] = api.serialized(root)
            elif media == 'text/css':
                data = source.read(name)
                try: changed[name] = css(data.decode('utf-8-sig'),name).encode('utf-8')
                except UnicodeError:
                    raise api.ConversionError('Неизвестная кодировка CSS при удалении изображений.')
        with zipfile.ZipFile(destination,'w',compression=zipfile.ZIP_DEFLATED) as output:
            for entry in source.infolist():
                if entry.filename in removed: continue
                output.writestr(entry.filename,changed.get(entry.filename,source.read(entry)),
                                compress_type=zipfile.ZIP_STORED if entry.filename=='mimetype' else zipfile.ZIP_DEFLATED)
    return count


def mime(data):
    if data.startswith(b'\xff\xd8\xff'): return 'image/jpeg'
    if data.startswith(b'\x89PNG\r\n\x1a\n'): return 'image/png'
    if data.startswith(b'RIFF') and data[8:12] == b'WEBP': return 'image/webp'
    return None


def native_image(api, data, tools_root):
    """Decode WebP explicitly, without depending on Windows WIC extensions."""
    if mime(data) != 'image/webp': return data
    if data[12:16] == b'VP8X' and len(data) > 20 and data[20] & 2:
        raise api.ConversionError('Анимированный WebP сохранён без изменения; сжатие не должно удалять кадры.')
    class DecoderContext:
        def __init__(self): self.tools_root = Path(tools_root)
        def fail(self, reason): raise api.ConversionError(reason)
        def require(self, component, reason): raise api.ComponentRequired(component, reason)
    spec = importlib.util.spec_from_file_location('homelibre_quality_webp', Path(__file__).with_name('image_input.py'))
    decoder = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(decoder)
    decoded = decoder.decode_webp(DecoderContext(), data)
    if len(decoded) > 16*1024*1024:
        raise api.ConversionError('Декодированное изображение WebP превышает 16 МБ.')
    return decoded


def estimate_image_samples(pictures):
    # A handful of JPEGs can compress very differently from the PNGs that
    # dominate a book. Sample them separately even when their sizes overlap.
    groups = {}
    for index, picture in enumerate(pictures):
        kind = mime(picture)
        png_color = picture[25] if kind == 'image/png' and len(picture) > 25 else None
        if png_color not in (0, 2, 3, 4, 6):
            png_color = None
        groups.setdefault((kind, png_color), []).append(index)
    counts = dict.fromkeys(groups, 1)
    for _ in range(min(9, len(pictures)) - len(groups)):
        kind = max((kind for kind in groups if counts[kind] < len(groups[kind])),
                   key=lambda kind: len(groups[kind]) / (counts[kind] + 1))
        counts[kind] += 1

    indices, weights = [], []
    for kind, group in groups.items():
        group.sort(key=lambda index: len(pictures[index]))
        count = counts[kind]
        if count == 1:
            selected = [group[len(group) // 2]]
        else:
            selected = [group[round(at * (len(group) - 1) / (count - 1))]
                        for at in range(count)]
        group_weights = [0] * len(selected)
        for index in group:
            closest = min(range(len(selected)),
                          key=lambda at: abs(len(pictures[index]) - len(pictures[selected[at]])))
            group_weights[closest] += len(pictures[index])
        indices.extend(selected)
        weights.extend(total / len(pictures[index]) for total, index in zip(group_weights, selected))
    return indices, weights


def image_storage(target_extension, container=None):
    if container == 'fb2-zip':
        if target_extension != '.fb2': raise ValueError('ZIP-контекст допустим только для FB2.')
        return container
    if container not in (None, 'raw'): raise ValueError('Неизвестный контейнер изображений.')
    return container or ('epub' if target_extension in {'.epub', '.docx', '.odt', '.cbz'} else 'raw')


def select_container_profiles(result, profile, storage, layout=False):
    """Reuse clearer candidates when they cost less in the actual container."""
    if storage == 'raw': return result
    if storage not in ('epub', 'fb2-zip'): raise ValueError('Неизвестный контейнер изображений.')
    order = SCAN_PROFILES if layout else PACKING_PROFILES
    chosen, costs = {}, {}
    def cost(data):
        key = id(data)
        if key not in costs:
            costs[key] = deflated_size(base64.b64encode(data) if storage == 'fb2-zip' else data)
        return costs[key]
    for at, name in enumerate(order):
        if name not in result: continue
        predecessors = [result[p] for p in order[:at+1] if p in result]
        if layout:
            chosen[name] = [[min((source[i][half] for source in predecessors), key=cost)
                             for half in range(len(pages))] for i,pages in enumerate(result[name])]
        else:
            chosen[name] = [min((source[i] for source in predecessors), key=cost)
                            for i in range(len(result[name]))]
    # min() keeps the earlier, clearer profile when compressed costs tie.
    if profile not in ('estimate', 'estimate-maximum'): chosen = {profile: chosen[profile]}
    if '_unsplit' in result: chosen['_unsplit'] = result['_unsplit']
    return chosen


def run(api, tool, pictures, directory, profile, progress, layout=None, storage='raw', check=None, grayscale=False, tools_root=None, preserve_format=False):
    # An unsplit color PNG is already the original and high scan candidate.
    # Compare it with the balanced result without also encoding Economy.
    reuse_scan_original = (layout == 'keep' and profile == 'balanced' and storage != 'raw' and
                           not grayscale and all(mime(data) == 'image/png' for data in pictures))
    native_profile = ('estimate' if storage != 'raw' and profile in ('balanced', 'economy') and
                      not reuse_scan_original else profile)
    if storage != 'raw' and profile == 'maximum':
        native_profile = 'estimate-maximum'
    # Existing helpers already encode predecessors before economy, so asking
    # for their results does not decode the input again. Their estimate API
    # accepts at most nine images; all callers keep their batches within it.
    if native_profile in ('estimate', 'estimate-maximum') and len(pictures) > 9:
        raise api.ConversionError('Слишком большая порция оценки изображений.')
    source, output, log = directory/'images.zip', directory/'encoded.zip', directory/'codec.log'
    source.unlink(missing_ok=True); output.unlink(missing_ok=True)
    with zipfile.ZipFile(source, 'w', compression=zipfile.ZIP_STORED) as archive:
        for index, data in enumerate(pictures):
            if check is not None: check()
            archive.writestr(f'{index:05d}', native_image(api, data, tools_root or Path(tool).parent.parent))
    with log.open('wb') as stream:
        arguments = [str(tool), '--scan-images' if layout else '--export-images', str(source), str(output), native_profile]
        if layout: arguments.append(layout)
        if grayscale: arguments.append('--grayscale')
        if preserve_format: arguments.append('--keep-format')
        process = subprocess.Popen(arguments,
                                   stdout=stream, stderr=subprocess.STDOUT,
                                   creationflags=getattr(subprocess, 'CREATE_NO_WINDOW', 0))
        started = time.monotonic(); last = 0
        try:
            while process.poll() is None:
                if check is not None: check()
                if time.monotonic()-started > 1800: raise api.ConversionError('Сжатие изображений превысило 30 минут.')
                if log.stat().st_size > 1024*1024: raise api.ConversionError('Слишком большой отчёт сжатия изображений.')
                lines = [s.split() for s in log.read_text(encoding='utf-8', errors='replace').splitlines() if s.startswith('IMAGE ')]
                if lines and len(lines[-1]) == 3:
                    completed, total = map(int, lines[-1][1:])
                    if completed > last:
                        stage = ('scan-estimates' if layout else 'image-estimates') if profile in ('estimate', 'estimate-maximum') else 'optimizing-images'
                        progress(stage, completed, total); last = completed
                time.sleep(.05)
        finally:
            if process.poll() is None: process.kill()
            process.wait()
    if process.returncode or not output.is_file():
        detail = '\n'.join(s for s in log.read_bytes()[-1800:].decode('utf-8', errors='replace').splitlines() if not s.startswith('IMAGE '))
        if layout and ((native_profile in ('maximum', 'estimate-maximum') and 'Unknown scan quality.' in detail)
                       or (grayscale and 'Expected image processing command.' in detail)):
            raise api.ComponentRequired('ImageProcessing', 'Для выбранной обработки сканов обновите модуль HomeLibre Images.')
        raise api.ConversionError('Не удалось подготовить изображения для экспорта. '+detail)
    if native_profile == 'estimate':
        profiles = SCAN_PROFILES[:-1] if layout else PROFILES
    elif native_profile == 'estimate-maximum':
        profiles = SCAN_PROFILES if layout else PACKING_PROFILES
    else:
        profiles = (profile,)
    with zipfile.ZipFile(output) as archive:
        if layout:
            allowed = {f'{p}/{i:05d}-{half}' for p in profiles for i in range(len(pictures)) for half in (0,1)}
            required = {f'{p}/{i:05d}-0' for p in profiles for i in range(len(pictures))}
            names = set(archive.namelist())
            if not required <= names <= allowed or len(archive.infolist()) != len(names):
                raise api.ConversionError('Неполный результат обработки сканов.')
            result = {}
            for p in profiles:
                result[p] = []
                for i in range(len(pictures)):
                    pages = []
                    for half in (0,1):
                        name = f'{p}/{i:05d}-{half}'
                        if name not in names: continue
                        if not 0 < archive.getinfo(name).file_size <= 16*1024*1024:
                            raise api.ConversionError('Некорректный размер страницы скана.')
                        data = archive.read(name)
                        if not mime(data): raise api.ConversionError('Некорректная страница скана.')
                        pages.append(data)
                    result[p].append(pages)
            if reuse_scan_original:
                result['original'] = [[data] for data in pictures]
            if len({tuple(map(len, frames)) for frames in result.values()}) != 1:
                raise api.ConversionError('Число разделённых страниц зависит от качества.')
            result['_unsplit'] = [int(line.split()[1]) for line in log.read_text(encoding='utf-8').splitlines()
                                  if line.startswith('SCAN_UNSPLIT ')]
            if any(not 0 <= index < len(pictures) for index in result['_unsplit']):
                raise api.ConversionError('Некорректный отчёт границ сканов.')
            return select_container_profiles(result,profile,storage,True)
        expected = {f'{p}/{i:05d}' for p in profiles for i in range(len(pictures))}
        if set(archive.namelist()) != expected or len(archive.infolist()) != len(expected):
            raise api.ConversionError('Неполный результат сжатия изображений.')
        result = {}
        for p in profiles:
            result[p] = []
            for i, original in enumerate(pictures):
                entry = archive.getinfo(f'{p}/{i:05d}')
                webp = mime(original) == 'image/webp'
                limit = 16*1024*1024 if grayscale or webp else len(original)
                if not 0 < entry.file_size <= limit: raise api.ConversionError('Некорректный размер сжатого изображения.')
                if p == 'high' and entry.file_size == len(original):
                    # Reuse an exact source candidate without keeping another
                    # nine originals in a 32-bit process. Older compatible
                    # helpers may produce a different high profile; retain it.
                    with archive.open(entry) as stream:
                        position = 0; identical = True
                        while True:
                            block = stream.read(256*1024)
                            if not block: break
                            identical = identical and block == original[position:position+len(block)]
                            position += len(block)
                    data = original if identical and position == len(original) else archive.read(entry)
                else: data = archive.read(entry)
                if not mime(data): raise api.ConversionError('Некорректное сжатое изображение.')
                if preserve_format and mime(data) != mime(original):
                    raise api.ConversionError('Модуль изображений изменил исходный формат ресурса; книга сохранена.')
                if webp and not grayscale and (p == 'high' or len(data) >= len(original)):
                    data = original
                result[p].append(data)
    return select_container_profiles(result,profile,storage)


def compressed_image_hashes(api, book, extension, check):
    """Read raster witnesses from an already verified old compressed book."""
    outputs = set()
    if extension == '.fb2':
        for node in api.xml(book.read_bytes()):
            check()
            if api.tag(node) != 'binary':
                continue
            data = base64.b64decode(''.join((node.text or '').split()), validate=True)
            if mime(data):
                outputs.add(hashlib.sha256(data).hexdigest())
    elif extension in {'.epub', '.docx', '.odt', '.cbz'}:
        members = None if extension == '.epub' else api.packing_image_members(book, extension, check)
        with zipfile.ZipFile(book) as archive:
            for entry in archive.infolist():
                check()
                if members is not None and entry.filename not in members:
                    continue
                if not 0 < entry.file_size <= 16 * 1024 * 1024:
                    continue
                with archive.open(entry) as stream:
                    if not mime(stream.read(12)):
                        continue
                outputs.add(hashlib.sha256(archive.read(entry)).hexdigest())
    return sorted(outputs)


def fb2_blocks(stream, end, check):
    while (remaining := end - stream.tell()) > 0:
        if check is not None:
            check()
        block = stream.read(min(256 * 1024, remaining))
        if not block:
            raise OSError('Не удалось прочитать подготовленный FB2.')
        yield block


def fb2_markup(book, entries, check):
    with book.open('rb') as stream:
        for entry in entries:
            yield from fb2_blocks(stream, entry.payload_start, check)
            stream.seek(entry.payload_end)
        yield from fb2_blocks(stream, book.stat().st_size, check)


def generated_fb2_images(api, book, entries, check):
    pictures, used = [], []
    total = 0
    with book.open('rb') as stream:
        for entry in entries:
            if check is not None:
                check()
            stream.seek(entry.payload_start)
            length = entry.payload_end - entry.payload_start
            if not mime(base64.b64decode(stream.read(min(16, length)), validate=True)):
                continue
            if len(used) >= 5000 or total + length * 3 // 4 > api.MAX_TOTAL + 2:
                raise api.ConversionError('Изображения превышают предел экспорта.')
            stream.seek(entry.payload_start)
            data = base64.b64decode(stream.read(length), validate=True)
            pictures.append(data)
            used.append(entry)
            total += len(data)
    return pictures, used


def replace_generated_fb2_images(api, book, destination, entries, originals, encoded, check):
    with book.open('rb') as stream, destination.open('xb') as output:
        for entry, original, changed in zip(entries, originals, encoded):
            if original == changed:
                continue
            for block in fb2_blocks(stream, entry.start, check):
                output.write(block)
            api.write_fb2_binary(output, entry.name, mime(changed), changed)
            stream.seek(entry.end)
        for block in fb2_blocks(stream, book.stat().st_size, check):
            output.write(block)


def apply(api, book, target_extension, profile, tools_root, progress, options_file=None, choice_file=None, warnings=None, container=None, check=None, grayscale=False, measurement=None,
          preserve_image=None, image_history_report=None, fb2_binary_ranges=None):
    storage = image_storage(target_extension,container)
    if profile == 'original':
        if not grayscale: return
        profile = 'high'
    if profile not in (*PACKING_PROFILES, 'ask', 'none'): raise api.ConversionError('Неизвестное качество изображений.')
    if profile == 'none':
        with tempfile.TemporaryDirectory(prefix='homelibre-image-quality-', dir=book.parent) as temporary:
            candidate = Path(temporary)/('text-only'+target_extension)
            try:
                removed = without_images(api, book, candidate, target_extension,
                                         generated_fb2=fb2_binary_ranges is not None)
            except NoTextContent as error: raise api.ConversionError(str(error)) from error
            candidate.replace(book)
            if removed and warnings is not None:
                warnings.add('Книга сохранена без изображений и обложки. Исходная книга сохранена.')
        return
    pictures, identities = [], []
    preserve_format = target_extension in {'.docx', '.odt', '.cbz'}
    members = api.packing_image_members(book, target_extension, check) if preserve_format else None
    root = None
    if fb2_binary_ranges is not None:
        pictures, identities = generated_fb2_images(api, book, fb2_binary_ranges, check)
        if profile == 'ask':
            overhead = book.stat().st_size - sum(entry.payload_end - entry.payload_start for entry in identities)
            zip_overhead = deflated_blocks_size(fb2_markup(book, identities, check))
    elif target_extension == '.fb2':
        original_bytes = book.read_bytes()
        encoding = fb2_encoding(original_bytes)
        root = api.xml(original_bytes, api.MAX_TOTAL)
        del original_bytes
        for node in root:
            if api.tag(node) != 'binary': continue
            data = base64.b64decode(''.join((node.text or '').split()), validate=True)
            if mime(data): pictures.append(data); identities.append(node)
        # Rewritten FB2 binaries use one base64 string. Do not count the source's
        # formatting whitespace as text that will survive image re-encoding.
        texts = [node.text for node in identities]
        for node in identities: node.text = None
        stripped = api.ET.tostring(root,encoding=encoding,xml_declaration=True)
        overhead = len(stripped)
        zip_overhead = deflated_size(stripped)
        for node,text in zip(identities,texts): node.text = text
        del texts
    else:
        with zipfile.ZipFile(book) as archive:
            for entry in archive.infolist():
                # Only raster resources: SVG, fonts and text are never rasterized.
                if members is not None and entry.filename not in members: continue
                if entry.file_size > 16*1024*1024: continue
                with archive.open(entry) as stream: header = stream.read(12)
                if mime(header): pictures.append(archive.read(entry)); identities.append(entry.filename)
            overhead = book.stat().st_size - sum(archive.getinfo(name).compress_size for name in identities)
    if preserve_image is not None and profile == 'ask' and measurement is None:
        raise api.ConversionError('История сжатия изображений требует выбранного режима качества.')
    image_digests = [hashlib.sha256(data).hexdigest() for data in pictures] if image_history_report is not None or preserve_image is not None else []
    preserved = []
    for digest in image_digests:
        if check is not None: check()
        preserved.append(preserve_image is not None and preserve_image(digest))
    def report_history(encoded, processed):
        if image_history_report is None: return
        outputs, retained = set(), set()
        for i, data in enumerate(encoded):
            if not (preserved[i] or i in processed): continue
            digest = hashlib.sha256(data).hexdigest()
            outputs.add(digest)
            if data == pictures[i]: retained.add(digest)
        image_history_report(dict(outputs=sorted(outputs), retained_outputs=sorted(retained),
                                  reused=sum(preserved), processed=len(processed)))
    small = not pictures or (not grayscale and sum(map(len, pictures)) < 128*1024)
    if (small and profile != 'ask') or (pictures and preserved and all(preserved)):
        report_history(pictures, set())
        if measurement is not None and profile == 'ask':
            measurement(dict(format=target_extension[1:].upper(), images=len(pictures),
                sampled=0, preserved=len(pictures), exact=True,
                sizes={p:book.stat().st_size for p in ('original',*PACKING_PROFILES)}))
        return
    if sum(map(len, pictures)) > api.MAX_TOTAL or len(pictures) > 5000:
        raise api.ConversionError('Изображения превышают предел экспорта.')
    runtime_root = Path(tools_root or Path(__file__).resolve().parents[1])
    tool = api.image_processor_path(runtime_root)
    if not small and not tool.is_file():
        raise api.ComponentRequired(api.optional_component_id('ImageProcessing', runtime_root),
                                    'Для сжатия изображений нужен модуль обработки изображений HomeLibre Images.')
    with tempfile.TemporaryDirectory(prefix='homelibre-image-quality-', dir=book.parent) as temporary:
        directory = Path(temporary); samples = None; sample_indices = []
        if profile == 'ask':
            candidate = directory/('text-only'+target_extension)
            try:
                removed = 0 if preserve_format else without_images(api, book, candidate, target_extension,
                    generated_fb2=fb2_binary_ranges is not None)
                text_only_size = candidate.stat().st_size if removed else 0
                if not removed and small: return
            except NoTextContent:
                text_only_size = 0
                if small: return
            if measurement is None and (not options_file or not choice_file):
                raise api.ConversionError('Не указан канал выбора качества.')
            # A compression-history lookup describes images that this operation
            # must preserve. Measure only new images and add the exact cost of
            # retained bytes; a later profile selection supplies its own lookup.
            sample_pool = [i for i in range(len(pictures)) if not (preserved and preserved[i])]
            indices, weights = estimate_image_samples([pictures[i] for i in sample_pool])
            sample_indices = [sample_pool[i] for i in indices]
            retained = [pictures[i] for i,keep in enumerate(preserved) if keep]
            retained_cost = sum(4*((len(data)+2)//3) if target_extension == '.fb2'
                                else len(zlib.compress(data)) for data in retained)
            retained_packed = (sum(deflated_size(base64.b64encode(data)) for data in retained)
                               if target_extension == '.fb2' else 0)
            samples = ({p:[pictures[i] for i in sample_indices] for p in PACKING_PROFILES} if small else
                       run(api, tool, [pictures[i] for i in sample_indices], directory, 'estimate-maximum', progress, storage=storage, check=check, grayscale=grayscale, preserve_format=preserve_format))
            sizes = {'original': book.stat().st_size}
            # Includes a small allowance for UTF-8 member names and ZIP headers.
            # All are estimates, not a promise of byte-identical final lengths.
            zip_sizes = {'original': 512 + deflated_size(book)}
            for p in PACKING_PROFILES:
                costs = [4*((len(data)+2)//3) if target_extension == '.fb2' else len(zlib.compress(data)) for data in samples[p]]
                sizes[p] = book.stat().st_size if small else max(1, overhead + retained_cost + round(sum(a*b for a,b in zip(costs,weights))))
                if p == 'high' and grayscale: sizes['original'] = sizes[p]
                if small:
                    zip_sizes[p] = zip_sizes['original']
                elif target_extension == '.fb2':
                    packed = [deflated_size(base64.b64encode(data)) for data in samples[p]]
                    zip_sizes[p] = max(1,512+zip_overhead+retained_packed+round(sum(a*b for a,b in zip(packed,weights))))
                else:
                    # EPUB already deflates each member. The outer archive
                    # usually has little additional image compression to do.
                    zip_sizes[p] = max(1,512+round(sizes[p]*
                        max(.5,min(1.05,zip_sizes['original']/max(1,sizes['original'])))))
            if grayscale: zip_sizes['original'] = zip_sizes['high']
            sizes['none'] = text_only_size
            zip_sizes['none'] = 512+deflated_size(candidate) if text_only_size else 0
            # Tiny inputs are measured from unchanged bytes; no sample image
            # was sent to the encoder, including when its module is absent.
            measured = {'format': target_extension[1:].upper(), 'images': len(pictures) or removed,
                        'sampled': 0 if small else len(sample_indices), 'sizes': sizes, 'zip_sizes': zip_sizes,
                        'preserved': sum(preserved)}
            if measurement is not None:
                measurement(measured)
                return
            options = Path(options_file); choice = Path(choice_file)
            if options.exists() or choice.exists(): raise api.ConversionError('Канал выбора качества уже занят.')
            payload = json.dumps(measured, ensure_ascii=False)
            pending = options.with_suffix('.new'); pending.write_text(payload, encoding='utf-8'); pending.rename(options)
            started = time.monotonic()
            while not choice.is_file():
                if time.monotonic()-started > 21600: raise api.ConversionError('Выбор качества не завершён. Экспорт отменён.')
                time.sleep(.1)
            if choice.stat().st_size > 32: raise api.ConversionError('Некорректный выбор качества.')
            profile = choice.read_text(encoding='utf-8-sig').strip()
            if profile == 'cancel': raise api.ConversionError('Экспорт отменён.')
            if profile == 'original':
                if not grayscale: return
                profile = 'high'
            if profile == 'none':
                if not text_only_size: raise api.ConversionError('Нельзя удалить изображения: в книге нет отдельного текста.')
                candidate.replace(book)
                if warnings is not None: warnings.add('Книга сохранена без изображений и обложки. Исходная книга сохранена.')
                return
            if profile not in PACKING_PROFILES: raise api.ConversionError('Неизвестное качество изображений.')
        if small: return
        # Reuse already encoded samples; do not decode them a second time.
        encoded = [None]*len(pictures)
        processed = set()
        if profile == 'high' and not grayscale: encoded = list(pictures)
        for index, keep in enumerate(preserved):
            if keep: encoded[index] = pictures[index]
        if samples is not None:
            for index, data in zip(sample_indices, samples[profile]): encoded[index] = data
        remaining = [i for i,data in enumerate(encoded) if data is None]
        # Batches bound additional memory and disk usage even for a long scan.
        for at in range(0,len(remaining),9):
            if check is not None: check()
            indices = remaining[at:at+9]
            result = run(api, tool, [pictures[i] for i in indices], directory, profile,
                         lambda *_: None, storage=storage, check=check, grayscale=grayscale, preserve_format=preserve_format)[profile]
            for index,data in zip(indices,result): encoded[index] = data
            processed.update(indices)
            progress('optimizing-images', min(len(pictures), at+len(indices)+len(sample_indices)), len(pictures))
        if all(original == changed for original,changed in zip(pictures,encoded)):
            report_history(encoded, processed)
            return
        if fb2_binary_ranges is not None:
            rewritten = directory/'book.fb2'
            replace_generated_fb2_images(api, book, rewritten, identities, pictures, encoded, check)
            rewritten.replace(book)
        elif target_extension == '.fb2':
            for node,data in zip(identities,encoded):
                node.text = base64.b64encode(data).decode('ascii'); node.set('content-type', mime(data))
            book.write_bytes(api.ET.tostring(root,encoding=encoding,xml_declaration=True))
        else:
            replacements = dict(zip(identities,encoded)); rewritten = directory/'book.epub'
            with zipfile.ZipFile(book) as source, zipfile.ZipFile(rewritten,'w',compression=zipfile.ZIP_DEFLATED) as output:
                if preserve_format: output.comment = source.comment
                for entry in source.infolist():
                    data = replacements.get(entry.filename)
                    if data is None:
                        data = source.read(entry)
                        if preserve_format and target_extension == '.odt' and entry.filename == 'META-INF/manifest.xml':
                            data = api.packing_container_metadata(data, replacements)
                        if not preserve_format and entry.filename.lower().endswith('.opf'):
                            package = api.xml(data)
                            for item in package.iter():
                                if api.tag(item) != 'item': continue
                                name = source_name(entry.filename,item.get('href',''))
                                if name in replacements: item.set('media-type',mime(replacements[name]))
                            data = api.serialized(package)
                    if preserve_format:
                        written = copy.copy(entry)
                        output.writestr(written, data)
                        # ZipFile fills a zero attribute with Unix permissions.
                        # Office commonly records zero; the central directory
                        # must retain that original value as well.
                        written.external_attr = entry.external_attr
                    else:
                        output.writestr(entry.filename,data,compress_type=zipfile.ZIP_STORED if entry.filename=='mimetype' else zipfile.ZIP_DEFLATED)
            rewritten.replace(book)
        report_history(encoded, processed)
        if warnings is not None: warnings.add('Изображения подготовлены для экспорта: '+{'high':'высокое качество','balanced':'сбалансированный режим','economy':'экономный режим','maximum':'максимальная экономия'}[profile]+'. Исходная книга сохранена.')


def source_name(package, href):
    from urllib.parse import unquote, urlsplit
    return posixpath.normpath(posixpath.join(posixpath.dirname(package), unquote(urlsplit(href).path)))
