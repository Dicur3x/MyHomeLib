"""Render EPUB pages with a private WebView2 Runtime profile."""

from contextlib import contextmanager, closing
import http.server
import io
import json
import re
import mimetypes
import os
from pathlib import Path
import posixpath
import secrets
import shutil
import subprocess
import sys
import tempfile
import threading
import time
from urllib.parse import quote, unquote, urlencode, urlsplit


EPUB_TYPES = {
    '.js': 'text/javascript',
    '.opf': 'application/oebps-package+xml',
    '.xhtml': 'application/xhtml+xml',
    '.ncx': 'application/x-dtbncx+xml',
    '.woff': 'font/woff',
    '.woff2': 'font/woff2',
    '.ttf': 'font/ttf',
    '.otf': 'font/otf',
}

HOST = b"""<!doctype html><meta charset="utf-8">
<style>
html, body, #pages { margin: 0; width: 100%; height: 100%; }
</style>
<div id="pages"></div><script type="module" src="host.js"></script>
"""

HOST_SCRIPT = b"""
window.module = {exports: {}};
await import('./vivliostyle.js');
const {CoreViewer} = window.module.exports;
delete window.module;
const source = new URL(new URLSearchParams(location.hash.slice(1)).get('source'), location.href);
const viewer = new CoreViewer({viewportElement: document.querySelector('#pages')}, {
    autoResize: false, allowScripts: false, renderAllPages: true,
    defaultPaperSize: {width: 794, height: 1123},
});
window.coreViewer = viewer;
viewer.addListener('error', ({content}) => { window.bookLoadFailed = String(content.error ?? content.messages); });
viewer.addListener('done', ({a}) => {
    if (a === 'toc' && window.printOutline === undefined) {
        window.printOutline = viewer.getTOC() ?? [];
        viewer.showTOC(false);
    }
});
viewer.loadPublication(source.href);
"""


@contextmanager
def local_book(archive, viewer, replacements=None, *, formula_page=None):
    prefix = '/' + secrets.token_urlsafe(24) + '/'
    if formula_page is None:
        engine = viewer / 'vivliostyle.js'
        if not engine.is_file():
            raise FileNotFoundError('Отсутствуют файлы модуля вёрстки EPUB.')
        assets = {'index.html': HOST, 'host.js': HOST_SCRIPT, 'vivliostyle.js': engine.read_bytes()}
    else:
        assets = {'math.html': formula_page}
    replacements = replacements or {}

    class Handler(http.server.BaseHTTPRequestHandler):
        def setup(self):
            super().setup()
            self.connection.settimeout(2)

        def log_message(self, *_):
            pass

        def handle(self):
            try:
                super().handle()
            except (ConnectionError, TimeoutError):
                pass

        def do_GET(self):
            if self.headers.get('Host') != authority or not self.path.startswith(prefix):
                self.send_error(404)
                return
            resource = unquote(urlsplit(self.path).path[len(prefix):])
            folder, _, name = resource.partition('/')
            if folder == 'viewer' and name in assets:
                data = assets[name]
                stream, size = io.BytesIO(data), len(data)
            elif folder == 'book' and name in replacements:
                data = replacements[name]
                stream, size = io.BytesIO(data), len(data)
            elif folder == 'book' and archive is not None and name in archive.names and not name.endswith('/'):
                entry = archive.archive.getinfo(name)
                stream, size = archive.archive.open(entry), entry.file_size
            else:
                self.send_error(404)
                return
            with stream:
                extension = Path(name).suffix.lower()
                content_type = EPUB_TYPES.get(extension) or mimetypes.guess_type(name)[0]
                scripts = origin + prefix + 'viewer/' if folder == 'viewer' and formula_page is None else "'none'"
                self.send_response(200)
                self.send_header('Content-Type', content_type or 'application/octet-stream')
                self.send_header('Content-Length', str(size))
                self.send_header('Cache-Control', 'no-store')
                self.send_header('X-Content-Type-Options', 'nosniff')
                self.send_header('Referrer-Policy', 'no-referrer')
                self.send_header('Content-Security-Policy',
                    f"default-src 'none'; script-src {scripts}; style-src 'self' 'unsafe-inline'; "
                    "img-src 'self' data: blob:; font-src 'self' data: blob:; connect-src 'self' data:; "
                    "base-uri 'none'; form-action 'none'; frame-ancestors 'none'")
                self.end_headers()
                shutil.copyfileobj(stream, self.wfile, length=128 * 1024)

    # Stop accepting requests and join active handlers before closing the ZIP.
    server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Handler)
    server.daemon_threads = False
    authority = f'127.0.0.1:{server.server_port}'
    origin = 'http://' + authority
    thread = threading.Thread(target=server.serve_forever, kwargs={'poll_interval': .1}, daemon=True)
    thread.start()
    try:
        yield origin, prefix
    finally:
        server.shutdown()
        server.server_close()
        thread.join()


