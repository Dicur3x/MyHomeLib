"""Build independent format dependencies from verified local runtimes, offline.

The legacy BookConverter feed is not overwritten by this script. New clients
request BookProcessing plus only dependencies required by the selected input or
image operation. Every payload retains its own licences.
"""
import argparse
import importlib.util
import io
import json
import os
from pathlib import Path
import runpy
import shutil
import subprocess
import tarfile
import tempfile
import tomllib
import zipfile

REPO = Path(__file__).resolve().parents[1]
canonical_runtime_name = runpy.run_path(str(REPO / 'scripts/runtime-package-names.py'))['canonical_runtime_name']
spec = importlib.util.spec_from_file_location('reader_packages', REPO/'scripts/package-reader-components.py')
helper = importlib.util.module_from_spec(spec)
spec.loader.exec_module(helper)
COMPONENTS = ('BookProcessing', 'ImageProcessing', 'Kindle', 'LegacyBooks', 'LegacyOffice', 'XPS', 'KindleExport')
WRITERS = {
    'KoboExport': {
        'directory': 'kobo-export', 'exe': 'kepubify.exe', 'repo': 'pgaskin/kepubify', 'tag': 'v4.0.4',
        'license': 'c37a2c194f63b0d175965205b756f76153194409408cf2c97174b6d48a0455bd',
        'Win32': ('kepubify-windows-32bit.exe', '5aa6be67f468e50e1b552a2eb1d1ac1afc375d1e7cb359e344f2e71d2dacdefb'),
        'Win64': ('kepubify-windows-64bit.exe', 'f3dee3ece063329661fef474262fe403812335bf1676eab35b672565bf195738'),
    },
}
FB2_BUILD = runpy.run_path(str(REPO / 'scripts/build-fb2-export.py'))
KFX_BUILD = runpy.run_path(str(REPO / 'scripts/build-kfx-export.py'))
ADVANCED_WRITERS = ('FB2Export', *WRITERS, 'EpubPdfExport')
OPDS_TLS_TOOLCHAIN = 'go1.27.3'
PDF_FONT_WHEEL = 'pypdf-7.1.1-py3-none-any.whl'
PDF_FONT_WHEEL_SHA256 = '04c5680d4b4cfa04ab505b09393fc949860c34a4dad6565284d11a2f5c3ce8b1'
PDF_FONT_WHEEL_PATH = 'tools/bookconvert/pdf-runtime/pypdf.whl'
PDF_FONT_REPAIR_VERSION = (3, 0, 0, 17)
DESCRIPTORS = {
    'BookProcessing': 'tools/bookconvert/MODULAR_RUNTIME.json',
    'ImageProcessing': 'tools/images/COMPONENT.json',
    'Kindle': 'tools/kindle/COMPONENT.json',
    'KindleExport': 'tools/kindle-export/COMPONENT.json',
    'LegacyBooks': 'tools/bookconvert/vendor/calibre_legacy/COMPONENT.json',
    'LegacyOffice': 'tools/office/COMPONENT.json',
    'XPS': 'tools/xps/COMPONENT.json',
    'EpubPdfExport': 'tools/epub-pdf/COMPONENT.json',
    'FB2Export': 'tools/fb2-export/COMPONENT.json',
    'KfxExport': 'tools/kfx-export/COMPONENT.json',
    'OPDSTls': 'tools/opds-tls/COMPONENT.json',
    **{component: 'tools/' + writer['directory'] + '/COMPONENT.json' for component, writer in WRITERS.items()},
}
NOTES = {
    'BookProcessing': 'Обработка FB2/EPUB и текстов, упаковка коллекций. Декодеры Kindle, Office, XPS, PDF и DjVu устанавливаются отдельно.',
    'ImageProcessing': 'Сжатие иллюстраций и сканированных страниц. Без чтения документов XPS.',
    'Kindle': 'Чтение MOBI/AZW/KF8 через KindleUnpack. Общая среда обработки устанавливается отдельно при необходимости.',
    'KindleExport': 'Сохранение MOBI для старых Kindle и AZW3 с оформлением KF8 через Kindling. '
                    'Разметка AZW3 разбивается на небольшие фрагменты для совместимости с Kindle 4.',
    'LegacyBooks': 'Дополнительные кодеки старых LIT/LRF и отдельных вариантов Mobipocket.',
    'LegacyOffice': 'Чтение WPS/WPD через libwps/libwpd. Для этих инструментов требуется 64-разрядная Windows.',
    'XPS': 'Чтение документов XPS. Для обычных FB2/EPUB этот компонент не нужен.',
    'FB2Export': 'fb2cng — сохранение FB2 в Markdown.',
    'KoboExport': 'kepubify — прямое сохранение EPUB в KEPUB для Kobo.',
    'EpubPdfExport': 'Vivliostyle — прямая вёрстка EPUB в PDF через Microsoft WebView2 Runtime.',
    'KfxExport': 'Чтение и сохранение KFX/AZW8. При экспорте сохраняются переходы к страницам с одной иллюстрацией.',
    'OPDSTls': 'Каталог OPDS по HTTPS с сертификатом и закрытым ключом пользователя.',
}


