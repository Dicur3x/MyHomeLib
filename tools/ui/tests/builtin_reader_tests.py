"""Isolated reader checks. The optional real-formats case reads selected archives only."""
import argparse, pathlib, tempfile, shutil, hashlib, subprocess, zipfile, base64, os, json, time

p = argparse.ArgumentParser()
p.add_argument('runtime', type=pathlib.Path)
p.add_argument('exe', type=pathlib.Path)
p.add_argument('pdfium', type=pathlib.Path)
p.add_argument('--review-output', type=pathlib.Path, help='Copy book appearance review images out of the private test profile')
p.add_argument('--toolbar-preview', action='store_true', help='Keep the isolated native toolbar preview open until its window is closed')
p.add_argument('--keep', action='store_true')
p.add_argument('--epub-fixtures',type=pathlib.Path,help='Five read-only selected real EPUB fixtures')
p.add_argument('--formatting-book',type=pathlib.Path,help='Optional read-only real FB2 fixture for formatting checks')
p.add_argument('--feedback-pdf',type=pathlib.Path,help='Read-only scanned PDF fixture for cache checks')
p.add_argument('--pdf-repair-fixture',type=pathlib.Path,help='Read-only PDF with legacy Cyrillic and a missing Unicode mapping for pdf-current-page-search')
p.add_argument('--selection-fixtures',type=pathlib.Path,help='Read-only selected FB2 EPUB TXT fixtures')
p.add_argument('--illustrated-book',type=pathlib.Path,help='Read-only restored Anthropoesthetics fixture for the reported illustration/paragraph')
p.add_argument('--doc-fixtures',type=pathlib.Path,help='Read-only DOC plus independently checked text')
p.add_argument('--timeout', type=int, default=600)
p.add_argument('--books-root', type=pathlib.Path, help='Read-only archive directory for cases using selected real books')
p.add_argument('--headers-json', type=pathlib.Path, help='Selected format header inventory for real-formats')
p.add_argument('--raster-catalog', type=pathlib.Path, help='Selected DjVu/comic/TIFF archive inventory')
p.add_argument('--djvu-navigation-book', type=pathlib.Path, help='Read-only DjVu fixture for rapid page turns')
p.add_argument('--scan-navigation-book', type=pathlib.Path, help='Read-only PDF, TIFF or comic archive for rapid page turns')
p.add_argument('--legacy-scan-book', type=pathlib.Path, help='Read-only twenty-page FB2 scan export with generated labels')
p.add_argument('--jpeg-book',type=pathlib.Path,help='Read-only FB2 or single-FB2 ZIP for compressed-picture regression')
p.add_argument('--case', choices=('jpeg-rtf','multilingual-fonts','preformatted-book','html-image-sizes','export-picker-preview','feedback19-reader','optional-fonts','selection-contrast','word-selection','reader-lookup','reader-text-encoding','book-appearance','reader-toolbar','text-selection','illustrated-selection','selection-geometry','doc-reader','feedback16-reader','reader-note-ui','reader-additions','real-epub','epub-outline','epub-styles','epub-flow','large-book','reader-colors','loading-navigation','loading-preferences','same-position-navigation','precision-wheel','document-spacing','pdf-current-page-search','pdf-copy-hyphens','oct10-reader','oct11-reader','unspaced-history','footnotes','word-footnotes','real-formats','raster-reader','release-pagination','chapter-pages','djvu-navigation','scan-navigation','inline-page-jump','search-pagination','legacy-scan-fb2'))
a = p.parse_args()
if a.pdf_repair_fixture and a.case != 'pdf-current-page-search':
    p.error('--pdf-repair-fixture requires --case pdf-current-page-search')
if a.case == 'djvu-navigation' and (not a.djvu_navigation_book or not a.djvu_navigation_book.is_file()):
    p.error('--djvu-navigation-book must name a readable DjVu fixture')
if a.case == 'legacy-scan-fb2' and (not a.legacy_scan_book or not a.legacy_scan_book.is_file()):
    p.error('--legacy-scan-book must name a readable FB2 fixture')
scan_extensions = {'.pdf': 'PDF', '.tiff': 'TIFF', '.tif': 'TIFF',
                   '.cbz': 'Комикс', '.cbr': 'Комикс', '.cb7': 'Комикс'}
if a.case == 'scan-navigation' and (not a.scan_navigation_book or not a.scan_navigation_book.is_file()
                                    or a.scan_navigation_book.suffix.lower() not in scan_extensions):
    p.error('--scan-navigation-book must name a readable PDF, TIFF or comic archive')
if a.case in ('real-formats', 'raster-reader', 'release-pagination'):
    if a.books_root is None or not a.books_root.is_dir():
        p.error('--books-root must name the existing read-only archive directory')
    books_root = a.books_root.resolve()
    inventory = a.headers_json if a.case == 'real-formats' else a.raster_catalog
    if inventory is None or not inventory.is_file():
        p.error('--headers-json or --raster-catalog must name the matching selected fixture inventory')