def remove_profile(profile, work):
    if not profile.exists():
        return
    if profile.resolve().parent != work.resolve():
        raise ValueError('Папка вёрстки PDF находится вне рабочей папки.')
    # Chromium helpers can release their Windows file handles just after
    # the main browser process exits.
    deadline = time.monotonic() + 10
    while True:
        try:
            shutil.rmtree(profile)
            return
        except OSError as error:
            if isinstance(error, FileNotFoundError) and not profile.exists():
                return
            # Chromium may also remove a child between directory enumeration
            # and deletion. Retry the remaining files when that race occurs.
            if (not isinstance(error, (FileNotFoundError, PermissionError))
                    and getattr(error, 'winerror', None) != 145):
                raise
            if time.monotonic() >= deadline:
                raise
            time.sleep(.05)


def render_pdf(api, renderer, work, url, allowed, checkpoint):
    run_renderer(renderer, work, [url, allowed, str(api.MAX_TOTAL)], checkpoint,
                 api.ConversionError, 'Для сохранения EPUB в PDF нужна среда Microsoft WebView2 Runtime.')


def render_math(renderer, work, count, maximum, checkpoint):
    with (work / 'formulas.html').open('rb') as stream:
        page = stream.read(512 * 1024 + 1)
    if len(page) > 512 * 1024:
        raise ValueError('Разметка формул превышает допустимый размер.')
    # The converter's output can already be several directories deep. Start
    # WebView2 in a private directory at the configured temporary root.
    with tempfile.TemporaryDirectory(prefix='hl-math-') as temporary, local_book(None, None, formula_page=page) as (origin, prefix):
        active = Path(temporary)
        url = origin + prefix + 'viewer/math.html'
        run_renderer(renderer, active, [url, origin + prefix, str(maximum), str(count)], checkpoint,
                     ValueError, 'Для отрисовки формул нужна среда Microsoft WebView2 Runtime.')
        for index in range(count):
            image = active / f'formula-{index:04d}.png'
            if image.is_file():
                shutil.move(image, work / image.name)


def run_renderer(renderer, work, arguments, checkpoint, missing_runtime, runtime_message):
    cancel = work / 'cancel-epub-pdf'
    env = {key: value for key, value in os.environ.items() if not key.upper().startswith('WEBVIEW2_')}
    checkpoint()
    # WebView2 creates deeper paths below both directories. Use a short, private
    # location inside the conversion directory so it can also be removed on cancellation.
    profile = Path(tempfile.mkdtemp(prefix='w2-', dir=work.parent))
    try:
        env.update(TEMP=str(profile), TMP=str(profile), WEBVIEW2_USER_DATA_FOLDER=str(profile / 'b'))
        process = subprocess.Popen([str(renderer), *arguments], cwd=work,
                                   stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE,
                                   env=env, creationflags=getattr(subprocess, 'CREATE_NO_WINDOW', 0))
        try:
            while True:
                checkpoint()
                try:
                    _, stderr = process.communicate(timeout=.1)
                    break
                except subprocess.TimeoutExpired:
                    continue
        finally:
            if process.poll() is None:
                cancel.touch()
                try:
                    process.communicate(timeout=5)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.communicate()
    finally:
        remove_profile(profile, work.parent)
    if process.returncode == 3:
        raise missing_runtime(runtime_message)
    if process.returncode:
        detail = stderr.decode('utf-8', errors='replace').strip()[:500]
        raise ValueError(detail or 'Модуль вёрстки EPUB завершился с ошибкой.')