def tree(root, destination, exclude=()):
    if not root.is_dir():
        raise ValueError('Missing verified source directory: '+str(root))
    result = {}
    for path in sorted(root.rglob('*')):
        relative = path.relative_to(root)
        if (not path.is_file() or any(part in {'__pycache__', 'tests'} for part in relative.parts)
                or path.suffix.lower() in {'.pyc', '.pyo', '.map', '.rsm'}
                or any(relative.as_posix() == name or relative.as_posix().startswith(name+'/') for name in exclude)):
            continue
        result[destination+'/'+relative.as_posix()] = path.read_bytes()
    return result


def advanced_writer_payload(platform, component, source):
    if source is None:
        raise ValueError('The verified upstream writer files are required for ' + component)
    writer = WRITERS[component]
    asset_name, asset_hash = writer[platform]
    asset = source / asset_name
    license_bytes = (source / (component + '-LICENSE.txt')).read_bytes()
    if helper.digest(asset.read_bytes()) != asset_hash or helper.digest(license_bytes) != writer['license']:
        raise ValueError('Upstream asset or licence differs from the reviewed ' + component + ' release')
    if asset.suffix == '.zip':
        with zipfile.ZipFile(asset) as archive:
            # The upstream archive also contains a separate connector.
            binary = archive.read(writer['exe'])
    else:
        binary = asset.read_bytes()
    helper.binary_platform(binary, platform)
    upstream = 'https://github.com/' + writer['repo']
    prefix = 'tools/' + writer['directory'] + '/'
    payload = {
        prefix + writer['exe']: binary,
        prefix + 'LICENSE.txt': license_bytes,
        prefix + 'SOURCE.txt': (
            'Unmodified executable from ' + upstream + '/releases/tag/' + writer['tag'] + '\n'
            'Source code and build files for this version: ' + upstream + '/tree/' + writer['tag'] + '\n'
            'Source archive: ' + upstream + '/archive/refs/tags/' + writer['tag'] + '.zip\n'
            'Upstream asset: ' + asset_name + '\nSHA-256: ' + asset_hash + '\n').encode('ascii'),
    }
    return payload, list(payload)


def fb2_writer_payload(platform, source):
    if source is None:
        raise ValueError('Verified patched fb2cng runtimes are required for FB2Export')
    prefix = 'tools/fb2-export/'
    directory = source / ('FB2Export-' + platform)
    patch = FB2_BUILD['PATCH']
    payload = {prefix + name: (directory / name).read_bytes() for name in
               ('fbc.exe', 'RUNTIME.json', patch.name, 'LICENSE.txt', 'Noto-OFL.txt',
                'GO-LICENSE.txt', 'GO-PATENTS.txt')}
    bundle = source / FB2_BUILD['SOURCE_ARCHIVE']
    source_sha = FB2_BUILD['sha256'](bundle)
    binary = payload[prefix + 'fbc.exe']
    expected = dict(format=1, platform=platform, commit=FB2_BUILD['COMMIT'], go=FB2_BUILD['GO_VERSION'],
                    sha256=helper.digest(binary), patch_sha256=FB2_BUILD['sha256'](patch),
                    source_sha256=source_sha)
    if (json.loads(payload[prefix + 'RUNTIME.json']) != expected
            or payload[prefix + patch.name] != patch.read_bytes()
            or helper.digest(payload[prefix + 'LICENSE.txt']) !=
            '3972dc9744f6499f0f9b2dbf76696f2ae7ad8af9b23dde66d6af86c9dfb36986'
            or helper.digest(payload[prefix + 'Noto-OFL.txt']) != FB2_BUILD['FONTS']['LICENSE']):
        raise ValueError('Unexpected fb2cng runtime or source')
    helper.binary_platform(binary, platform)
    source_notice = (
        'fb2cng ' + FB2_BUILD['VERSION'] + ' with the HomeLibre KFX navigation patch.\n'
        'Upstream: https://github.com/rupor-github/fb2cng/tree/' + FB2_BUILD['COMMIT'] + '\n'
        'Corresponding source: https://github.com/Dicur3x/MyHomeLib/releases/download/'
        + helper.COMPONENT_RELEASE_TAG + '/' + bundle.name + '\n'
        'SHA-256: ' + source_sha + '\n').encode('ascii')
    for name in ('Noto-OFL.txt', 'GO-LICENSE.txt', 'GO-PATENTS.txt'):
        source_notice += b'\n' + name.encode('ascii') + b'\n\n' + payload[prefix + name]
    # The updater allowlist for FB2Export names these exact three files.
    # Keep build metadata in the staging directory and source in its own ZIP.
    installed = {prefix + 'fbc.exe': binary, prefix + 'LICENSE.txt': payload[prefix + 'LICENSE.txt'],
                 prefix + 'SOURCE.txt': source_notice}
    return installed, list(installed)