runtime, exe, pdfium = a.runtime.resolve(), a.exe.resolve(), a.pdfium.resolve()
root = pathlib.Path(tempfile.mkdtemp(prefix='HomeLibRu-native-reader-')).resolve()
assert root.parent == pathlib.Path(tempfile.gettempdir()).resolve()
assert root.name.startswith('HomeLibRu-native-reader-')
try:
    shutil.copy2(exe, root/exe.name)
    if a.case not in ('jpeg-rtf','multilingual-fonts','optional-fonts','chapter-pages'): shutil.copy2(pdfium, root/'pdfium.dll')
    for name in ('sqlite3.dll','libzstd.dll'):
        if (runtime/name).exists(): shutil.copy2(runtime/name, root/name)
    for file in runtime.glob('genres*.glst'):shutil.copy2(file,root/file.name)
    shutil.copy2(pathlib.Path(__file__).resolve().parents[3]/'Installer/Components.json',root/'COMPONENTS.json')
    for arch_dir in ('tools/webp','tools/7zip','tools/djvu','tools/fonts','tools/pdfium','tools/doc'):
        if a.case in ('jpeg-rtf','chapter-pages'): continue
        if a.case in ('multilingual-fonts','optional-fonts') and arch_dir!='tools/fonts': continue
        if a.case in ('word-selection','reader-lookup','book-appearance','reader-toolbar') and arch_dir not in ('tools/fonts','tools/pdfium'): continue
        if arch_dir=='tools/fonts' and a.case=='optional-fonts':
            files=json.loads((runtime/arch_dir/'manifest.json').read_text(encoding='utf-8-sig'))['files']
            for file in files:
                name=file['path']
                if name.startswith(('ptserif/','ptsans/')) or name.startswith(tuple('noto/'+family+'-'+style+'.ttf' for family in ('NotoSerif','NotoSans') for style in ('Regular','Bold','Italic','BoldItalic'))):
                    dest=root/arch_dir/name; dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(runtime/arch_dir/name,dest)
            shutil.copy2(runtime/arch_dir/'manifest.json',root/arch_dir/'manifest.json')
        elif (runtime/arch_dir).exists(): shutil.copytree(runtime/arch_dir, root/arch_dir)
    for marker in ('uselocaldata','uselocaltemp'): (root/marker).write_text('')
    (root/'native-regression.marker').write_text('HomeLib Ru isolated native regression v1',encoding='utf-8')
    (root/'myhomelib2.ini').write_text('[SYSTEM]\nCheckUpdates=0\n[OPDS]\nEnabled=0\n',encoding='utf-8')
    if a.case=='djvu-navigation':
        shutil.copy2(a.djvu_navigation_book, root/'navigation.djvu')
    if a.case=='legacy-scan-fb2':
        shutil.copy2(a.legacy_scan_book, root/'legacy-scan.fb2')
    if a.case=='scan-navigation':
        extension = a.scan_navigation_book.suffix.lower()
        shutil.copy2(a.scan_navigation_book, root/('navigation'+extension))
    if a.case=='jpeg-rtf':
        from PIL import Image, ImageDraw
        import io
        picture=Image.new('RGB',(640,640),(20,140,50))
        ImageDraw.Draw(picture).rectangle((150,150,490,490),fill=(200,30,40))
        encoded=io.BytesIO();picture.save(encoded,format='JPEG',quality=85)
        # A complete JPEG may be followed by bytes that resemble another scan header.
        jpeg = encoded.getvalue() + b'\xff\xda\x00\x02padding'
        body='<p>Before ❤️ after and words with spaces. Manual break A\u2028Manual break B. Narrow A\u202fB е\u202fВ »\u202fend.</p>'+''.join('<p>JPEG paragraph '+str(i)+'</p><image l:href="#j"/>' for i in range(240))
        (root/'jpeg-repeated.fb2').write_text('<FictionBook xmlns:l="http://www.w3.org/1999/xlink"><body><section>'+body+'</section></body><binary id="j" content-type="image/jpeg">'+base64.b64encode(jpeg).decode()+'</binary></FictionBook>',encoding='utf-8')
        png=Image.new('RGBA',(640,640),(0,0,0,0))
        drawing=ImageDraw.Draw(png); drawing.rectangle((40,40,600,600),fill=(20,140,50,255))
        drawing.rectangle((180,180,460,460),fill=(200,30,40,255))
        png_bytes=io.BytesIO();png.save(png_bytes,format='PNG')
        with zipfile.ZipFile(root/'png-repeated.epub','w',zipfile.ZIP_DEFLATED) as z:
            z.writestr('META-INF/container.xml','<container><rootfiles><rootfile full-path="OPS/book.opf"/></rootfiles></container>')
            z.writestr('OPS/book.opf','<package><metadata><title>PNG pictures</title></metadata><manifest><item id="book" href="book.xhtml"/><item id="pic" href="pic.png"/></manifest><spine><itemref idref="book"/></spine></package>')
            z.writestr('OPS/book.xhtml','<html><body>'+''.join('<p>JPEG paragraph '+str(i)+'</p><img src="pic.png"/>' for i in range(240))+'</body></html>')
            z.writestr('OPS/pic.png',png_bytes.getvalue())
        if a.jpeg_book:
            source=a.jpeg_book.resolve(strict=True); original=hashlib.sha256(source.read_bytes()).hexdigest()
            if source.suffix.lower()=='.zip':
                with zipfile.ZipFile(source) as z:
                    members=[info for info in z.infolist() if info.filename.lower().endswith('.fb2')]
                    assert len(members)==1 and members[0].file_size<64*1024*1024
                    (root/'jpeg-real.fb2').write_bytes(z.read(members[0]))
            else:
                assert source.suffix.lower()=='.fb2' and source.stat().st_size<64*1024*1024
                shutil.copyfile(source,root/'jpeg-real.fb2')
            assert hashlib.sha256(source.read_bytes()).hexdigest()==original
    if a.case=='optional-fonts':
        os.environ['LOCALAPPDATA']=str(root/'isolated-profile')
        cache=root/'isolated-profile/HomeLibRu/Fonts/noto';cache.mkdir(parents=True)
        shutil.copy2(runtime/'tools/fonts/noto/NotoSerifBengali-Regular.ttf',cache/'NotoSerifBengali-Regular.ttf')
        (root/'basic-fonts.txt').write_text('Русский ё English Українська ї є ґ Беларуская ў',encoding='utf-8')
        (root/'existing-fonts.txt').write_text('Հայերեն ընթերցում։',encoding='utf-8')
        (root/'optional-fonts.txt').write_text(('বাংলা বই পড়া। '+ 'পড়ার জন্য বইয়ের লেখা। '*15+'\n')*100,encoding='utf-8')
    if a.case=='illustrated-selection':
        from illustrated_selection_fixture import prepare
        prepare(root)
        if a.illustrated_book:
            assert a.illustrated_book.is_file() and a.illustrated_book.stat().st_size < 64*1024*1024
            shutil.copy2(a.illustrated_book,root/'illustrated-selection-real.fb2')
    if a.toolbar_preview:
        assert a.case=='reader-toolbar'
        (root/'reader-toolbar-preview.flag').write_text('isolated native visual review',encoding='utf-8')
    if a.case=='reader-note-ui':
        (root/'contents-progress.fb2').write_text('<FictionBook><body><section><title><p>Заметки</p></title><p>Текст книги для заметки.</p></section></body></FictionBook>',encoding='utf-8')
    if a.case=='footnotes':
        paragraphs=''.join('<p>'+'Long middle paragraph. '*25+'</p>' for _ in range(35))
        (root/'footnotes.fb2').write_text(
            '<FictionBook xmlns:l="http://www.w3.org/1999/xlink"><description><title-info><book-title>Footnotes</book-title></title-info></description>'
            '<body><section><p>Reference <a l:href="#note1" type="note">[1]</a> and repeated <a l:href="#note1" type="note">[1]</a>.</p>'+paragraphs+
            '<p>Second reference <a l:href="#note2" type="note">[2]</a>.</p><p>Regular <strong>bold</strong> and <emphasis>italic</emphasis> text.</p>'
            '<p>Encoded reference <a l:href="#note3" type="note">[3]</a>.</p><p>Broken reference <a l:href="#missing" type="note">[x]</a>.</p></section></body>'
            '<body name="notes"><section id="note1"><title><p>1</p></title><p>First note content with Unicode ё.</p></section>'
            '<section id="note2"><title><p>2</p></title><p>Second note content.</p></section><section id="note3"><p>Encoded note content.</p></section></body></FictionBook>',encoding='utf-8')
        with zipfile.ZipFile(root/'footnotes.epub','w') as z:
            z.writestr('META-INF/container.xml','<container><rootfiles><rootfile full-path="OPS/book.opf"/></rootfiles></container>')
            z.writestr('OPS/book.opf','<package><metadata><title>Footnotes</title></metadata><manifest><item id="main" href="main.xhtml"/>'
                '<item id="notes" href="notes.xhtml"/></manifest><spine><itemref idref="main"/><itemref idref="notes" linear="no"/></spine></package>')
            z.writestr('OPS/main.xhtml','<html xmlns:epub="http://www.idpf.org/2007/ops"><body><p>Reference '
                '<a epub:type="noteref" href="notes.xhtml#note1">[1]</a> and repeated <a role="doc-noteref" href="notes.xhtml#note1">[1]</a>.</p>'+paragraphs+
                '<p>Second reference <a epub:type="noteref" href="notes.xhtml#note2">[2]</a>.</p><p>Regular <strong>bold</strong> and <em>italic</em> text.</p>'
                '<p><a epub:type="noteref" href="notes.xhtml#%D0%BD%D0%BE%D1%82%D0%B0%2B3">[3]</a></p>'
                '<p><a epub:type="noteref" href="bad.xhtml#one">bad</a><a epub:type="noteref" href="bad.xhtml#two">bad</a>'
                '<a epub:type="noteref" href="https://example.invalid/note#one">external</a></p></body></html>')
            z.writestr('OPS/bad.xhtml','<broken')
            z.writestr('OPS/notes.xhtml','<html xmlns:epub="http://www.idpf.org/2007/ops"><body><aside id="note1" epub:type="footnote"><p>First note content with Unicode ё.</p></aside>'
                '<aside id="note2" role="doc-footnote"><p>Second note content.</p></aside><aside id="нота+3" epub:type="footnote"><p>Encoded note content.</p></aside></body></html>')
    if a.case=='real-formats':
        headers=a.headers_json
        rows=json.loads(headers.read_text(encoding='utf-8'))
        formats=root/'formats'; formats.mkdir()
        base=books_root
        chosen=[r for r in rows if r.get('status')=='read original header' and
                (r.get('signature') in ('MHTML','Windows Write') or
                 r.get('catalog_ext') in ('.fb','.original_fb2','.gdoc','.325949'))]
        assert len(chosen)>=8,'Expected original format examples missing'
        archives={}; stamps={}; evidence=[]
        try:
            for row in chosen:
                source=(base/row['archive']).resolve(); assert source.parent==base
                if source not in archives:
                    stamps[source]=(source.stat().st_size,source.stat().st_mtime_ns)
                    archives[source]=zipfile.ZipFile(source,'r')
                z=archives[source]; info=z.getinfo(row['actual_member'])
                assert info.file_size<64*1024*1024
                data=z.read(info)  # complete member CRC is checked by zipfile
                name=f"{row['book_id']}{row['catalog_ext']}"
                (formats/name).write_bytes(data)
                evidence.append({'archive':row['archive'],'member':row['actual_member'],'fixture':name,
                                 'bytes':len(data),'sha256':hashlib.sha256(data).hexdigest()})
        finally:
            for z in archives.values():z.close()
        assert all(stamp==(source.stat().st_size,source.stat().st_mtime_ns) for source,stamp in stamps.items())
        (root/'real-formats-evidence.json').write_text(json.dumps(evidence,ensure_ascii=False,indent=2),encoding='utf-8')
    # An actual PNG from a generated RGB image, independent of personal files.
    import struct,zlib
    def chunk(tag,data): return struct.pack('>I',len(data))+tag+data+struct.pack('>I',zlib.crc32(tag+data)&0xffffffff)
    png=b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',160,100,8,2,0,0,0))
    pixels=b''.join(b'\0'+bytes([25,100+(y%80),180])*160 for y in range(100))
    png+=chunk(b'IDAT',zlib.compress(pixels))+chunk(b'IEND',b'')
    if a.case in ('raster-reader','release-pagination'):
        from PIL import Image
        import io
        pages=[Image.new('RGB',(400,600),color) for color in ('red','lime','blue')]
        pages[0].save(root/'page.png')
        pages[0].save(root/'pages.tiff',save_all=True,append_images=pages[1:],compression='tiff_deflate')
        with zipfile.ZipFile(root/'pages.cbz','w',zipfile.ZIP_DEFLATED) as z:
            for name,img in zip(('page1.png','page2.png','page10.png'),pages):
                stream=io.BytesIO(); img.save(stream,format='PNG'); z.writestr(name,stream.getvalue())
            z.writestr('__MACOSX/._page0.png',b'not an image')
        with zipfile.ZipFile(root/'broken-page.cbz','w',zipfile.ZIP_DEFLATED) as z:
            for name,img in (('1.png',pages[0]),('3.png',pages[2])):
                stream=io.BytesIO(); img.save(stream,format='PNG'); z.writestr(name,stream.getvalue())
            z.writestr('2.png',b'corrupt page')
        with zipfile.ZipFile(root/'broken-first.cbz','w',zipfile.ZIP_DEFLATED) as z:
            z.writestr('1.png',b'corrupt page')
            z.writestr('2.png',b'')
            stream=io.BytesIO(); pages[2].save(stream,format='PNG'); z.writestr('3.png',stream.getvalue())
        Image.new('RGB',(4001,4001),'red').save(root/'large-page.tiff',compression='tiff_deflate')
        arch=root/'comic-input'; arch.mkdir()
        for name,img in zip(('page1.png','page2.png','page10.png'),pages):img.save(arch/name)
        sevenzip=root/'tools/7zip/7z.exe'
        if not sevenzip.is_file(): sevenzip=root/'tools/7zip/7za.exe'
        subprocess.run([str(sevenzip),'a',str(root/'pages.cb7'),str(arch/'*.png'),'-t7z'],stdout=subprocess.PIPE,check=True)
        real=root/'raster-real'; real.mkdir()
        catalog=json.loads(a.raster_catalog.read_text(encoding='utf8'))[-1]
        selected={}
        for row in catalog['samples']:
            if row['ext'] in ('.cbr','.cbz','.djvu','.tiff') and row['ext'] not in selected:selected[row['ext']]=row
        evidence=[]
        for ext,row in selected.items():
            source=(books_root/row['folder']).resolve()
            assert source.parent==books_root
            if not source.exists():continue
            stamp=(source.stat().st_size,source.stat().st_mtime_ns)
            with zipfile.ZipFile(source,'r') as z:
                member=row['file_name']+ext
                if member not in z.namelist():continue
                info=z.getinfo(member); assert info.file_size<128*1024*1024
                data=z.read(info)
            assert stamp==(source.stat().st_size,source.stat().st_mtime_ns)
            fixture=real/(str(row['book_id'])+ext); fixture.write_bytes(data)
            evidence.append(dict(book_id=row['book_id'],archive=str(source),member=member,bytes=len(data),sha256=hashlib.sha256(data).hexdigest()))
        assert any(x['member'].endswith('.djvu') for x in evidence),'No original DjVu fixture read'
        (root/'raster-real-evidence.json').write_text(json.dumps(evidence,ensure_ascii=False,indent=2),encoding='utf8')
    with zipfile.ZipFile(root/'css-style.epub','w') as z:
        z.writestr('META-INF/container.xml','<container><rootfiles><rootfile full-path="OPS/book.opf"/></rootfiles></container>')
        z.writestr('OPS/book.opf','<package><manifest><item id="main" href="main.xhtml"/></manifest><spine><itemref idref="main"/></spine></package>')
        z.writestr('OPS/book.css','p.center {text-align:center; margin-bottom:12px} .bold {font-weight:bold} span.small {font-size:75%; font-style:italic} h1 {font-size:150%} p.center {text-indent:0}')
        z.writestr('OPS/main.xhtml','<html><head><link rel="stylesheet" href="book.css"/><style>p.right {text-align:right} .bold {font-weight:normal} p.center {font-weight:bold}</style></head>'
            '<body><h1>Цветной заголовок</h1><p class="center">Центр <span class="small">малый курсив</span> центр.</p><p class="right" style="font-style:italic">Правый абзац.</p>'
            '<p><span class="bold">обычный</span> <span class="bold" style="font-weight:bold">жирный</span> текст.</p></body></html>')
    (root/'search.txt').write_text('Needle needle NEEDLE needled cat cathedral.',encoding='utf-8-sig')
    for filename,transfer in (('mime.mht','base64'),('mime-qp.mhtml','quoted-printable')):
        import quopri
        html='<html><body><h1>Русский текст</h1><img src="cid:cover"><p>Сохранённая книга</p><script>script-secret</script></body></html>'.encode('cp1251')
        payload=base64.b64encode(html) if transfer=='base64' else quopri.encodestring(html)
        mime=(b'MIME-Version: 1.0\r\nContent-Type: multipart/related;\r\n boundary="own-boundary"\r\n\r\n--own-boundary\r\n'
              b'Content-Type: text/html; charset="windows-1251"\r\nContent-Transfer-Encoding: '+transfer.encode()+b'\r\n\r\n'+payload+
              b'\r\n--own-boundary\r\nContent-Type: image/png\r\nContent-ID: <cover>\r\nContent-Transfer-Encoding: base64\r\n\r\n'+
              base64.b64encode(png)+b'\r\n--own-boundary--\r\n')
        (root/filename).write_bytes(mime)
    location='file:///C:/Книги/рисунок.png'
    encoded_folder=base64.b64encode('file:///C:/Книги/'.encode('cp1251'))
    encoded_name=base64.b64encode('рисунок.png'.encode('cp1251'))
    document_location='https://example.invalid/book.htm'
    html=(f'<html><body><p>Текст до картинок</p><img src=""><img width=12>'
          f'<IMG align=left\r\nsrc="{location}"><img src=cid:cover><p>Текст после картинок</p>'
          f'<p><A\r\n href="{document_location}#part">Ссылка внутри архива</A></p>'
          '<p><A NAME=part>Пункт из архива</A></p></body></html>').encode('cp1251')
    (root/'mime-location.mht').write_bytes(
        b'MIME-Version: 1.0\r\nContent-Type: multipart/related; boundary="fixture"\r\n\r\n--fixture\r\n'
        b'Content-Type: text/html; charset=windows-1251\r\nContent-Location: '+document_location.encode('ascii')+b'\r\n\r\n'+html+
        b'\r\n--fixture\r\nContent-Type: image/png\r\nContent-ID: <cover>\r\n'
        b'Content-Location: =?windows-1251?B?'+encoded_folder+b'?=\r\n =?windows-1251?B?'+encoded_name+b'?=\r\n'
        b'Content-Transfer-Encoding: base64\r\n\r\n'+base64.b64encode(png)+b'\r\n--fixture--\r\n')
    write_text='Текст Windows Write\r\nВторая строка.'.encode('cp1251')
    write_header=bytearray(128); write_header[:2]=b'\x31\xbe'; struct.pack_into('<I',write_header,14,128+len(write_text))
    (root/'write.wri').write_bytes(write_header+write_text)
    (root/'legacy.html').write_bytes('<html><meta charset="windows-1251"><body><h1>Русский HTML</h1>'
                                    '<p>Текст<br>ещё текст</p><p>&laquo;Глава&nbsp;1&raquo; &amp;laquo;</p>'
                                    '<script>script-secret</script></body></html>'.encode('cp1251'))
    (root/'fake.pdf').write_text('This is not a PDF',encoding='ascii')
    with zipfile.ZipFile(root/'sample.fb3','w',zipfile.ZIP_DEFLATED) as z:
        z.writestr('fb3/body.xml','<fb3-body><section><title><p>Глава FB3</p></title><p>Текст FB3</p></section></fb3-body>')
    text='Это длинный абзац для проверки перелистывания. Русский текст сохраняет буквы, знаки и порядок. '*5
    paragraphs=''.join('<p>'+text+'</p>' for _ in range(80))
    fb2=('<?xml version="1.0" encoding="utf-8"?><FictionBook xmlns="http://www.gribuser.ru/xml/fictionbook/2.0" xmlns:l="http://www.w3.org/1999/xlink">'
         '<description><title-info><book-title>Тестовая книга</book-title></title-info></description>'
         '<body><section><title><p>Первая глава</p></title><image l:href="#cover"/>'+paragraphs+
         '</section><section><title><p>Вторая глава</p></title><p>Текст второй главы</p>'+paragraphs+'</section></body>'
         '<binary id="cover" content-type="image/png">'+base64.b64encode(png).decode()+'</binary></FictionBook>')
    (root/'sample.fb2').write_text(fb2,encoding='utf-8')
    styled=('<?xml version="1.0" encoding="utf-8"?><FictionBook xmlns:l="http://www.w3.org/1999/xlink">'
            '<description><title-info><coverpage><image l:href="#cover"/></coverpage></title-info></description>'
            '<body><section><title><p>Оглавление</p><p>Первое название</p><p>Второе название</p></title>'
            '<epigraph><p>Цитата с оформлением</p><text-author>Автор цитаты</text-author></epigraph>'
            '<poem><stanza><v>Первая строка стиха</v><v>Вторая строка стиха</v></stanza></poem>'
            '<subtitle>Подзаголовок</subtitle>'+paragraphs+'</section></body>'
            '<binary id="cover" content-type="image/png">'+base64.b64encode(png).decode()+'</binary></FictionBook>')
    (root/'styled.fb2').write_text(styled,encoding='utf-8')

    (root/'alias.fb').write_text(fb2,encoding='utf-8')
    # Lossless WebP with JPEG metadata, matching a PNG pixel for pixel.
    webp=base64.b64decode('UklGRiQAAABXRUJQVlA4TBcAAAAvn8AYAAdQt2aUtv9hABLC//9KRP9T5wA=')
    solid_png=b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',160,100,8,2,0,0,0))
    solid_png+=chunk(b'IDAT',zlib.compress(b''.join(b'\0'+bytes([25,110,180])*160 for _ in range(100))))+chunk(b'IEND',b'')
    (root/'sample-webp.fb2').write_text(fb2.replace(base64.b64encode(png).decode(),base64.b64encode(webp).decode()).replace('image/png','image/jpeg'),encoding='utf-8')
    (root/'sample-equivalent-png.fb2').write_text(fb2.replace(base64.b64encode(png).decode(),base64.b64encode(solid_png).decode()),encoding='utf-8')
    (root/'text-only.fb2').write_text(fb2.replace('<image l:href="#cover"/>','').replace('<binary id="cover" content-type="image/png">'+base64.b64encode(png).decode()+'</binary>',''),encoding='utf-8')
    tall=b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',800,1800,8,2,0,0,0))
    tall+=chunk(b'IDAT',zlib.compress(b''.join(b'\0'+bytes([85,50+(y%80),190])*800 for y in range(1800))))+chunk(b'IEND',b'')
    (root/'large-image.fb2').write_text(fb2.replace(base64.b64encode(png).decode(),base64.b64encode(tall).decode()),encoding='utf-8')
    (root/'sample.txt').write_text('\n\n'.join(text for _ in range(180)),encoding='utf-8-sig')
    (root/'sample.rtf').write_text('{\\rtf1\\ansi\\deff0{\\fonttbl{\\f0 Georgia;}}\\f0\\fs28 '+('A test paragraph with enough words for several pages. '*20+'\\par ')*80+'}',encoding='ascii')
    with zipfile.ZipFile(root/'sample.epub','w',zipfile.ZIP_DEFLATED) as z:
        z.writestr('mimetype','application/epub+zip')
        z.writestr('META-INF/container.xml','<container><rootfiles><rootfile full-path="OPS/book.opf"/></rootfiles></container>')
        z.writestr('OPS/book.opf','<package><metadata><title>Тест EPUB</title></metadata><manifest><item id="first" href="z+chapter.xhtml"/><item id="second" href="a%20chapter.xhtml"/></manifest><spine><itemref idref="first"/><itemref idref="second"/></spine></package>')
        z.writestr('OPS/z+chapter.xhtml','<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.1//EN" "http://www.w3.org/TR/xhtml11/DTD/xhtml11.dtd"><html><body><h1>Первая по spine</h1><p>Эмодзи: 🌍 &nbsp; &mdash;</p><img src="images/p+cover.png"/>'+paragraphs+'</body></html>')
        z.writestr('OPS/a chapter.xhtml','<html><head><style>.inline { display: inline; }</style></head>'
                   '<body><h1>Вторая по spine</h1><table><tr><td><div>Первая строка</div>'
                   '<div>Вторая строка</div></td></tr></table><div><div class="inline">Текст</div>'
                   '<div class="inline">Встроке</div></div>'+paragraphs+'</body></html>')
        z.writestr('OPS/images/p+cover.png',png)
    with zipfile.ZipFile(root/'epub-layout-frame.epub','w',zipfile.ZIP_DEFLATED) as z:
        z.writestr('META-INF/container.xml','<container><rootfiles><rootfile full-path="book.opf"/></rootfiles></container>')
        z.writestr('book.opf','<package><metadata><title>Страничная рамка</title></metadata>'
                   '<manifest><item id="body" href="book.xhtml"/></manifest><spine><itemref idref="body"/></spine></package>')
        z.writestr('book.xhtml','<html><body><table><tbody><tr><td><p>Начало книги</p>'+paragraphs*2+
                   '<table><tr><td>А</td><td>Б</td></tr></table><p>Конец книги</p></td></tr></tbody></table></body></html>')
    # A permitted remote audio asset must not prevent offline local text reading.
    shutil.copy2(root/'sample.epub',root/'alias.epup')
    with zipfile.ZipFile(root/'sample.epub') as source, zipfile.ZipFile(root/'remote-assets.epub','w',zipfile.ZIP_DEFLATED) as z:
        for item in source.infolist():
            payload=source.read(item.filename)
            if item.filename=='OPS/book.opf':
                payload=payload.replace(b'</manifest>',b'<item id="audio" href="https://example.invalid/audio.mp3" media-type="audio/mpeg"/></manifest>')
            z.writestr(item.filename,payload)
    with zipfile.ZipFile(root/'sample.docx','w',zipfile.ZIP_DEFLATED) as z:
        z.writestr('[Content_Types].xml','<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"/>')
        z.writestr('word/_rels/document.xml.rels','<Relationships><Relationship Id="pic1" Target="media/p.png"/><Relationship Id="outside" Target="https://example.invalid/private.png" TargetMode="External"/></Relationships>')
        para=''.join('<w:p><w:r><w:t>'+text+'</w:t></w:r></w:p>' for _ in range(80))
        z.writestr('word/document.xml','<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><w:body><w:p><w:pPr><w:pStyle w:val="Heading1"/></w:pPr><w:r><w:rPr><w:b/></w:rPr><w:t>Первая глава</w:t></w:r></w:p><w:p><w:r><a:blip r:embed="pic1"/></w:r></w:p>'+para+'<w:p><w:pPr><w:pStyle w:val="Heading1"/></w:pPr><w:r><w:t>Вторая глава</w:t></w:r></w:p>'+para+'</w:body></w:document>')
        z.writestr('word/media/p.png',png)
    with zipfile.ZipFile(root/'sample.odt','w',zipfile.ZIP_DEFLATED) as z:
        z.writestr('mimetype','application/vnd.oasis.opendocument.text')
        z.writestr('content.xml','<office:document-content xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" xmlns:draw="urn:oasis:names:tc:opendocument:xmlns:drawing:1.0" xmlns:xlink="http://www.w3.org/1999/xlink"><office:body><office:text><text:h>Первая глава</text:h><draw:frame><draw:image xlink:href="Pictures/p.png"/></draw:frame>'+paragraphs+'<text:h>Вторая глава</text:h>'+paragraphs+'</office:text></office:body></office:document-content>')
        z.writestr('Pictures/p.png',png)
    with zipfile.ZipFile(root/'spacing.odt','w',zipfile.ZIP_DEFLATED) as z:
        z.writestr('content.xml','<office:document-content xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0"><office:body><office:text><text:p>A<text:s text:c="3"/>B<text:tab/>C</text:p><text:p>D<text:s/>E</text:p></office:text></office:body></office:document-content>')
    with zipfile.ZipFile(root/'spacing.docx','w',zipfile.ZIP_DEFLATED) as z:
        z.writestr('word/document.xml','<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body><w:p><w:r><w:t xml:space="preserve">A  B</w:t><w:tab/><w:t>C</w:t></w:r></w:p></w:body></w:document>')
    small=b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',20,12,8,2,0,0,0))
    small+=chunk(b'IDAT',zlib.compress(b''.join(b'\0'+bytes([12,80,150])*20 for _ in range(12))))+chunk(b'IEND',b'')
    extra='<binary id="cover" content-type="image/png">'+base64.b64encode(small).decode()+'</binary>'
    (root/'duplicate-image.fb2').write_text(fb2.replace('</FictionBook>',extra+'</FictionBook>'),encoding='utf-8')
    (root/'missing-images.fb2').write_text(fb2.replace('<image l:href="#cover"/>','<image l:href="#absent"/>'*25),encoding='utf-8')
    # Minimal valid vector PDF with three visibly distinct pages.
    objects=['<< /Type /Catalog /Pages 2 0 R /Outlines 10 0 R >>','<< /Type /Pages /Kids [3 0 R 5 0 R 7 0 R] /Count 3 >>']
    for n in range(3):
        content=f'{0.2+n*0.2} 0.4 0.8 rg 40 80 260 420 re f\n'.encode()
        if n==1: content+=b'BT /F1 18 Tf 50 550 Td (Needle on second page) Tj ET\n'
        objects.append(f'<< /Type /Page /Parent 2 0 R /MediaBox [0 0 400 600] /Resources << /Font << /F1 9 0 R >> >> /Contents {4+n*2} 0 R >>')
        objects.append(f'<< /Length {len(content)} >>\nstream\n'+content.decode()+'endstream')
    objects.extend(['<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
                    '<< /Type /Outlines /First 11 0 R /Last 12 0 R /Count 2 >>',
                    '<< /Title (Start) /Parent 10 0 R /Next 12 0 R /Dest [3 0 R /Fit] >>',
                    '<< /Title (End) /Parent 10 0 R /Prev 11 0 R /Dest [7 0 R /Fit] >>'])
    data=b'%PDF-1.4\n'; offsets=[0]
    for i,obj in enumerate(objects,1): offsets.append(len(data));data+=f'{i} 0 obj\n{obj}\nendobj\n'.encode()
    start=len(data);data+=f'xref\n0 {len(objects)+1}\n0000000000 65535 f \n'.encode()
    data+=b''.join(f'{v:010} 00000 n \n'.encode() for v in offsets[1:])
    data+=f'trailer\n<< /Size {len(objects)+1} /Root 1 0 R >>\nstartxref\n{start}\n%%EOF\n'.encode()
    (root/'sample.pdf').write_bytes(data)
    (root/'numeric.325949').write_bytes(data)
    content=b'BT /F1 18 Tf 40 500 Td (Needle needle NEEDLE needled) Tj ET\n'
    hyphen_content = (b'BT /F1 18 Tf 40 500 Td (Please keep this inter-) Tj ET\n'
                      b'BT /F1 18 Tf 40 478 Td (national example and ordinary pre-existing hyphen.) Tj ET\n')
    # The first 0041 has no Unicode mapping. PDFium returns the printable
    # glyph index, whereas the final A from the standard font is valid text.
    unmapped_content = (b'BT /F1 16 Tf 40 450 Td (First ) Tj /F2 16 Tf <004100420043> Tj /F1 16 Tf ( A final) Tj ET\n'
                        b'BT /F1 16 Tf 40 400 Td (Valid inter-) Tj ET\n'
                        b'BT /F1 16 Tf 40 380 Td (national) Tj ET\n')
    cmap = ('/CIDInit /ProcSet findresource begin\n12 dict begin\nbegincmap\n'
            '/CIDSystemInfo << /Registry (Adobe) /Ordering (UCS) /Supplement 0 >> def\n'
            '/CMapName /FixtureMap def /CMapType 2 def\n1 begincodespacerange\n<0000> <FFFF>\nendcodespacerange\n'
            '2 beginbfchar\n<0042> <D83CDF0D>\n<0043> <0043>\nendbfchar\nendcmap\n'
            'CMapName currentdict /CMap defineresource pop\nend\nend\n')
    for filename, width, page_content in (('search.pdf', 400, content),
                                          ('hyphen-copy.pdf', 500, hyphen_content),
                                          ('unmapped-copy.pdf', 500, unmapped_content)):
        unmapped = filename == 'unmapped-copy.pdf'
        fonts = '/F1 5 0 R /F2 6 0 R' if unmapped else '/F1 5 0 R'
        objects = ['<< /Type /Catalog /Pages 2 0 R >>', '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
                   f'<< /Type /Page /Parent 2 0 R /MediaBox [0 0 {width} 600] /Resources << /Font << {fonts} >> >> /Contents 4 0 R >>',
                   f'<< /Length {len(page_content)} >>\nstream\n'+page_content.decode()+'endstream',
                   '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>']
        if unmapped:
            objects.extend((
                ('<< /Type /Font /Subtype /Type0 /BaseFont /HomeLibreUnknownFixture /Encoding /Identity-H '
                 '/DescendantFonts [7 0 R] /ToUnicode 8 0 R >>'),
                ('<< /Type /Font /Subtype /CIDFontType2 /BaseFont /HomeLibreUnknownFixture /DW 600 '
                 '/CIDSystemInfo << /Registry (Adobe) /Ordering (Identity) /Supplement 0 >> /CIDToGIDMap /Identity >>'),
                f'<< /Length {len(cmap)} >>\nstream\n{cmap}endstream',
            ))
        data=b'%PDF-1.4\n'; offsets=[0]
        for i,obj in enumerate(objects,1): offsets.append(len(data));data+=f'{i} 0 obj\n{obj}\nendobj\n'.encode()
        start=len(data);data+=f'xref\n0 {len(objects)+1}\n0000000000 65535 f \n'.encode()
        data+=b''.join(f'{v:010} 00000 n \n'.encode() for v in offsets[1:])
        data+=f'trailer\n<< /Size {len(objects)+1} /Root 1 0 R >>\nstartxref\n{start}\n%%EOF\n'.encode()
        (root/filename).write_bytes(data)
    if a.case in ('word-selection','reader-lookup','book-appearance','reader-toolbar'):
        objects=['<< /Type /Catalog /Pages 2 0 R >>','<< /Type /Pages /Kids [3 0 R 5 0 R] /Count 2 >>']
        for n in range(2):
            objects.extend([f'<< /Type /Page /Parent 2 0 R /MediaBox [0 0 400 600] /Resources << /Font << /F1 7 0 R >> >> /Contents {4+n*2} 0 R >>',
                            f'<< /Length {len(content)} >>\nstream\n'+content.decode()+'endstream'])
        objects.append('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>')
        data=b'%PDF-1.4\n'; offsets=[0]
        for i,obj in enumerate(objects,1):
            offsets.append(len(data)); data+=f'{i} 0 obj\n{obj}\nendobj\n'.encode()
        start=len(data); data+=f'xref\n0 {len(objects)+1}\n0000000000 65535 f \n'.encode()
        data+=b''.join(f'{v:010} 00000 n \n'.encode() for v in offsets[1:])
        data+=f'trailer\n<< /Size {len(objects)+1} /Root 1 0 R >>\nstartxref\n{start}\n%%EOF\n'.encode()
        (root/'words.pdf').write_bytes(data)
    (root/'broken.fb2').write_text('<FictionBook><body><p>broken</body>',encoding='utf-8')
    (root/'internal-dtd.fb2').write_text('<!DOCTYPE FictionBook [<!ENTITY value "external">]><FictionBook><body><p>&value;</p></body></FictionBook>',encoding='utf-8')
    (root/'empty.txt').write_bytes(b'\xef\xbb\xbf')
    (root/'cancel-large.txt').write_text('Отмена большой книги. '*60000,encoding='utf-8')
    (root/'broken.pdf').write_bytes(b'not a PDF')
    (root/'emoji.txt').write_text('Тест 🌍 😀',encoding='utf-8')
    (root/'rtf-escapes.txt').write_bytes('A\\{}\t\r\nПривет 🌍 \u0080\u8000\uffff'.encode('utf-8'))
    (root/'nospace.txt').write_text('漢字'*10000+'БЕЗПРОБЕЛОВКОНЕЦ',encoding='utf-8')
    (root/'nospace-emoji.txt').write_text('🌍'*10000+'БЕЗПРОБЕЛОВКОНЕЦ',encoding='utf-8')
    (root/'literal.xhtml').write_text('<html><body><p><![CDATA[Литерал &nbsp; &mdash; &eacute;]]></p>'
                                    '<p>Разрыв&nbsp;строки &Eacute;t&eacute; d&eacute;j&agrave; &Alpha;&alpha;</p>'
                                    '</body></html>',encoding='utf-8')
    (root/'literal-dtd.xhtml').write_text('<html><body><p><![CDATA[<!DOCTYPE html> обычный текст]]></p></body></html>',encoding='utf-8')
    (root/'encoding-attribute.xhtml').write_text('<html><body><p encoding="windows-1251">Русский текст с эмодзи 🌍</p></body></html>',encoding='utf-8')
    (root/'unmarked.fb2').write_text('<FictionBook><body><section><p>ВСТРЕЧА С КАРОЛИНКОЙ</p><p>Обычная фраза</p><p>НЕ КРИЧИТЕ!</p><poem><stanza><v>ЗАГЛАВНАЯ СТРОКА СТИХА</v></stanza></poem><p>'+('ПРОЗА '*30)+'</p></section></body></FictionBook>',encoding='utf-8')
    (root/'initial-marks.fb2').write_text('<FictionBook><body><section><p>E\u0301cole accent.</p><p>И\u0306 в начале абзаца.</p><p>A\u0308\u0301 multiple marks.</p><p>Simple ordinary letter.</p></section></body></FictionBook>',encoding='utf-8')
    (root/'named-style.fb2').write_text('<FictionBook><body><section><p>До <style name="accent">важные слова ё</style> после.</p><p>Слово<style name="space"> </style>другое.</p></section></body></FictionBook>',encoding='utf-8')
    (root/'css-style.xhtml').write_text('<html><head><style>CSS must stay hidden</style><script>SCRIPT must stay hidden</script></head><body><p>Visible prose.</p></body></html>',encoding='utf-8')
    (root/'colors.fb2').write_text('<FictionBook><body><title><p>Цвет заголовка</p></title><section><subtitle>Цвет подзаголовка</subtitle><p>Обычный текст без цветных цитат и картинок.</p></section></body></FictionBook>',encoding='utf-8')
    (root/'hierarchy.fb2').write_text('<FictionBook><body><section><title><p>Main heading</p></title><p>Body paragraph.</p><section><title><p>Sub heading</p></title><p>Nested paragraph.</p></section><table><tr><td>Alpha</td><td>Beta</td></tr></table></section></body></FictionBook>',encoding='utf-8')
    hierarchy='<h1>Main heading</h1><p>Body paragraph.</p><h2>Sub heading</h2><p>Nested paragraph.</p><table><tr><td>Alpha</td><td>Beta</td></tr></table>'
    (root/'hierarchy.xhtml').write_text('<html><body>'+hierarchy+'</body></html>',encoding='utf-8')
    (root/'hierarchy-fallback.html').write_text('<html><body><br>'+hierarchy+'</body></html>',encoding='utf-8')
    with zipfile.ZipFile(root/'hierarchy.docx','w') as z:
        z.writestr('word/document.xml','<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body><w:p><w:pPr><w:pStyle w:val="Heading1"/></w:pPr><w:r><w:t>Main heading</w:t></w:r></w:p><w:p><w:r><w:t>Body paragraph.</w:t></w:r></w:p><w:p><w:pPr><w:pStyle w:val="Heading2"/></w:pPr><w:r><w:t>Sub heading</w:t></w:r></w:p><w:p><w:r><w:t>Nested paragraph.</w:t></w:r></w:p></w:body></w:document>')
    with zipfile.ZipFile(root/'hierarchy.odt','w') as z:
        z.writestr('content.xml','<office:document-content xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0"><office:body><office:text><text:h text:outline-level="1">Main heading</text:h><text:p>Body paragraph.</text:p><text:h text:outline-level="2">Sub heading</text:h><text:p>Nested paragraph.</text:p></office:text></office:body></office:document-content>')
    with zipfile.ZipFile(root/'hierarchy.epub','w') as z:
        z.writestr('META-INF/container.xml','<container><rootfiles><rootfile full-path="OPS/book.opf"/></rootfiles></container>')
        z.writestr('OPS/book.opf','<package><manifest><item id="main" href="main.xhtml"/></manifest><spine><itemref idref="main"/></spine></package>')
        z.writestr('OPS/main.xhtml','<html><body>'+hierarchy+'</body></html>')
    if a.case in ('word-selection','reader-lookup','book-appearance','reader-toolbar'):
        word_paragraph='Привет café 😀 отдельное слово.'
        (root/'words.txt').write_text(('\n'+word_paragraph)*120,encoding='utf-8')
        word_body=''.join('<p>'+word_paragraph+'</p>' for _ in range(120))
        if a.case in ('book-appearance','reader-toolbar'):
            word_body='<title><p>Навстречу новым берегам</p></title>'+''.join(
                '<p>Привет, незнакомый мир. Утренний свет проникал сквозь высокие окна библиотеки и ложился на раскрытые книги. '
                'За окном шумели деревья, а здесь каждая страница обещала новую историю. '
                'Он провёл рукой по корешку, нашёл закладку и продолжил читать.</p>' for _ in range(120))
        (root/'words.fb2').write_text('<FictionBook><body><section>'+word_body+'</section></body></FictionBook>',encoding='utf-8')
        with zipfile.ZipFile(root/'words.epub','w',zipfile.ZIP_DEFLATED) as z:
            z.writestr('META-INF/container.xml','<container><rootfiles><rootfile full-path="OPS/book.opf"/></rootfiles></container>')
            z.writestr('OPS/book.opf','<package><manifest><item id="main" href="main.xhtml"/></manifest><spine><itemref idref="main"/></spine></package>')
            z.writestr('OPS/main.xhtml','<html><body>'+word_body+'</body></html>')
    if a.case=='reader-toolbar':
        with zipfile.ZipFile(root/'opening-cover.epub','w',zipfile.ZIP_DEFLATED) as z:
            z.writestr('META-INF/container.xml','<container><rootfiles><rootfile full-path="book.opf"/></rootfiles></container>')
            z.writestr('book.opf','<package><manifest><item id="open" href="open.xhtml"/>'
                       '<item id="cover" href="cover.png" media-type="image/png" properties="cover-image"/>'
                       '</manifest><spine><itemref idref="open"/></spine></package>')
            z.writestr('cover.png',png)
            z.writestr('open.xhtml','<html><body><div><img src="cover.png"/></div><h1>Opening chapter</h1>'
                       +paragraphs+'</body></html>')
    if a.case=='text-selection':
        assert a.selection_fixtures and a.selection_fixtures.is_dir()
        for source,target in [('reader-dome.fb2','selection-real.fb2'),('reader-quixote.epub','selection-real.epub'),('reader-story.txt','selection-real.txt')]:
            shutil.copy2(a.selection_fixtures/source,root/target)
        (root/'selection-unicode.txt').write_text('Кириллица, العربية, עברית, Ελληνικά, 漢字 и 😀 emoji.\n'+('Following ordinary paragraph. '*80),encoding='utf-8')
    if a.case=='real-epub':
        assert a.epub_fixtures and a.epub_fixtures.is_dir()
        fixtures=sorted(a.epub_fixtures.glob('*.epub'));assert len(fixtures)==5
        for fixture in fixtures:shutil.copy2(fixture,root/('real-epub-'+fixture.name))
    if a.feedback_pdf:
        assert a.feedback_pdf.is_file() and a.feedback_pdf.suffix.lower()=='.pdf'
        shutil.copy2(a.feedback_pdf,root/'feedback-sky.pdf')
    if a.pdf_repair_fixture:
        shutil.copy2(a.pdf_repair_fixture,root/'mixed-encoding.pdf')
        shutil.copytree(runtime/'tools/python',root/'tools/python')
        for name in ('pdf_legacy_encoding.py','pdf_font_encoding.py','pdf_truetype_mapping.py','fixed_layout.py','pdf-runtime/pypdf.whl'):
            destination=root/'tools/bookconvert'/name
            destination.parent.mkdir(parents=True,exist_ok=True)
            shutil.copy2(runtime/'tools/bookconvert'/name,destination)
    if a.case=='doc-reader':
        assert a.doc_fixtures and a.doc_fixtures.is_dir()
        shutil.copy2(a.doc_fixtures/'under-dome.doc',root/'doc-fixture.doc')
        shutil.copy2(a.doc_fixtures/'palynovy-expected.txt',root/'doc-expected.txt')
        shutil.copy2(a.doc_fixtures/'styled-fixture.doc',root/'styled-fixture.doc')
    if a.formatting_book:
        assert a.formatting_book.is_file() and a.formatting_book.suffix.lower()=='.fb2'
        shutil.copy2(a.formatting_book,root/'formatting-real.fb2')
    before={f.name:hashlib.sha256(f.read_bytes()).hexdigest() for f in root.iterdir() if f.suffix in ('.fb2','.epub','.xhtml','.txt','.rtf','.doc','.docx','.odt','.pdf')}
    startup=subprocess.STARTUPINFO();startup.dwFlags|=subprocess.STARTF_USESHOWWINDOW;startup.wShowWindow=0
    # Keep flushed native phase timings available while a long stress run is
    # still running. All completion, pixel, resource and source-hash gates below
    # continue to consume the complete output after the process has exited.
    native_output=root/'reader-native-output.log'
    print('NATIVE_OUTPUT',native_output,flush=True)
    arguments=[str(root/exe.name)]
    if a.case:
        arguments.append(a.case)
    if a.case=='scan-navigation':
        arguments.append(extension)
    if a.case=='legacy-scan-fb2':
        arguments.append('legacy-scan.fb2')
    try:
        with native_output.open('wb') as output_file:
            r=subprocess.run(arguments,cwd=root,stdout=output_file,stderr=subprocess.STDOUT,
                             timeout=a.timeout,startupinfo=startup)
        r.stdout=native_output.read_text(encoding='mbcs',errors='replace')
    except subprocess.TimeoutExpired as error:
        print(native_output.read_text(encoding='mbcs',errors='replace'),flush=True)
        raise
    print(r.stdout,flush=True)
    assert r.returncode==0 and 'PASS experimental built-in reader native regressions' in r.stdout
    if a.case=='djvu-navigation':
        assert 'PASS rapid DjVu page turns reach the requested page in both directions' in r.stdout
    if a.case=='scan-navigation':
        assert f'PASS rapid {scan_extensions[extension]} page turns reach the requested page in both directions' in r.stdout
    if a.pdf_repair_fixture:
        assert 'PASS native PDF applies both encoding repairs and preserves the source' in r.stdout
    if a.case=='jpeg-rtf':
        assert 'PASS failed RTF input restores native language options' in r.stdout
        assert r.stdout.count('PASS bounded picture reflow and font resize without whole-book import:')==(3 if a.jpeg_book else 2), 'Stale binary omitted illustrated interaction regressions'
        from PIL import Image
        assert 'PASS bounded compressed JPEG books preserve all native pictures' in r.stdout
        if a.jpeg_book:
            assert 'source bytes cases=3' in r.stdout
            assert hashlib.sha256(a.jpeg_book.resolve(strict=True).read_bytes()).hexdigest()==original
        for kind in ('jpeg','png'):
            for theme in (0,4):
                with Image.open(root/(kind+'-render-'+str(theme)+'.bmp')) as picture:
                    colours=picture.convert('RGB').getcolors(picture.width*picture.height)
                    green=sum(n for n,(red,g,b) in colours if g>100 and red<80 and b<100)
                    red=sum(n for n,(red,g,b) in colours if red>140 and g<90 and b<100)
                    assert green>500 and red>500,('Native image pixels missing',kind,theme,green,red)
                    if a.review_output:
                        a.review_output.mkdir(parents=True,exist_ok=True)
                        picture.save(a.review_output/(kind+'-render-'+str(theme)+'.png'))
        print('PASS JPEG and alpha-PNG colours rendered from FB2 and EPUB in light and dark themes',flush=True)
    if a.case=='chapter-pages':
        assert 'PASS independently configurable chapter and subchapter page breaks' in r.stdout
        assert 'PASS normal and expanded covers are centered' in r.stdout
        assert 'PASS normal and expanded EPUB covers are centered' in r.stdout
    if a.case=='optional-fonts':
        assert 'PASS embedded font metadata survives missing/changed sidecar' in r.stdout
        assert 'PASS optional fonts require explicit download' in r.stdout,'Stale binary omitted optional-font gates'
    if a.case=='feedback16-reader':
        assert 'PASS direct FB2 mouse selection' in r.stdout and 'PASS PDF raster cache isolation' in r.stdout and (not a.feedback_pdf or 'PASS async PDF responsive UI' in r.stdout), 'Stale binary omitted feedback16 regressions'
    if a.case=='feedback19-reader':
        for marker in ('PASS 1000 indexed annotation page queries', 'PASS ranged notes preserve legacy v1', 'PASS feedback19 reader breadcrumb', 'PASS feedback19 toolbar and manager', 'PASS feedback19 visible quote', 'PASS feedback19 page bookmarks'):
            assert marker in r.stdout, f'Stale binary omitted {marker}'
    if a.case=='reader-note-ui':
        assert 'PASS note dialog input' in r.stdout, 'Stale binary omitted notes GUI tests'
        assert 'PASS direct FB2 mouse selection' in r.stdout, 'Stale binary omitted direct text selection regression'
    if a.case=='epub-styles':
        assert 'PASS EPUB linked/embedded/inline CSS cascade' in r.stdout, 'Stale binary omitted EPUB style checks'
    if a.case in ('reader-additions','oct11-reader'):
        assert 'PASS Unicode notes durable atomic backup' in r.stdout, 'Stale binary did not run new notes/navigation regression'
        assert 'PASS chapter header mouse arrow and F4' in r.stdout, 'Stale binary omitted unified contents control'
        assert 'PASS chapter ticks are painted, optional and independent' in r.stdout, 'Stale binary omitted progress options'
    if a.case=='multilingual-fonts':
        assert 'PASS four bundled reading choices, 21 language samples, native glyphs' in r.stdout
    if a.case=='word-selection':
        assert 'PASS double-click respects selection switch margins ordinary dragging and unchanged sources' in r.stdout
        for name in ('words.fb2','words.epub','words.txt','words.pdf'):
            assert 'PASS double-click selects exact visible Unicode word and copies it in both layouts and themes: '+name in r.stdout
    if a.case in ('book-appearance','reader-toolbar'):
        if a.case=='book-appearance': assert 'PASS book front edges remain straight' in r.stdout
        elif a.toolbar_preview: assert 'PASS interactive toolbar preview' in r.stdout
        else: assert 'PASS words.pdf all toolbar commands fit' in r.stdout
        assert r.stdout.count('PASS ') >= (2 if a.toolbar_preview else 7 if a.case=='book-appearance' else 5), r.stdout
        if a.review_output:
            a.review_output.mkdir(parents=True, exist_ok=True)
            from PIL import Image
            for picture in root.glob(('book-appearance-' if a.case=='book-appearance' else 'reader-toolbar-')+'*.bmp'):
                with Image.open(picture) as image:
                    image.save(a.review_output/(picture.stem+'.png'))
    if a.case=='reader-lookup':
        for marker in ('PASS lookup keeps Unicode', 'PASS context lookup has separate dictionary', 'PASS configured dictionary survives reopening'):
            assert marker in r.stdout, 'Stale binary omitted lookup checks'
    if a.case=='text-selection':
        assert 'PASS real FB2 EPUB TXT and emoji quotes' in r.stdout, 'Stale binary omitted actual selection checks'
    if a.case=='illustrated-selection':
        assert 'PASS illustrated mouse selection matches painted text' in r.stdout, 'Stale binary omitted illustrated selection checks'
        if a.illustrated_book:
            assert 'PASS actual Anthropoesthetics paragraph mouse selection' in r.stdout, 'Actual reported book was not checked'
    if a.case=='selection-geometry':
        assert 'PASS failed reader loads close cleanly' in r.stdout and 'PASS text selection matches visible continued' in r.stdout, 'Stale binary omitted selection geometry/error cleanup checks'
    if a.case=='doc-reader':
        assert 'PASS bundled DOC reads exact Unicode body without Office' in r.stdout, 'Stale binary omitted direct DOC checks'
    if a.case=='selection-contrast':
        assert 'PASS PDF selection contrast images' in r.stdout, 'Stale binary omitted selection contrast check'
        from PIL import Image
        from statistics import median
        def luminance(rgb):
            channels=[v/255 for v in rgb]
            return sum(w*(v/12.92 if v<=0.04045 else ((v+0.055)/1.055)**2.4) for w,v in zip((0.2126,0.7152,0.0722),channels))
        for theme,alpha in ((0,72),(4,56)):
            image_before=Image.open(root/f'selection-contrast-{theme}-before.bmp').convert('RGB')
            image_after=Image.open(root/f'selection-contrast-{theme}-after.bmp').convert('RGB')
            assert image_before.size==image_after.size
            ink=[];paper=[];changed=0
            for original,selected in zip(image_before.getdata(),image_after.getdata()):
                if original==selected:continue
                changed+=1
                expected=[(v*(255-alpha)+t*alpha)/255 for v,t in zip(original,(75,135,210))]
                assert all(abs(actual-wanted)<=2 for actual,wanted in zip(selected,expected)), ('Nonlinear/inverted selection pixel',theme,original,selected)
                if (theme==0 and max(original)<70) or (theme==4 and min(original)>170):ink.append(luminance(selected))
                if (theme==0 and min(original)>245) or (theme==4 and max(original)<45):paper.append(luminance(selected))
            assert changed>500 and len(ink)>50 and len(paper)>200,(theme,'Selection or text invisible',changed,len(ink),len(paper))
            light,dark=sorted((median(ink),median(paper)),reverse=True)
            contrast=(light+0.05)/(dark+0.05)
            assert contrast>=4.5,(theme,'Selected text has insufficient contrast',contrast)
            print(f'PASS PDF selected text remains readable in theme {theme}: contrast {contrast:.2f}, uniform translucent overlay',flush=True)
    if a.case=='oct11-reader':
        assert 'PASS cover, semantic formatting' in r.stdout, 'The rebuilt test does not include the new scenario'
        from PIL import Image
        for name in ('oct12-heading-colors.bmp','oct12-heading-colors-app-theme.bmp'):
            im=Image.open(root/name).convert('RGB')
            purple=sum(n for n,(r,g,b) in im.getcolors(im.width*im.height) if r>g+35 and b>g+35)
            blue=sum(n for n,(r,g,b) in im.getcolors(im.width*im.height) if b>r+35 and b>g+35)
            assert purple>100 and blue>100,(name,'rendered heading colors missing',purple,blue)
        print('PASS chosen heading/subtitle colors reach rendered page before and after app-theme change',flush=True)

    if a.case=='oct10-reader':
        from PIL import Image, ImageChops
        before_image=Image.open(root/'oct10-pdf-before.bmp').convert('RGB')
        after_image=Image.open(root/'oct10-pdf-highlight.bmp').convert('RGB')
        marked=ImageChops.difference(before_image,after_image).getbbox()
        assert marked and marked[3]<after_image.height*0.35, 'PDF highlight moved away from the text near the top of the fixture'
        print('PASS PDF highlight pixels overlap the text region, not the mirrored page bottom',flush=True)
    assert before=={name:hashlib.sha256((root/name).read_bytes()).hexdigest() for name in before}
    print('PASS isolated reader sources unchanged; no OPDS or personal database used',flush=True)
finally:
    if a.keep: print('RETAINED',root,flush=True)
    else:
        # Windows can briefly retain an image section after process exit. Retry
        # only this run's newly created, guarded private profile; never old runs.
        for attempt in range(5):
            try:
                shutil.rmtree(root)
                break
            except PermissionError:
                if attempt == 4: raise
                time.sleep(0.25 * (attempt + 1))