def epub_outline(items, reader, destinations, checkpoint, depth=0):
    """Resolve the viewer's EPUB TOC against Chromium's actual destinations."""
    if depth >= 64 or not isinstance(items, list):
        return []
    result = []
    for item in items:
        checkpoint()
        if not isinstance(item, dict):
            continue
        children = epub_outline(item.get('children'), reader, destinations, checkpoint, depth + 1)
        key, title = item.get('id'), item.get('title')
        destination = destinations.get('/' + key.lstrip('#/')) if isinstance(key, str) else None
        if destination is not None and reader.get_destination_page_number(destination) < 0:
            destination = None
        if isinstance(title, str) and title.strip() and (destination is not None or children):
            result.append((title, destination, children))
        else:
            result.extend(children)
    return result


def add_outline(writer, reader, outline, checkpoint, parent=None):
    from pypdf.generic import Fit
    for title, destination, children in outline:
        checkpoint()
        if destination is None:
            item = writer.add_outline_item(title, None, parent)
        else:
            args = tuple(float(value) if isinstance(value, (int, float)) else None
                         for value in destination.dest_array[2:])
            item = writer.add_outline_item(title, reader.get_destination_page_number(destination),
                                           parent, fit=Fit(destination.typ, args))
        add_outline(writer, reader, children, checkpoint, item)


def legacy_navigation(api, archive, package_path, package):
    # Vivliostyle reads the manifest's EPUB 3 nav document. Present the EPUB 2
    # NCX as an equivalent, non-spine nav document in the private HTTP session.
    manifest, spine = api.first(package, 'manifest'), api.first(package, 'spine')
    if manifest is None or spine is None:
        return {}
    items = {item.get('id'): item for item in api.children(manifest, 'item')}
    if any('nav' in item.get('properties', '').split() for item in items.values()):
        return {}
    ncx = items.get(spine.get('toc'))
    if ncx is None or ncx.get('media-type') != 'application/x-dtbncx+xml':
        return {}
    try:
        path, _ = archive.resolve(package_path, ncx.get('href', ''))
        if path is None:
            return {}
        source = api.first(api.xml(archive.read(path), 4 * 1024 * 1024), 'navMap')
        if source is None:
            return {}
        name = 'homelibre-print-toc-' + secrets.token_hex(12)
        target = posixpath.join(posixpath.dirname(path), name + '.xhtml')
        html = api.ET.Element('html', {'xmlns': 'http://www.w3.org/1999/xhtml', 'xmlns:epub': api.EP})
        api.ET.SubElement(api.ET.SubElement(html, 'head'), 'title').text = 'Оглавление'
        nav = api.ET.SubElement(api.ET.SubElement(html, 'body'), 'nav', {'epub:type': 'toc'})

        def add_list(node, listing, depth):
            if depth >= 64:
                return
            for point in api.children(node, 'navPoint'):
                label, content = api.plain(api.first(point, 'navLabel')), api.first(point, 'content')
                target_path, fragment = archive.resolve(path, content.get('src', '')) if content is not None else (None, '')
                if not label or target_path not in archive.names:
                    add_list(point, listing, depth + 1)
                    continue
                href = quote(posixpath.relpath(target_path, posixpath.dirname(target) or '.'))
                if fragment:
                    href += '#' + quote(fragment, safe='')
                item = api.ET.SubElement(listing, 'li')
                api.ET.SubElement(item, 'a', {'href': href}).text = label
                nested = api.ET.Element('ol')
                add_list(point, nested, depth + 1)
                if len(nested):
                    item.append(nested)

        listing = api.ET.SubElement(nav, 'ol')
        add_list(source, listing, 0)
        if not len(listing):
            return {}
        ns = manifest.tag.rpartition('}')[0] + '}' if '}' in manifest.tag else ''
        api.ET.SubElement(manifest, ns + 'item', {
            'id': name, 'properties': 'nav', 'media-type': 'application/xhtml+xml',
            'href': quote(posixpath.relpath(target, posixpath.dirname(package_path) or '.')),
        })
        return {package_path: api.ET.tostring(package, encoding='utf-8'),
                target: api.ET.tostring(html, encoding='utf-8')}
    except (api.ConversionError, ValueError):
        return {}