def kfx_writer_payload(platform, source):
    if source is None:
        raise ValueError('Verified Boko and resvg runtimes are required for KfxExport')
    prefix = 'tools/kfx-export/'
    payload = tree(source / ('KfxExport-' + platform), prefix.rstrip('/'))
    metadata = json.loads(payload[prefix + 'RUNTIME.json'])
    commit = '9ac23f67a51e6911125a78fc0f876c8367388f3d'
    if (metadata['format'] != 1 or metadata['platform'] != platform or metadata['boko_commit'] != commit
            or metadata['target'] != {'Win32': 'i686-pc-windows-gnu', 'Win64': 'x86_64-pc-windows-gnu'}[platform]):
        raise ValueError('Unexpected KfxExport runtime identity')
    tools = {record['name']: record for record in metadata['tools']}
    if len(metadata['tools']) != 2 or set(tools) != {'boko', 'resvg'}:
        raise ValueError('Unexpected KfxExport runtime inventory')
    for name, version in (('boko', '0.6.0'), ('resvg', '0.49.0')):
        binary = payload[prefix + name + '.exe']
        record = tools[name]
        if (record['version'] != version or record['bytes'] != len(binary)
                or record['sha256'] != helper.digest(binary)):
            raise ValueError('Unexpected KfxExport binary: ' + name)
        helper.binary_platform(binary, platform)
    patch = 'boko-epub-navigation.patch'
    if payload[prefix + patch] != (REPO / 'scripts' / patch).read_bytes():
        raise ValueError('The verified Boko patch differs from the repository')
    payload[prefix + 'build-kfx-export.py'] = (REPO / 'scripts/build-kfx-export.py').read_bytes()
    payload[prefix + 'SOURCE.txt'] = (
        'Boko 0.6.0, GPL-3.0-or-later, with the accompanying navigation, linked-image and co-author fixes.\n'
        'Navigation preserves destinations in image-only chapters and at the beginning of EPUB chapters.\n'
        'HomeLibre modification date: 2026-11-27.\n'
        'https://github.com/zacharydenton/boko/tree/' + commit + '\n'
        'resvg 0.49.0, MIT or Apache-2.0.\n'
        'Corresponding source, dependencies and offline build instructions:\n'
        'https://github.com/Dicur3x/MyHomeLib/releases/download/' + helper.COMPONENT_RELEASE_TAG +
        '/' + KFX_BUILD['SOURCE_ARCHIVE'] + '\n'
        'See RUNTIME.json for platform, target and binary identities.\n').encode('ascii')
    required = [prefix + name for name in ('boko.exe', 'resvg.exe', 'RUNTIME.json', 'SOURCE.txt', patch,
                                            'boko-LICENSE', 'resvg-LICENSE-APACHE', 'resvg-LICENSE-MIT',
                                            'build-kfx-export.py')]
    if any(name not in required and not name.startswith(prefix + 'ThirdPartyLicenses/') for name in payload):
        raise ValueError('Unexpected file in KfxExport runtime')
    return payload, required


def webview_renderer(platform, sdk):
    arch = 'x86' if platform == 'Win32' else 'x64'
    core = 'Microsoft.Web.WebView2.Core.dll'
    loader = 'WebView2Loader.dll'
    with zipfile.ZipFile(io.BytesIO(sdk)) as package:
        files = {
            core: package.read('lib/net462/' + core),
            loader: package.read(f'runtimes/win-{arch}/native/' + loader),
            'WebView2-LICENSE.txt': package.read('LICENSE.txt'),
            'WebView2-NOTICE.txt': package.read('NOTICE.txt'),
        }
    helper.binary_platform(files[loader], platform)
    compiler = Path(os.environ['SystemRoot']) / 'Microsoft.NET/Framework/v4.0.30319/csc.exe'
    source = REPO / 'Utils/HomeLibreEpubPdf/HomeLibreEpubPdf.cs'
    with tempfile.TemporaryDirectory(prefix='homelibre-webview2-build-') as folder:
        build = Path(folder)
        (build / core).write_bytes(files[core])
        target = build / 'HomeLibreEpubPdf.exe'
        subprocess.run([str(compiler), '/nologo', '/codepage:65001', '/optimize+', '/target:exe',
                        '/platform:' + arch, '/out:' + str(target), '/r:' + str(build / core),
                        '/r:System.Windows.Forms.dll', '/r:System.Drawing.dll', '/r:System.Web.Extensions.dll',
                        str(source)], check=True)
        files[target.name] = target.read_bytes()
        helper.binary_platform(files[target.name], platform)
    return {'runtime/' + name: data for name, data in files.items()}


