"""Isolated read-only KindleUnpack bridge for unencrypted MOBI/KF8 books."""
import contextlib
import importlib.util
import io
import json
import os
from pathlib import Path
import re
import struct
import subprocess
import sys


class Mobi7ImageRecords:
    def __init__(self, names):
        self.names = names

    def __getitem__(self, index):
        # MOBI references are one-based, so the decoder's index -1 means
        # an invalid reference to record zero, not the last illustration.
        if 0 <= index < len(self.names) and self.names[index]:
            return self.names[index]
        # KindleUnpack generates imageNNNNN names for actual resources.
        # Leave a distinct missing-image path for the regular HTML reader.
        return f'homelibre-missing-mobi-image-{index + 1}.img'


def explicit_asins(header):
    # KindleUnpack generates a UUID when this EXTH field is absent.
    start = 16 + int.from_bytes(header[20:24], 'big')
    if start < 40 or start + 12 > len(header) or header[start:start + 4] != b'EXTH':
        return []
    length, count = struct.unpack_from('>II', header, start + 4)
    position, end = start + 12, start + length
    if not position <= end <= len(header) or count > (end - position) // 8:
        return []
    values = []
    for _ in range(count):
        if position + 8 > end:
            return []
        number, size = struct.unpack_from('>II', header, position)
        if not 8 <= size <= end - position:
            return []
        if number == 113 and 8 < size <= 136:
            value = header[position + 8:position + size].decode('ascii', errors='replace')
            if value.isascii() and all(char.isalnum() or char in '-_.' for char in value) and value not in values:
                values.append(value)
        position += size
    return values


def repair_legacy_jpeg_records(data, offsets, header):
    """Recover a legacy MOBI whose JPEG records became shorter on disk."""
    count = len(offsets) - 1
    if len(header) < 0xd8 or not 1 <= int.from_bytes(header[36:40], 'big') < 8:
        return None
    first_image, = struct.unpack_from('>I', header, 0x6c)
    fcis, fcis_count, flis, flis_count = struct.unpack_from('>IIII', header, 0xc8)
    text_records = int.from_bytes(header[8:10], 'big')
    if not (0 < text_records < first_image < flis == count - 3 and
            fcis == flis + 1 and fcis_count == flis_count == 1 and
            offsets[flis] > len(data) and data.startswith(b'\xff\xd8\xff', offsets[first_image])):
        return None
    if any(left >= right for left, right in zip(offsets[:count-1], offsets[1:count])):
        return None

    # External text-mode copies can remove bytes inside images. Match only
    # adjacent JPEG boundaries and independently verify the FLIS/FCIS trailer.
    # An ambiguous match must not make images slide into the previous slot.
    boundaries = [offsets[first_image]]
    for index in range(first_image + 1, flis + 1):
        declared = offsets[index]
        signature = rb'\xff\xd9(?=FLIS)' if index == flis else rb'\xff\xd9(?=\xff\xd8\xff)'
        start = max(boundaries[-1], declared - 4096 - 2)
        matches = list(re.finditer(signature, data[start:declared + 4]))
        if len(matches) != 1:
            return None
        boundary = start + matches[0].end()
        if declared - boundary < offsets[index-1] - boundaries[-1] or boundary <= boundaries[-1]:
            return None
        boundaries.append(boundary)
    shift = offsets[flis] - boundaries[-1]
    real_fcis, end = offsets[fcis] - shift, offsets[-2] - shift
    if not (boundaries[-1] < real_fcis < end < len(data) and data.startswith(b'FCIS', real_fcis)
            and data[end:] in (b'\xe9\x8e\r\n', b'\xe9\x8e\n')):
        return None

    spec = importlib.util.spec_from_file_location('homelib_mobi_jpeg_repair', Path(__file__).with_name('tiff_jpeg.py'))
    jpeg = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(jpeg)
    repaired = bytearray(data[:boundaries[0]])
    notices = {}
    for index, (start, stop) in enumerate(zip(boundaries, boundaries[1:]), first_image):
        struct.pack_into('>I', repaired, 78 + index * 8, len(repaired))
        picture = data[start:stop]
        if len(picture) == offsets[index+1] - offsets[index]:
            repaired.extend(picture)
            continue
        # Force validation of the entropy data even if the damaged copy has
        # an end marker. The normal JPEG recovery keeps only verified content.
        recovered = jpeg.recover_jpeg(picture[:-2])
        if recovered is None:
            continue  # Keep the physical record slot for the missing-image label.
        repaired.extend(recovered.data)
        notice = 'Повреждённая иллюстрация MOBI частично восстановлена.'
        if recovered.rows < recovered.original_rows:
            notice += f' Сохранены верхние {recovered.rows} из {recovered.original_rows} строк.'
        elif recovered.preview_scans:
            notice += f' Сохранено проходов JPEG: {recovered.preview_scans}.'
        notices[index] = notice
    for index, start, stop in ((flis, boundaries[-1], real_fcis), (fcis, real_fcis, end),
                               (count - 1, end, len(data))):
        struct.pack_into('>I', repaired, 78 + index * 8, len(repaired))
        repaired.extend(data[start:stop])
    return repaired, notices