def printable_documents(api, archive, package_path, package, check=None):
    replacements = {}
    for item in package.iter():
        if check is not None: check()
        if api.tag(item) != 'item' or item.get('media-type') != 'application/xhtml+xml': continue
        path, _ = archive.resolve(package_path, item.get('href', ''))
        if path not in archive.names: continue
        data = archive.read(path)
        document = api.xhtml(data); body = api.first(document, 'body'); changed = False
        if body is None: continue
        for node in body.iter():
            for name in ('text', 'tail'):
                value = getattr(node, name)
                if value and '\u00ad' in value:
                    setattr(node, name, value.replace('\u00ad', '')); changed = True
        if changed: replacements[path] = api.serialized(document)
    return replacements


def publication_fields(api, package):
    fields = {}
    metadata = api.first(package, 'metadata')
    for node in (() if metadata is None else metadata):
        if node.tag.startswith('{' + api.DC + '}') and (value := api.plain(node)):
            name = api.tag(node)
            if name == 'date' and node.get('{' + api.OP + '}event', node.get('event', '')).casefold() not in {'', 'publication'}:
                continue
            fields.setdefault(name, []).append(value)
    if metadata is not None and hasattr(api, 'read_epub_series'):
        if keywords := api.epub_custom_metadata(metadata, api.EPUB_KEYWORDS).strip():
            fields['keywords'] = [value.strip() for value in re.split(r'[;,]', keywords) if value.strip()]
        if city := api.epub_custom_metadata(metadata, api.EPUB_CITY).strip():
            fields['publication_city'] = [city]
        for field in ('series', 'publisher_series'):
            series = api.read_epub_series(metadata, publisher=field == 'publisher_series')
            if series:
                fields[field] = [' '.join(filter(None, (item['title'], item['number']))) for item in series]
    return fields


def write_pdf_metadata(writer, fields, make_xmp):
    def first(name):
        return next(iter(fields.get(name, ())), '')

    authors = '; '.join(fields.get('creator', ()))
    keywords = '; '.join(dict.fromkeys(fields.get('subject', []) + fields.get('keywords', [])))
    description = '\n\n'.join(fields.get('description', ()))
    info = {'/Title': first('title'), '/Author': authors, '/Subject': description or keywords, '/Keywords': keywords,
            '/PublicationCity': first('publication_city'), '/Series': '; '.join(fields.get('series', ())),
            '/PublisherSeries': '; '.join(fields.get('publisher_series', ()))}
    writer.add_metadata({key: value for key, value in info.items() if value})
    xmp = writer.xmp_metadata or make_xmp()
    for name in ('creator', 'contributor', 'language', 'publisher', 'relation', 'subject', 'type', 'date'):
        if values := fields.get(name):
            setattr(xmp, 'dc_' + name, values)
    for name, value in (('title', first('title')), ('description', description), ('rights', first('rights'))):
        if value:
            setattr(xmp, 'dc_' + name, {'x-default': value})
    if series := fields.get('series', []) + fields.get('publisher_series', []):
        xmp.dc_relation = list(dict.fromkeys(fields.get('relation', []) + series))
    if keywords:
        xmp.pdf_keywords = keywords
    identifiers = fields.get('identifier', ())
    # Use the edition identifier when EPUB also carries an internal package UUID.
    identifier = next((value for value in identifiers if value.casefold().startswith('urn:isbn:')), first('identifier'))
    if identifier:
        xmp.dc_identifier = identifier
    for name in ('coverage', 'source'):
        if value := first(name):
            setattr(xmp, 'dc_' + name, value)
    writer.xmp_metadata = xmp