def epub_pdf_payload(platform, source):
    if source is None:
        raise ValueError('The verified upstream EPUB PDF files are required for EpubPdfExport')

    def verified(name, sha256):
        data = (source / name).read_bytes()
        if helper.digest(data) != sha256:
            raise ValueError('Upstream EPUB PDF file differs from reviewed source: ' + name)
        return data

    core = verified('core-2.45.2.tgz', '114d4fb8deb5bdafc2aeb2baa983e38c869ff7103ae4f4c4e1550726dd99df58')
    diff = verified('fast-diff-1.3.0.tgz', '77f602d83366f68f4dfb5dd9ba636933dc0047502da4d48d914d1d361c517d4a')
    with tarfile.open(fileobj=io.BytesIO(core), mode='r:gz') as archive:
        script = archive.extractfile('package/lib/vivliostyle.js').read()
    with tarfile.open(fileobj=io.BytesIO(diff), mode='r:gz') as archive:
        diff_license = archive.extractfile('package/LICENSE').read()
    files = {
        'epub_pdf_output.py': (REPO/'tools/bookconvert/epub_pdf_output.py').read_bytes(),
        'viewer/vivliostyle.js': script,
        'LICENSE.txt': verified('Vivliostyle-LICENSE.txt', '57c8ff33c9c0cfc3ef00e650a1cc910d7ee479a8bc509f6c9209a7c2a11399d6'),
        'fast-diff-LICENSE.txt': diff_license,
        'runtime/pypdf.whl': verified('pypdf-6.21.4-py3-none-any.whl',
            '33e4fb41ca352810eb4e9838aa0d82d6888a5f8bf682f43e99cce5faa666255c'),
        'SOURCE.txt': (
            'Vivliostyle Core 2.45.2 (AGPL-3.0). Unmodified JavaScript from:\n'
            'https://registry.npmjs.org/@vivliostyle/core/-/core-2.45.2.tgz\n'
            'Corresponding source and build files for this version:\n'
            'https://github.com/vivliostyle/vivliostyle.js/archive/refs/tags/v2.45.2.zip\n'
            'Bundled fast-diff source (Apache-2.0): https://registry.npmjs.org/fast-diff/-/fast-diff-1.3.0.tgz\n'
            'The unmodified Python wheel contains its licence. Upstream source distribution:\n'
            'https://pypi.org/project/pypdf/6.21.4/#files\n'
            'WebView2 SDK 1.0.3967.48: https://www.nuget.org/packages/Microsoft.Web.WebView2/1.0.3967.48\n'
            'The required Microsoft WebView2 Runtime is distributed separately by Microsoft.\n'
            'The print host and worker source are in epub_pdf_output.py and Utils/HomeLibreEpubPdf/HomeLibreEpubPdf.cs.\n'
            'Source repository: https://github.com/Dicur3x/MyHomeLib\n').encode('ascii'),
    }
    files.update(webview_renderer(platform, verified('microsoft.web.webview2.1.0.3967.48.nupkg',
        'c66357ac7f324ec9bcafe5241706a023b4122d8c22300c31de4b0eb220db689e')))
    payload = {'tools/epub-pdf/' + name: data for name, data in files.items()}
    return payload, list(payload)


def opds_tls_payload(platform, go):
    if go is None:
        raise ValueError('Pass the verified Go toolchain using --opds-tls-go')
    env = dict(os.environ, GOTOOLCHAIN='local', GOTELEMETRY='off', GOENV='off', GOFLAGS='',
               GOOS='windows', GOARCH={'Win32':'386', 'Win64':'amd64'}[platform],
               CGO_ENABLED='0', GOPROXY='off')
    version = subprocess.check_output([str(go), 'env', 'GOVERSION'], env=env, text=True).strip()
    if version != OPDS_TLS_TOOLCHAIN:
        raise ValueError('OPDS HTTPS requires ' + OPDS_TLS_TOOLCHAIN)
    goroot = Path(subprocess.check_output([str(go), 'env', 'GOROOT'], env=env, text=True).strip())
    with tempfile.TemporaryDirectory(prefix='homelibre-opds-package-') as temporary:
        root = Path(temporary)
        binary = root/'HomeLibreOPDSTls.exe'
        env['GOCACHE'] = str(root/'cache')
        subprocess.run([str(go), 'build', '-trimpath', '-buildvcs=false', '-ldflags=-s -w',
                        '-o', str(binary), str(REPO/'tools/opds-tls/main.go')], env=env, check=True)
        data = binary.read_bytes()
        helper.binary_platform(data, platform)
    payload = {'tools/opds-tls/HomeLibreOPDSTls.exe': data,
               'tools/opds-tls/GO-LICENSE.txt': (goroot/'LICENSE').read_bytes(),
               'tools/opds-tls/GO-PATENTS.txt': (goroot/'PATENTS').read_bytes()}
    return payload, list(payload)


def book_processing_sources():
    files = tree(REPO/'tools/bookconvert', 'tools/bookconvert',
                 ('vendor/calibre_legacy', 'kindle_input.py', 'kindle_output.py', 'legacy_helper.py',
                  'epub_pdf_output.py', 'COMPONENT.json', 'MODULAR_RUNTIME.json'))
    # These workers use bookconvert paths so older updaters can install them.
    workers = {}
    for name in ('pack_collection.py', 'archive_replacement.py', 'prepare_book_compression.py',
                 'compression_image_history.py', 'compression_preview.py', 'estimate_book_compression.py',
                 'external_image_preparation.py', 'restored_book_validation.py', 'nested_epub_compression.py'):
        workers['tools/bookconvert/' + name] = REPO/'tools/collectionpack'/name
    for name in ('build_index.py', 'mysql_dump.py'):
        workers['tools/bookconvert/catalogdump/' + name] = REPO/'tools/catalogdump'/name
    files.update({name: path.read_bytes() for name, path in workers.items()})
    files['tools/bookconvert/MODULAR_API.txt'] = b'1\n'
    required = ['tools/python/python.exe', 'tools/bookconvert/convert_book.py', 'tools/bookconvert/runtime_names.py',
                'tools/bookconvert/MODULAR_API.txt', 'tools/bookconvert/IMAGE_CONTAINER_API.txt', 'tools/python/python313.dll',
                'tools/bookconvert/SAVE_OPTIONS_API.txt', 'tools/bookconvert/pdf_legacy_encoding.py',
                'tools/bookconvert/pdf_truetype_mapping.py',
                'tools/bookconvert/epub_recovery.py',
                'tools/bookconvert/pdf_container_recovery.py', 'tools/python/python313.zip', 'tools/python/python313._pth',
                'tools/bookconvert/ADVANCED_EXPORT_API.txt', 'tools/bookconvert/advanced_output.py',
                'tools/bookconvert/markdown_output.py', 'tools/bookconvert/epub2_output.py', 'tools/bookconvert/epub3_output.py',
                'tools/bookconvert/epub_kfx_output.py', 'tools/bookconvert/kfx_image_input.py', 'tools/bookconvert/gif_static.py',
                'tools/bookconvert/image_quality.py', 'tools/bookconvert/container_image_quality.py', *workers]
    return files, required