def main():
    source, manifest, work = [Path(p).resolve() for p in sys.argv[1:4]]
    if manifest.exists() or work.exists() or not source.is_file(): raise ValueError('Invalid owned conversion paths')
    if source.stat().st_size > 64 * 1024 * 1024: raise ValueError('Kindle source exceeds 64 MB')
    with source.open('rb') as f:
        header = f.read(86)
        if len(header) != 86 or header[60:68] != b'BOOKMOBI': raise ValueError('Unsupported Palm/Kindle container')
        offset = struct.unpack('>I', header[78:82])[0]
        if offset + 40 > source.stat().st_size: raise ValueError('Incomplete Kindle header')
        f.seek(offset); record = f.read(40)
    if record[16:20] != b'MOBI': raise ValueError('Unsupported legacy PalmDoc container')
    encrypted=struct.unpack('>H', record[12:14])[0]!=0
    if struct.unpack('>I', record[4:8])[0] > 64 * 1024 * 1024: raise ValueError('Kindle text exceeds 64 MB')
    work.mkdir()
    compatibility_warnings=[]
    image_notices = {}
    if encrypted:
        prepared=work/'prepared.mobi'
        decoder=Path(__file__).with_name('legacy_helper.py')
        native = Path(sys.argv[4]).resolve() if len(sys.argv) > 4 else decoder.parent/'vendor/calibre_legacy/native/HomeLibreLegacy.dll'
        if len(sys.argv) <= 4 and not native.is_file():
            native = native.with_name('HomeLibLegacy.dll')
        result=subprocess.run([sys.executable,'-I','-B','-X','utf8',str(decoder),str(source),str(prepared),
                               '--kindle','--native-library',str(native)],capture_output=True,timeout=60,creationflags=0x08000000)
        if result.returncode:
            detail = result.stderr.decode('utf-8', errors='replace').rstrip().rsplit('\n', 1)[-1].strip()
            raise ValueError(detail.removeprefix('ValueError: ') or 'Не удалось открыть защищённый файл Mobipocket.')
        source=prepared
        compatibility_warnings.append('Стандартное кодирование Mobipocket подготовлено по ключу самого файла; исходник не изменён.')
    # Some old public-domain MOBI files leave a zero/unrelated NCX pointer.
    # A non-INDX record is not a usable navigation index. Clear only that
    # impossible pointer in the owned copy; keep all book text and resources.
    data=source.read_bytes();count=int.from_bytes(data[76:78],'big')
    if not 2<=count<=20000 or 78+count*8>len(data):raise ValueError('Invalid Kindle record table')
    offsets=[int.from_bytes(data[78+index*8:82+index*8],'big') for index in range(count)]+[len(data)]
    if offsets[0]<78+count*8 or any(a>b or b>len(data) for a,b in zip(offsets,offsets[1:])):
        recovery = None
        if '--recover' in sys.argv[6:] and 78 + count * 8 <= offsets[0] < offsets[1] <= len(data):
            recovery = repair_legacy_jpeg_records(data, offsets, data[offsets[0]:offsets[1]])
        if recovery is None:
            raise ValueError('Повреждены границы записей MOBI. Для сохранения читаемой части включите восстановление.')
        data, image_notices = recovery
        source = work / 'records-compatible.mobi'
        source.write_bytes(data)
        offsets = [struct.unpack_from('>I', data, 78 + index * 8)[0] for index in range(count)] + [len(data)]
        compatibility_warnings.append('Повреждена таблица записей MOBI. Читаемый текст и доступные изображения '
                                      'сохранены. Повреждённые изображения отмечены в книге.')
    header=bytes(data[offsets[0]:offsets[1]])
    if len(header)>=248 and int.from_bytes(header[20:24],'big')+16>=248 and int.from_bytes(header[36:40],'big')<8:
        index=int.from_bytes(header[244:248],'big')
        if index!=0xffffffff and (index>=count or data[offsets[index]:offsets[index]+4]!=b'INDX'):
            patched=bytearray(data);patched[offsets[0]+244:offsets[0]+248]=b'\xff'*4
            source=work/'navigation-compatible.mobi';source.write_bytes(patched)
            compatibility_warnings.append('В исходном MOBI повреждён указатель оглавления. Текст и ресурсы перенесены; навигация строится по доступным заголовкам.')
    def inside(path):
        path = Path(os.fsdecode(path)).resolve()
        return path == work or path.is_relative_to(work) or path == manifest
    def audit(event, args):
        if event == 'open' and not isinstance(args[0], int):
            mode, flags = args[1], args[2]
            writing = (mode is not None and any(x in mode for x in 'wax+')) or flags & (os.O_WRONLY | os.O_RDWR | os.O_CREAT | os.O_TRUNC)
            if writing and not inside(args[0]): raise PermissionError('Write outside owned Kindle workspace')
        elif event in {'os.mkdir', 'os.remove', 'os.rmdir'} and not inside(args[0]): raise PermissionError('Change outside owned Kindle workspace')
        elif event in {'socket.connect', 'subprocess.Popen', 'os.system', 'os.symlink', 'os.link'}: raise PermissionError('External operation during Kindle unpacking')
    sys.addaudithook(audit)
    kindle_root=Path(sys.argv[5]).resolve() if len(sys.argv)>5 else Path(__file__).resolve().parents[1]/'kindle'
    sys.path.insert(0,str(kindle_root))
    from lib import kindleunpack
    from convert_kf8 import unpack_preserving_resource_slots

    HTMLProcessor = kindleunpack.HTMLProcessor
    insert_hrefs = HTMLProcessor.insertHREFS
    def insert_mobi7_hrefs(processor):
        names = processor.rscnames
        processor.rscnames = Mobi7ImageRecords(names)
        try:
            return insert_hrefs(processor)
        finally:
            processor.rscnames = names

    HTMLProcessor.insertHREFS = insert_mobi7_hrefs
    try:
        with contextlib.redirect_stdout(io.StringIO()):
            incomplete_fonts = unpack_preserving_resource_slots(kindleunpack, source, work, epubver='3')
    finally:
        HTMLProcessor.insertHREFS = insert_hrefs
    if incomplete_fonts:
        records = ', '.join(map(str, incomplete_fonts))
        compatibility_warnings.append(f'Не перенесены встроенные шрифты Kindle. Повреждённые записи: {records}.')
    files = [p for p in work.rglob('*') if p.is_file()]
    if len(files) > 20000 or sum(p.stat().st_size for p in files) > 256 * 1024 * 1024: raise ValueError('Kindle resources exceed conversion limits')
    epubs = [p for p in files if p.suffix.lower() == '.epub']
    if len(epubs) == 1: result = {'format': 'epub', 'path': str(epubs[0])}
    elif not epubs and (work / 'mobi7/book.html').is_file(): result = {'format': 'html', 'path': str(work / 'mobi7/book.html')}
    else: raise ValueError('KindleUnpack did not produce one readable book')
    if result['format'] == 'html':
        result['asins'] = explicit_asins(header)
        result['image_notices'] = {
            path.name: image_notices[int(match[1])] for path in files
            if (match := re.fullmatch(r'(?:image|cover|thumb)(\d{5})\.jpe?g', path.name))
            and int(match[1]) in image_notices
        }
    result['warnings']=compatibility_warnings
    with manifest.open('x', encoding='utf-8') as f: json.dump(result, f)
    print('OK unencrypted Kindle text and resources')


if __name__ == '__main__':
    try: main()
    except Exception as error:
        print(type(error).__name__ + ': ' + str(error)); sys.exit(1)
