"""Create versioned fallback components from already verified local runtimes.

No download, compilation, installed file changes, or publication is performed.
Native installer validation is required before publishing the generated feed.
"""
import argparse
import hashlib
import importlib.util
import json
import runpy
from pathlib import Path
import subprocess
import zipfile

TAG = 'optional-alreader-2.5.1009.25'
ROOT = Path(__file__).resolve().parents[1]
PREFIX = 'https://github.com/Dicur3x/MyHomeLib/releases/download/' + TAG + '/'
names_api = runpy.run_path(str(Path(__file__).with_name('runtime-package-names.py')))
COMPONENTS = ('SQLite', 'SumatraPDF', 'DjVuLibre', '7-Zip', 'DocSharp', 'JPEG XL')
ORIGINS = {
    'SQLite': 'https://www.sqlite.org/download.html',
    'SumatraPDF': 'https://www.sumatrapdfreader.org/download-free-pdf-viewer',
    'DjVuLibre': 'https://sourceforge.net/projects/djvu/files/DjVuLibre_Windows/',
    '7-Zip': 'https://github.com/ip7z/7zip/releases',
    'DocSharp': 'https://github.com/manfromarce/DocSharp',
    'JPEG XL': 'https://github.com/libjxl/libjxl/releases/tag/v0.12.0',
}


def sha(data):
    return hashlib.sha256(data).hexdigest()


def encoded(value):
    return (json.dumps(value, ensure_ascii=False, indent=2) + '\n').encode('utf8')