def legacy_doc_rich_payload(platform):
    project = REPO / 'Utils/HomeLibreLegacyDocRich'
    target = KFX_BUILD['TARGETS'][platform][0]
    source_paths = [project / 'Cargo.toml', project / 'Cargo.lock', project / 'docboss-drawings.patch',
                    REPO / 'scripts/build-legacy-doc-rich.py', *(project / 'src').rglob('*.rs')]
    lock = tomllib.loads((project / 'Cargo.lock').read_text(encoding='utf-8'))
    executable = project / 'target' / target / 'release/HomeLibLegacyDocRich.exe'
    if not executable.is_file() or any(executable.stat().st_mtime_ns < path.stat().st_mtime_ns
                                       for path in source_paths):
        raise ValueError('Run scripts/build-legacy-doc-rich.py --target ' + target)
    binary = executable.read_bytes()
    helper.binary_platform(binary, platform)
    cargo_cache = Path(os.environ.get('CARGO_HOME', Path.home() / '.cargo'))
    docboss = next(package for package in lock['package'] if package['name'] == 'docboss-doc')
    docboss_source = docboss['source'].split('#')[1]
    checkout = next(iter(sorted((cargo_cache / 'git/checkouts').glob('docboss-*/' + docboss_source[:7]))), None)
    if checkout is None:
        raise ValueError('Pinned Docboss source is missing from the Cargo cache')
    notices = [f"Docboss {docboss['version']}\nhttps://github.com/4thel00z/docboss/tree/{docboss_source}\n"
               "HomeLibre applies Utils/HomeLibreLegacyDocRich/docboss-drawings.patch to preserve legacy Word drawings."
               .encode()]
    notices.extend((checkout / filename).read_bytes() for filename in ('LICENSE-MIT', 'LICENSE-APACHE'))
    for package in lock['package']:
        if not package.get('source', '').startswith('registry+') or package['name'] == 'libc':
            continue  # libc is used only on non-Windows targets in this lockfile.
        name = package['name'] + '-' + package['version']
        source = next(iter(sorted((cargo_cache / 'registry/src').glob('*/' + name))), None)
        if source is None:
            raise ValueError('Missing Cargo dependency source: ' + name)
        licenses = sorted(path for path in source.iterdir() if path.is_file() and
                          path.name.upper().startswith(('LICENSE', 'LICENCE', 'COPYING', 'NOTICE', 'PATENTS')))
        if not licenses:
            raise ValueError('Missing licence notices: ' + name)
        notices.extend(name.encode() + b' / ' + path.name.encode() + b'\n' + path.read_bytes() for path in licenses)
    prefix = 'tools/bookconvert/legacy-doc/'
    return {prefix + executable.name: binary, prefix + 'DOCBOSS-NOTICE.txt': b'\n\n'.join(notices)}


def legacy_doc_payload(version, platform):
    if tuple(map(int, version.split('.'))) < (3, 0, 0, 16):
        return {}
    project = REPO / 'Utils/HomeLibreLegacyDoc'
    build = project / 'bin/Release/net462'
    executable = 'HomeLibreLegacyDoc.exe'
    if not (build / executable).is_file():
        executable = 'HomeLibLegacyDoc.exe'
    if not (build / executable).is_file():
        raise ValueError('Build Utils/HomeLibreLegacyDoc in Release with its locked NuGet packages first')
    if any((build / executable).stat().st_mtime_ns < (project / name).stat().st_mtime_ns
           for name in ('HomeLibreLegacyDoc.csproj', 'Program.cs', 'packages.lock.json')):
        raise ValueError('Rebuild HomeLibLegacyDoc from the current source')
    dependencies = next(iter(json.loads((project / 'packages.lock.json').read_bytes())['dependencies'].values()))
    cache = Path(os.environ.get('NUGET_PACKAGES', Path.home() / '.nuget/packages'))
    notices = [b'GHSoftware.WordDocTextExtractor 1.0.4. Copyright (c) 2026 Gustavo Hennig.\n'
               b'Source: https://github.com/GustavoHennig/b2xtranslator\n',
               (REPO / 'Installer/DocReaderLicenses/b2xtranslator-BSD-3-Clause.txt').read_bytes()]
    for name, dependency in dependencies.items():
        if not name.startswith(('Microsoft.', 'System.')) or name.startswith('Microsoft.NETFramework.'):
            continue
        package = cache / name.lower() / dependency['resolved']
        for filename in ('LICENSE.TXT', 'THIRD-PARTY-NOTICES.TXT'):
            notice = (package / filename).read_bytes()
            if notice not in notices:
                notices.append(notice)
    files = [build / executable, build / (executable + '.config'), *sorted(build.glob('*.dll'))]
    payload = {'tools/bookconvert/legacy-doc/' + file.name: file.read_bytes() for file in files}
    payload['tools/bookconvert/legacy-doc/NOTICE.txt'] = b'\n\n'.join(notices)
    payload.update(legacy_doc_rich_payload(platform))
    return payload