def convert(api, prepared, output, module_root, check):
    renderer = module_root / 'runtime' / 'HomeLibreEpubPdf.exe'
    if not renderer.is_file():
        renderer = renderer.with_name('HomeLibEpubPdf.exe')
    if not renderer.is_file():
        raise api.ComponentRequired('EpubPdfExport', 'Установите модуль вёрстки EPUB в PDF.')
    # Large real books can finish pagination just before four minutes, then
    # still need to stream the PDF and write its outline. Match the native
    # advanced writer's five-minute budget instead of cancelling that finish.
    deadline = time.monotonic() + 300

    def checkpoint():
        if check is not None:
            check()
        if time.monotonic() >= deadline:
            raise api.ConversionError('Не удалось завершить вёрстку EPUB за пять минут.')

    # Isolate optional dependencies from other book-format components.
    runtime = module_root / 'runtime'
    sys.path.insert(0, str(runtime / 'pypdf.whl'))
    try:
        from pypdf import PdfReader, PdfWriter
        from pypdf.errors import PyPdfError
        from pypdf.xmp import XmpInformation
    except ImportError as error:
        raise api.ComponentRequired('EpubPdfExport', 'Установите модуль вёрстки EPUB в PDF.') from error
    finally:
        del sys.path[0]

    try:
        with closing(api.EpubArchive(prepared)) as archive:
            container = api.xml(archive.read('META-INF/container.xml'))
            rootfile = next((entry.get('full-path') for entry in container.iter()
                             if api.tag(entry) == 'rootfile' and entry.get('full-path')), '')
            package = api.xml(archive.read(rootfile))
            fields = publication_fields(api, package)
            replacements = legacy_navigation(api, archive, rootfile, package)
            # Manual soft-hyphen glyphs become spaces in Chromium's PDF text
            # layer even when no visible line break occurs. Remove only these
            # discretionary hints from the private printed text, preserving
            # actual hyphens, IDs, URLs and all original archive bytes.
            replacements.update(printable_documents(api, archive, rootfile, package, checkpoint))
            with local_book(archive, module_root / 'viewer', replacements) as (origin, prefix):
                url = origin + prefix + 'viewer/index.html#' + urlencode({'source': '../book/' + quote(rootfile)})
                render_pdf(api, renderer, output.parent, url, origin + prefix, checkpoint)
                raw_pdf = output.parent / 'rendered.pdf'

        checkpoint()
        with raw_pdf.open('rb') as rendered:
            reader = PdfReader(rendered)
            if not len(reader.pages):
                raise ValueError('В полученном PDF отсутствуют страницы.')
            toc = output.parent / 'printed-toc.json'
            outline = []
            if toc.is_file():
                items = json.loads(toc.read_text(encoding='utf-8'))
                outline = epub_outline(items, reader, reader.named_destinations, checkpoint)
            if fields or outline:
                writer = PdfWriter(fileobj=reader, incremental=True)
                if fields:
                    write_pdf_metadata(writer, fields, XmpInformation.create)
                if outline:
                    from pypdf.generic import NameObject
                    writer.root_object.pop(NameObject('/Outlines'), None)
                    add_outline(writer, reader, outline, checkpoint)
                with output.open('xb') as stream:
                    writer.write(stream)
        if not output.exists():
            raw_pdf.rename(output)
        checkpoint()
    except (api.ConversionError, InterruptedError):
        raise
    except (OSError, ValueError, StopIteration, PyPdfError) as error:
        raise api.ConversionError('Не удалось сохранить EPUB в PDF. ' + str(error)) from error