def select(runtime, component, version_reader, platform):
    def read_member(name):
        current = runtime / names_api['canonical_runtime_name'](name)
        return (current if current.is_file() else runtime / name).read_bytes()

    def files(prefix, names):
        return {prefix + name: read_member(prefix + name) for name in names}
    if component == 'SQLite':
        return version_reader(runtime / 'sqlite3.dll'), files('', ['sqlite3.dll'])
    if component == 'SumatraPDF':
        prefix = 'Readers/SumatraPDF/'
        return version_reader(runtime / prefix / 'SumatraPDF.exe'), files(prefix, [
            'SumatraPDF.exe', 'AUTHORS.txt', 'COPYING.BSD.txt', 'COPYING.txt'])
    if component == '7-Zip':
        prefix = 'tools/7zip/'
        return version_reader(runtime / prefix / '7z.exe'), files(prefix, ['7z.exe', '7z.dll', 'License.txt'])
    if component == 'DocSharp':
        prefix = 'tools/doc/'
        payload = files(prefix, [
            'DocSharp.Binary.Doc.dll', 'DocSharp.Binary.Common.dll', 'DocSharp.Binary.Ppt.dll',
            'DocSharp.Binary.Xls.dll', 'HomeLibDoc.exe', 'DOC_RUNTIME.json', 'DocSharp-MIT.txt',
            'b2xtranslator-BSD-3-Clause.txt', 'HomeLibDoc-MIT.txt'])
        descriptor = json.loads(payload[prefix + 'DOC_RUNTIME.json'])
        version = descriptor['bundle_version']
        upstream = version.rsplit('.', 1)[0]
        parts = version.split('.')
        if (len(parts) != 4 or not all(part.isascii() and part.isdecimal() for part in parts)
                or not 0 < int(parts[-1]) <= 65535):
            raise ValueError('Invalid HomeLibre DocSharp bundle version')
        for suffix in ('Doc', 'Common', 'Ppt', 'Xls'):
            library = runtime / prefix / f'DocSharp.Binary.{suffix}.dll'
            if version_reader(library) != upstream + '.0':
                raise ValueError('DocSharp library version differs from the bundle: ' + library.name)
        if sha(payload[prefix + 'HomeLibDoc.exe']) != descriptor['helper_sha256']:
            raise ValueError('DocSharp helper differs from the pinned build')
        helper = runtime / prefix / 'HomeLibreDoc.exe'
        if not helper.is_file():
            helper = runtime / prefix / 'HomeLibDoc.exe'
        reported = subprocess.run(
            [str(helper.resolve()), '--version'], cwd=helper.parent,
            capture_output=True, text=True, timeout=15, check=True,
            creationflags=subprocess.CREATE_NO_WINDOW,
        ).stdout.strip()
        expected = (
            f'; DocSharp {upstream}.0; Common {upstream}.0; '
            f'PPT {upstream}.0; XLS {upstream}.0'
        )
        protocol = descriptor.get('reader_protocol')
        if protocol is None and tuple(map(int, parts)) <= (0, 21, 0, 16):
            protocol = 7
        if type(protocol) is not int or protocol != 7:
            raise ValueError('The shared DocSharp channel requires reader_protocol 7 in DOC_RUNTIME.json')
        if reported not in (f'HomeLibDoc {protocol}{expected}', f'HomeLibreDoc {protocol}{expected}'):
            raise ValueError('DocSharp helper did not report the declared protocol and all four pinned assemblies')
        return version, payload
    if component == 'DjVuLibre':
        prefix = 'tools/djvu/'
        runtime_descriptor = json.loads((runtime / prefix / 'RUNTIME.json').read_bytes())
        descriptor = runtime_descriptor['djvu']
        version = descriptor['version']
        payload = files(prefix, [
            'ddjvu.exe', 'djvused.exe', 'libdjvulibre.dll', 'libjpeg.dll', 'libtiff.dll',
            'libz.dll', 'COPYING.txt', 'COPYRIGHT', 'IJG-README.txt', 'LIBTIFF-COPYRIGHT.txt',
            'ZLIB-README.txt', 'RUNTIME.json', 'djvulibre-' + version + '.tar.gz'])
        for name, digest in dict(descriptor['files'], **descriptor['distribution']).items():
            if sha(payload[prefix + name]) != digest:
                raise ValueError('DjVu source/runtime descriptor mismatch: ' + name)
        bridge = runtime_descriptor['viewer_helper']
        payload.update(files(prefix, ['HomeLibDjvu.exe']))
        if bridge['architecture'] != 'Win32' or sha(payload[prefix+'HomeLibDjvu.exe']) != bridge['sha256']:
            raise ValueError('DjVu reader bridge differs from the pinned build')
        # The native reader requires this bridge, and GPL distribution also
        # requires its matching source beside the original DjVuLibre source.
        for name, source in {
                'HomeLibDjvu.dpr':'Utils/HomeLibreDjvu/HomeLibreDjvu.dpr',
                'HomeLibDjvu.dproj':'Utils/HomeLibreDjvu/HomeLibreDjvu.dproj',
                'unit_DjvuProtocol.pas':'Program/Units/unit_DjvuProtocol.pas',
                'unit_DjvuRecovery.pas':'Utils/HomeLibreDjvu/unit_DjvuRecovery.pas',
                'LICENSE':'Utils/HomeLibreDjvu/LICENSE',
                'README.md':'Utils/HomeLibreDjvu/README.md'}.items():
            member = prefix+'HomeLibDjvu-source/'+name
            payload[member] = read_member(member)
            # This pinned bridge predates the product rename. Keep the actual
            # source paired with that binary; only the known branding-only
            # difference is accepted, never a decoder/protocol code change.
            if (names_api['canonical_runtime_content'](names_api['canonical_runtime_name'](member), payload[member])
                    .replace(b'HomeLib Ru', b'HomeLibre') != (ROOT/source).read_bytes().replace(b'HomeLib Ru', b'HomeLibre')):
                raise ValueError('DjVu bridge source copy is stale: '+name)
        return version, payload
    prefix = 'tools/jpeg-xl/'
    decoder = (runtime / prefix / 'djxl.exe').read_bytes()
    expected = {'Win32': 'ce031db2a11536654ae2a7b08920783b9a1a3813f74c45e18df89c39723cc172',
                'Win64': '6970ce73de51e046b39bd5f28fc7bc5da64e9f6505c11194319f43d8849d2bf4'}
    if sha(decoder) != expected[platform]:
        raise ValueError('JPEG XL requires a separately verified new upstream version')
    payload = {prefix + 'djxl.exe': decoder}
    for path in sorted((runtime / prefix / 'licenses').glob('LICENSE.*')):
        payload[prefix + 'licenses/' + path.name] = path.read_bytes()
    payload[prefix + 'RUNTIME.json'] = encoded({'component': 'JPEG XL', 'codec': {
        'version': '0.12.0', 'files': {'djxl.exe': sha(decoder)}}})
    return '0.12.0', payload


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path)
    parser.add_argument('--component', choices=COMPONENTS, action='append',
                        help='Build only selected mirrors, preserving unrelated cached archives')
    args = parser.parse_args()
    repo = Path(__file__).resolve().parents[1]
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    spec = importlib.util.spec_from_file_location('reader_packaging', repo / 'scripts/package-reader-components.py')
    helper = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(helper)
    feed, assets, report = [], [], []
    for platform in ('Win32', 'Win64'):
        runtime = repo / 'Program/Out' / ('Bin' if platform == 'Win32' else 'Bin64')
        for component in args.component or COMPONENTS:
            version, payload = select(runtime, component, helper.file_version, platform)
            normalize = names_api['canonical_runtime_name']
            normalize_data = names_api['canonical_runtime_content']
            canonical_payload = {normalize(key): normalize_data(normalize(key), body) for key, body in payload.items()}
            if len(canonical_payload) != len(payload):
                raise ValueError('Two files map to the same component path')
            payload = canonical_payload
            name = 'HomeLibre-' + component.replace(' ', '') + '-' + version + '-' + platform + '.zip'
            manifest = {'format': 1, 'release': TAG, 'component': component, 'version': version,
                        'platform': platform, 'files': [{'path': path, 'size': len(data), 'sha256': sha(data)}
                                                      for path, data in sorted(payload.items())]}
            payload['HomeLibre.update.json'] = encoded(manifest)
            path = output / name
            with path.open('xb') as stream, zipfile.ZipFile(stream, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
                for member, data in sorted(payload.items()):
                    info = zipfile.ZipInfo(member, (2026, 10, 27, 0, 0, 0))
                    info.compress_type = zipfile.ZIP_DEFLATED
                    info.external_attr = 0o644 << 16
                    archive.writestr(info, data)
            with zipfile.ZipFile(path) as archive:
                if archive.testzip() is not None:
                    raise ValueError('Archive CRC failed: ' + name)
            digest, size = sha(path.read_bytes()), path.stat().st_size
            assets.append({'name': name, 'size': size, 'digest': 'sha256:' + digest,
                           'browser_download_url': PREFIX + name})
            if component == 'DocSharp':
                notes = ('В DOC восстанавливаются подчёркивания заголовков и вертикальные линии у внешнего поля. '
                         'В DOC восстанавливаются разделители в больших промежутках перед абзацами. '
                         'Тонкие прямоугольники и линии с выступом в левое поле сохраняются в DOC с исходными размерами. '
                         'Обработчик HomeLibre сохраняет больше составных схем Word и разделители в начале страниц DOC. '
                         'Восстановлены разделители DOC с выравниванием по абзацу. '
                         'Фигуры, стрелки, картинки и подписи составных схем DOC сохраняются вместе. '
                         'Сноски DOC сохраняются с исходными границами и связями. '
                         'Версия библиотек DocSharp прежняя.')
            else:
                notes = ('Запасная копия проверенного компонента. Источник автора: ' + ORIGINS[component] +
                         '. Лицензии сохранены в архиве; это зеркало, а не новая сборка автора.')
            feed.append({'id': component, 'platform': platform, 'version': version, 'archive': name,
                         'history': [{'version': version, 'notes': notes}]})
            report.append({'component': component, 'version': version, 'platform': platform,
                           'archive': name, 'sha256': digest, 'size': size, 'files': len(manifest['files']),
                           'native_installer_verified': False, 'upstream': ORIGINS[component]})
    feed_bytes = encoded({'format': 1, 'components': feed})
    feed_name = 'HomeLibre.components.json'
    (output / feed_name).write_bytes(feed_bytes)
    assets.append({'name': feed_name, 'size': len(feed_bytes), 'browser_download_url': PREFIX + feed_name})
    (output / 'local-mirror-release.json').write_bytes(encoded({'draft': False, 'tag_name': TAG, 'assets': assets}))
    (output / 'component-mirror-report.json').write_bytes(encoded(report))
    print(json.dumps(report, ensure_ascii=False, indent=2))


if __name__ == '__main__':
    main()