def matches_checkout_source(name, data, digest):
    if helper.digest(data) == digest:
        return True
    # Git may check out a text file with LF or CRLF. The installed file must
    # still match its own ZIP manifest and runtime descriptor byte for byte.
    if (Path(name).suffix not in ('.py', '.js', '.json', '.md', '.txt', '.typed') or
            name == 'tools/bookconvert/MODULAR_API.txt' or b'\0' in data):
        return False
    lf = data.replace(b'\r\n', b'\n')
    return digest in (helper.digest(lf), helper.digest(lf.replace(b'\n', b'\r\n')))


def verify_book_processing_sources(manifest, descriptor):
    """Compare a verified component manifest with the files used by the package writer."""
    current, required = book_processing_sources()
    legacy_doc = legacy_doc_payload(manifest['version'], manifest['platform'])
    current.update(legacy_doc)
    required.extend(legacy_doc)
    recorded = {entry['path']: entry['sha256'] for entry in manifest['files']}
    def recorded_name(name):
        canonical = canonical_runtime_name(name)
        return canonical if canonical in recorded else name
    if tuple(map(int, manifest['version'].split('.'))) >= PDF_FONT_REPAIR_VERSION:
        if recorded.get(PDF_FONT_WHEEL_PATH) != PDF_FONT_WHEEL_SHA256:
            raise ValueError('BookProcessing PDF font runtime differs from the pinned wheel')
        required.extend(('tools/bookconvert/pdf_font_encoding.py', PDF_FONT_WHEEL_PATH))
    mismatches = [name for name, data in current.items()
                  if not matches_checkout_source(name, data, recorded.get(recorded_name(name)))]
    if mismatches:
        raise ValueError('BookProcessing differs from release source: ' + ', '.join(sorted(mismatches)))
    for name in required:
        name = recorded_name(name)
        if name not in recorded or descriptor['identities'].get(name) != recorded[name]:
            raise ValueError('BookProcessing runtime checksum differs from the release manifest: ' + name)


def verify_epub_pdf_source(manifest):
    path = 'tools/epub-pdf/epub_pdf_output.py'
    source = (REPO / 'tools/bookconvert/epub_pdf_output.py').read_bytes()
    checksum = next((item['sha256'] for item in manifest['files'] if item['path'] == path), None)
    if not matches_checkout_source(path, source, checksum):
        raise ValueError('EpubPdfExport differs from release source: ' + path)


def payload_for(platform, component, kindle_export_root=None, advanced_export_root=None, opds_tls_go=None,
                kfx_export_root=None, image_processing_root=None):
    def aliased_required(payload, name):
        current = canonical_runtime_name(name)
        return current if current in payload else name

    if component == 'OPDSTls':
        return opds_tls_payload(platform, opds_tls_go)
    if component == 'EpubPdfExport':
        return epub_pdf_payload(platform, advanced_export_root)
    if component == 'KfxExport':
        return kfx_writer_payload(platform, kfx_export_root)
    if component == 'FB2Export':
        return fb2_writer_payload(platform, advanced_export_root)
    if component in WRITERS:
        return advanced_writer_payload(platform, component, advanced_export_root)
    runtime = REPO/'Program/Out'/('Bin' if platform == 'Win32' else 'Bin64')/'tools'
    if component == 'BookProcessing':
        payload = tree(runtime/'kindle/python', 'tools/python')
        sources, required = book_processing_sources()
        payload.update(sources)
        helper.binary_platform(payload['tools/python/python.exe'], platform)
    elif component == 'ImageProcessing':
        source = Path(image_processing_root)/platform if image_processing_root else runtime/'images'
        payload = tree(source, 'tools/images', ('COMPONENT.json',))
        required = [aliased_required(payload, name) for name in (
            'tools/images/HomeLibImages.exe', 'tools/images/RUNTIME.json', 'tools/images/HomeLibImages-MIT.txt')]
        helper.binary_platform(payload[required[0]], platform)
        descriptor = json.loads(payload[required[1]].decode('utf-8-sig'))
        if descriptor['processor'] != 'Images only; no XPS document reader' or helper.digest(payload[required[0]]) != descriptor['sha256']:
            raise ValueError('Image processor must be built in images-only mode')
        if descriptor['source_sha256'] != helper.digest((REPO/'Utils/HomeLibreXps/HomeLibreXps.cs').read_bytes()):
            raise ValueError('Image processor is stale; rebuild it from current source')
    elif component == 'Kindle':
        payload = tree(runtime/'kindle', 'tools/kindle', ('python', 'COMPONENT.json'))
        payload['tools/kindle/convert_kf8.py'] = (REPO/'tools/kindle/convert_kf8.py').read_bytes()
        payload['tools/bookconvert/kindle_input.py'] = (REPO/'tools/bookconvert/kindle_input.py').read_bytes()
        required = ['tools/kindle/convert_kf8.py', 'tools/kindle/lib/kindleunpack.py', 'tools/kindle/COPYING.txt',
                    'tools/bookconvert/kindle_input.py']
    elif component == 'KindleExport':
        source = (Path(kindle_export_root)/('KindleExport-'+platform) if kindle_export_root
                  else runtime/'kindle-export')
        payload = tree(source, 'tools/kindle-export', ('COMPONENT.json',))
        payload['tools/bookconvert/kindle_output.py'] = (REPO/'tools/bookconvert/kindle_output.py').read_bytes()
        required = ['tools/kindle-export/kindling-cli.exe', 'tools/kindle-export/RUNTIME.json',
                    'tools/kindle-export/Kindling-LICENSE.txt', 'tools/bookconvert/kindle_output.py']
        helper.binary_platform(payload[required[0]], platform)
        descriptor = json.loads(payload[required[1]].decode('utf-8-sig'))
        if (descriptor['platform'] != platform or descriptor['commit'] != '3b91b1ea21f892779be09149f21fe4053b1b3569'
                or descriptor['sha256'] != helper.digest(payload[required[0]])
                or '+crt-static' not in descriptor['rustflags']):
            raise ValueError('Kindle writer must be built from the verified pinned source for this architecture')
        patches = ('kindling-windows-epub-paths.patch', 'kindling-svg-compat.patch',
                   'kindling-mobi7-navigation.patch', 'kindling-kf8-fragments.patch')
        if set(descriptor.get('source_patches', {})) != set(patches):
            raise ValueError('Kindle writer is missing the verified source compatibility fixes')
        for name in patches:
            compiled = payload.get('tools/kindle-export/' + name, b'')
            expected = (REPO / 'scripts' / name).read_bytes()
            if (descriptor['source_patches'][name] != helper.digest(compiled)
                    or compiled.replace(b'\r\n', b'\n') != expected.replace(b'\r\n', b'\n')):
                raise ValueError('Kindle writer compatibility fix differs from the reviewed source: ' + name)
    elif component == 'LegacyBooks':
        payload = tree(runtime/'bookconvert/vendor/calibre_legacy', 'tools/bookconvert/vendor/calibre_legacy', ('COMPONENT.json',))
        payload['tools/bookconvert/legacy_helper.py'] = (REPO/'tools/bookconvert/legacy_helper.py').read_bytes()
        required = [aliased_required(payload, 'tools/bookconvert/vendor/calibre_legacy/native/HomeLibLegacy.dll'),
                    'tools/bookconvert/legacy_helper.py']
        helper.binary_platform(payload[required[0]], platform)
    elif component == 'LegacyOffice':
        payload = tree(runtime/'office', 'tools/office', ('COMPONENT.json',))
        required = ['tools/office/wps2html.exe', 'tools/office/wpd2html.exe', 'tools/office/RUNTIME.json', 'tools/office/NOTICE.txt']
        # The verified author tools are x64, also when called by an x86 app on
        # x64 Windows. The reader already rejects them on 32-bit Windows.
        for name in ('tools/office/wps2html.exe', 'tools/office/wpd2html.exe'):
            helper.binary_platform(payload[name], 'Win64')
    else:
        payload = tree(runtime/'xps', 'tools/xps', ('COMPONENT.json',))
        required = [aliased_required(payload, name) for name in (
            'tools/xps/HomeLibXps.exe', 'tools/xps/RUNTIME.json', 'tools/xps/HomeLibXps-MIT.txt')]
        helper.binary_platform(payload[required[0]], platform)
    for name in required:
        if name not in payload or not payload[name]:
            raise ValueError('Missing required component payload: '+name)
    if component in ('ImageProcessing', 'XPS'):
        prefix = 'tools/images/' if component == 'ImageProcessing' else 'tools/xps/'
        runtime_info = json.loads(payload[prefix + 'RUNTIME.json'])
        if (runtime_info.get('platform') != platform or runtime_info.get('gif_static_api') != 1 or
                runtime_info.get('gif_stream_api') != 1 or
                runtime_info.get('source_sha256') != helper.digest((REPO / 'Utils/HomeLibreXps/HomeLibreXps.cs').read_bytes()) or
                runtime_info.get('sha256') != helper.digest(payload[required[0]])):
            raise ValueError('Rebuild the image/XPS helper from the current source before packaging it')
    # Components must be independently installable; no two new archives own
    # the same file, including generated runtime descriptors.
    return payload, required


def package(output, platform, component, version, kindle_export_root=None, advanced_export_root=None, opds_tls_go=None,
            kfx_export_root=None, image_processing_root=None, pdf_font_wheel=None):
    payload, required = payload_for(platform, component, kindle_export_root, advanced_export_root, opds_tls_go,
                                    kfx_export_root, image_processing_root)
    if component == 'BookProcessing':
        legacy_doc = legacy_doc_payload(version, platform)
        payload.update(legacy_doc)
        required.extend(legacy_doc)
        if tuple(map(int, version.split('.'))) >= PDF_FONT_REPAIR_VERSION:
            if pdf_font_wheel is None:
                raise ValueError('Pass the pinned ' + PDF_FONT_WHEEL + ' with --pdf-font-wheel')
            data = pdf_font_wheel.read_bytes()
            if helper.digest(data) != PDF_FONT_WHEEL_SHA256:
                raise ValueError('The PDF font runtime differs from the pinned ' + PDF_FONT_WHEEL)
            payload[PDF_FONT_WHEEL_PATH] = data
            required.extend(('tools/bookconvert/pdf_font_encoding.py', PDF_FONT_WHEEL_PATH))
    canonical_payload = {canonical_runtime_name(name): data for name, data in payload.items()}
    if len(canonical_payload) != len(payload):
        raise ValueError('Two component files map to the same installed name')
    payload = canonical_payload
    required = [canonical_runtime_name(name) for name in required]
    descriptor = dict(format=1, component=component, platform=platform, version=version,
                      required=required, identities={name:helper.digest(payload[name]) for name in required})
    payload[DESCRIPTORS[component]] = helper.json_bytes(descriptor)
    manifest = dict(format=1, release=helper.publication_tag(helper.COMPONENT_RELEASE_TAG),
                    platform=platform, component=component, version=version,
                    files=[dict(path=name, size=len(data), sha256=helper.digest(data)) for name,data in sorted(payload.items())])
    payload['HomeLibre.update.json'] = helper.json_bytes(manifest)
    output.mkdir(parents=True, exist_ok=True)
    target = output/f'HomeLibre-{component}-{version}-{platform}.zip'
    with target.open('xb') as stream, zipfile.ZipFile(stream, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for name, data in sorted(payload.items()):
            info=zipfile.ZipInfo(name,(2026,10,28,0,0,0)); info.compress_type=zipfile.ZIP_DEFLATED
            info.external_attr=0o644<<16; archive.writestr(info,data)
    with zipfile.ZipFile(target) as archive:
        assert archive.testzip() is None
        for item in manifest['files']:
            data=archive.read(item['path'])
            assert len(data)==item['size'] and helper.digest(data)==item['sha256']
    return dict(id=component, platform=platform, version=version, archive=target.name,
                history=[dict(version=version, notes=NOTES[component])]), dict(name=target.name,
                    size=target.stat().st_size, digest='sha256:'+helper.digest(target.read_bytes()),
                    browser_download_url='https://github.com/Dicur3x/MyHomeLib/releases/download/'+helper.COMPONENT_RELEASE_TAG+'/'+target.name)


if __name__ == '__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path)
    parser.add_argument('--version', required=True)
    parser.add_argument('--platform', choices=('Win32','Win64'), action='append')
    parser.add_argument('--component', choices=COMPONENTS + ADVANCED_WRITERS + ('OPDSTls', 'KfxExport'), action='append')
    parser.add_argument('--kindle-export-root', type=Path, help='Verified CI artifacts containing KindleExport-Win32/Win64')
    parser.add_argument('--advanced-export-root', type=Path, help='Verified optional writer files, including the patched FB2Export build')
    parser.add_argument('--opds-tls-go', type=Path, help='Verified Go executable for the optional OPDS HTTPS transport')
    parser.add_argument('--kfx-export-root', type=Path, help='Verified Boko and resvg runtime artifacts')
    parser.add_argument('--image-processing-root', type=Path, help='Verified Win32/Win64 image helpers from the current source')
    parser.add_argument('--pdf-font-wheel', type=Path, help='Pinned ' + PDF_FONT_WHEEL + ' for BookProcessing 3.0.0.17 and later')
    options=parser.parse_args()
    import re
    if not re.fullmatch(r'\d+\.\d+(?:\.\d+){0,2}', options.version): parser.error('Invalid component version')
    entries=[]; assets=[]
    components = options.component or COMPONENTS + (ADVANCED_WRITERS if options.advanced_export_root else ()) + (
        ('OPDSTls',) if options.opds_tls_go else ()) + (('KfxExport',) if options.kfx_export_root else ())
    for platform in options.platform or ('Win32','Win64'):
        for component in components:
            entry, asset=package(options.output.resolve(), platform, component, options.version,
                                 options.kindle_export_root, options.advanced_export_root, options.opds_tls_go,
                                 options.kfx_export_root, options.image_processing_root, options.pdf_font_wheel)
            entries.append(entry); assets.append(asset)
    if 'FB2Export' in components:
        source = options.advanced_export_root / FB2_BUILD['SOURCE_ARCHIVE']
        with source.open('rb') as original, (options.output / source.name).open('xb') as copied:
            shutil.copyfileobj(original, copied)
    with (options.output/'format-components.json').open('xb') as stream:
        stream.write(helper.json_bytes(dict(format=1, components=entries)))
    feed=helper.json_bytes(dict(format=1, components=entries))
    with (options.output/'HomeLibre.components.json').open('xb') as stream:
        stream.write(feed)
    metadata=dict(draft=False,prerelease=False,tag_name=helper.COMPONENT_RELEASE_TAG,
        assets=assets+[dict(name='HomeLibre.components.json',size=len(feed),
            browser_download_url='https://github.com/Dicur3x/MyHomeLib/releases/download/'+helper.COMPONENT_RELEASE_TAG+'/HomeLibre.components.json')])
    with (options.output/'local-mirror-release.json').open('xb') as stream:
        stream.write(helper.json_bytes(metadata))
    with (options.output/'format-component-assets.json').open('xb') as stream:
        stream.write(helper.json_bytes(assets))
    print(json.dumps(assets, ensure_ascii=False, indent=2))
