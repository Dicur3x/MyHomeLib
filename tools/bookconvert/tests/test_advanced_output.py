from base64 import b64decode, b64encode
from contextlib import closing
import os
from pathlib import Path
import re
import struct
import sys
import tempfile
import types
import unittest
from unittest.mock import patch
from urllib.error import HTTPError
from urllib.request import urlopen
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import advanced_output
import convert_book as conversion
import epub_kfx_output
import epub_pdf_output
from test_text_inputs import docx


FB2 = '''<?xml version="1.0" encoding="utf-8"?>
<f:FictionBook xmlns:f="http://www.gribuser.ru/xml/fictionbook/2.0" xmlns:l="http://www.w3.org/1999/xlink">
<f:description><f:title-info><f:genre>sf</f:genre>
<f:author><f:first-name>Anna</f:first-name><f:last-name>Fixture</f:last-name></f:author>
<f:book-title>Export fixture</f:book-title><f:lang>en</f:lang></f:title-info>
<f:document-info><f:author><f:nickname>HomeLibre</f:nickname></f:author>
<f:id>27bcc9a4-52de-4bac-bad3-555e3cfd0d2c</f:id><f:version>1</f:version></f:document-info></f:description>
<f:body><f:section id="chapter"><f:title><f:p>First chapter</f:p></f:title>
<f:p>Text before the illustration. <f:a l:href="#note" type="note">1</f:a></f:p>
<f:table><f:tr><f:td>Test table</f:td></f:tr></f:table>
<f:image l:href="#pixel"/><f:p>Text after the illustration.</f:p></f:section></f:body>
<f:body name="notes"><f:section id="note"><f:p>Note body.</f:p></f:section></f:body>
<f:binary id="pixel" content-type="image/png">{image}</f:binary></f:FictionBook>'''
PNG = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+ip1sAAAAASUVORK5CYII='


def rich_epub(path):
    package = f'''<package xmlns="{conversion.OP}" xmlns:dc="{conversion.DC}" version="3.0">
      <metadata><dc:title>Reader fixture</dc:title><dc:creator>Sample Author</dc:creator></metadata>
      <manifest>
        <item id="first" href="one.xhtml" media-type="application/xhtml+xml"/>
        <item id="second" href="two.xhtml" media-type="application/xhtml+xml"/>
        <item id="notes" href="appendix/notes.xhtml" media-type="application/xhtml+xml"/>
        <item id="image" href="pixel.png" media-type="image/png"/>
        <item id="unsafe" href="unsafe.svg" media-type="image/svg+xml"/>
      </manifest>
      <spine><itemref idref="first"/><itemref idref="second"/></spine></package>'''
    chapters = {
        'one.xhtml': '''<h2>First chapter</h2>
          <p><strong>Bold</strong> and <em>italic</em>. &lt;literal&gt; *star* &amp;copy;</p>
          <p><a href="two.xhtml#next">Go to chapter two</a> <a epub:type="noteref" href="appendix/notes.xhtml#n1">1</a></p>
          <table><tr><th>Header A</th><th>Header B</th></tr><tr><td>Cell A</td><td>Cell B</td></tr></table>
          <ol start="3"><li>List item</li></ol><p>---</p>
          <p><img src="pixel.png" alt="First image"/></p>
          <p><svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 8 8"><title>Chart</title><rect width="8" height="8" fill="#369"/></svg>After chart.</p>
          <p><img src="unsafe.svg" alt="Blocked diagram"/><img src="https://example.invalid/a.png" alt="Outside image"/></p>
          <video poster="pixel.png"><source src="clip.mp4"/><p>Description of the clip.</p></video>
          <script>Unsafe source script</script>''',
        'two.xhtml': '''<h2 id="next">Second chapter</h2>
          <p><img src="pixel.png" alt="Same image"/> <a href="https://example.invalid/a(b)">Public link</a></p>''',
        'appendix/notes.xhtml': '''<aside id="n1"><p>Note body with its own image.</p>
          <p><img src="../pixel.png" alt="Note image"/></p></aside>''',
    }
    with zipfile.ZipFile(path, 'x') as archive:
        archive.writestr('mimetype', 'application/epub+zip')
        archive.writestr('META-INF/container.xml', '<container><rootfiles><rootfile full-path="OPS/book.opf"/></rootfiles></container>')
        archive.writestr('OPS/book.opf', package)
        for name, body in chapters.items():
            archive.writestr('OPS/' + name, f'<html xmlns="{conversion.XH}" xmlns:epub="{conversion.EP}"><body>{body}</body></html>')
        archive.writestr('OPS/pixel.png', b64decode(PNG))
        archive.writestr('OPS/unsafe.svg', '<svg xmlns="http://www.w3.org/2000/svg"><script>bad</script></svg>')


class AdvancedOutputTest(unittest.TestCase):
    def test_existing_epub_fills_gaps_in_private_conversion_only(self):
        source = self.work / 'book.epub'
        fixture = self.work / 'fixture.epub'
        conversion.convert_book(self.source, fixture)
        with zipfile.ZipFile(fixture) as original, zipfile.ZipFile(source, 'x') as archive:
            for entry in original.infolist():
                data = original.read(entry)
                if entry.filename == 'OEBPS/package.opf':
                    package = conversion.xml(data)
                    info = conversion.first(package, 'metadata')
                    conversion.first(info, 'language').text = 'und'
                    data = conversion.serialized(package)
                archive.writestr(entry, data)
        original = source.read_bytes()
        catalogue = dict(title='Catalogue title', author='Catalogue author', language='ru')

        copy = self.work / 'copy.epub'
        conversion.convert_book(source, copy, **catalogue)
        self.assertEqual(copy.read_bytes(), original)
        for profile in ('epub2', 'epub3', 'md'):
            with self.subTest(profile=profile):
                output = self.work / (profile + advanced_output.OUTPUT_SUFFIXES[profile])
                conversion.convert_book(source, output, output_profile=profile,
                                        catalogue_metadata=True, **catalogue)
                if profile == 'md':
                    front = output.read_text('utf-8').split('---\n', 2)[1]
                    for line in ('title: "Export fixture"', 'author: "Anna Fixture"', 'language: "ru"', 'genres: ["sf"]'):
                        self.assertIn(line, front.splitlines())
                    continue
                with closing(conversion.EpubArchive(output)) as epub:
                    _, info, *_ = conversion.epub_reading_order(epub, set())
                    self.assertEqual(conversion.plain(conversion.first(info, 'title')), 'Export fixture')
                    self.assertEqual(conversion.read_epub_people(info)[0], ['Anna Fixture'])
                    self.assertEqual(conversion.plain(conversion.first(info, 'language')), 'ru')
        self.assertEqual(source.read_bytes(), original)

    def test_catalogue_fields_fill_individual_gaps_in_epub_and_fb2(self):
        source = self.work / 'rich-source.epub'
        conversion.convert_book(self.source, source)
        with zipfile.ZipFile(source) as archive:
            entries = {name: archive.read(name) for name in archive.namelist()}
        opf_path = 'OEBPS/package.opf'
        package = conversion.xml(entries[opf_path])
        metadata = conversion.first(package, 'metadata')
        metadata.remove(next(node for node in metadata if node.get('property') == conversion.FB2_DESCRIPTION_METADATA))
        metadata.append(conversion.element(conversion.DC, 'publisher', 'Source publisher'))
        conversion.write_epub_series(metadata, [{'title': 'Source series'}])
        with zipfile.ZipFile(source, 'w') as archive:
            for name, data in entries.items():
                archive.writestr(name, conversion.serialized(package) if name == opf_path else data)
        original = source.read_bytes()
        card = {'description': 'Catalogue description', 'publisher': 'Catalogue publisher', 'city': 'Catalogue city',
                'year': '2024', 'isbn': '9781234567897', 'keywords': 'Catalogue keywords',
                'translators': ['First translator', 'Second translator'],
                'genres': [{'code': 'detective', 'name': 'Catalogue genre'}],
                'series': [{'title': 'Source series', 'number': 4}, {'title': 'Other series', 'number': 8}],
                'publisher_series': [{'title': 'Publisher series', 'number': 2}]}
        filled = self.work / 'filled.epub'
        conversion.convert_book(source, filled, catalogue_metadata=True, catalogue_data=card)
        with closing(conversion.EpubArchive(filled)) as archive:
            _, info, *_ = conversion.epub_reading_order(archive, set())
            self.assertEqual(conversion.plain(conversion.first(info, 'publisher')), 'Source publisher')
            self.assertEqual(conversion.plain(conversion.first(info, 'subject')), 'sf')
            self.assertEqual(conversion.plain(conversion.first(info, 'description')), card['description'])
            self.assertEqual(conversion.read_epub_people(info)[1], card['translators'])
            self.assertEqual(conversion.read_epub_series(info)[0]['number'], '4')
            self.assertEqual(len(conversion.read_epub_series(info)), 1)
            self.assertEqual(conversion.read_epub_series(info, publisher=True)[0]['number'], '2')
            self.assertEqual(list(conversion.epub_isbn_identifiers(info)), [card['isbn']])
        fb2 = self.work / 'filled.fb2'
        conversion.convert_book(source, fb2, catalogue_metadata=True, catalogue_data=card)
        description = conversion.first(conversion.xml(fb2.read_bytes()), 'description')
        title_info = conversion.first(description, 'title-info')
        edition = conversion.first(description, 'publish-info')
        self.assertEqual(conversion.plain(conversion.first(title_info, 'keywords')), card['keywords'])
        self.assertEqual(conversion.plain(conversion.first(edition, 'city')), card['city'])
        self.assertEqual(conversion.plain(conversion.first(edition, 'year')), card['year'])
        self.assertEqual(conversion.fb2_series_values(edition), [{'title': 'Publisher series', 'number': '2'}])
        rejected = self.work / 'disabled.epub'
        conversion.convert_book(source, rejected, catalogue_data=card)
        self.assertEqual(rejected.read_bytes(), original)
        self.assertEqual(source.read_bytes(), original)

    def test_new_epub_prioritizes_embedded_html_metadata_over_catalogue(self):
        source = self.work / 'document.html'
        source.write_text('<html><head><title>document</title><meta name="author" content="File author">'
                          '</head><body><p>Real text.</p></body></html>', encoding='utf-8')
        output = self.work / 'document.epub'
        conversion.convert_book(source, output, catalogue_metadata=True, title='Catalogue title',
                                author='Catalogue author', language='ru')
        with zipfile.ZipFile(output) as epub:
            info = conversion.first(conversion.xml(epub.read('OEBPS/package.opf')), 'metadata')
            self.assertEqual(conversion.plain(conversion.first(info, 'title')), 'document')
            self.assertEqual(conversion.read_epub_people(info)[0], ['File author'])
            self.assertEqual(conversion.plain(conversion.first(info, 'language')), 'ru')

    def test_html_writer_input_keeps_foreign_namespaces_and_expands_empty_blocks(self):
        source,output=self.work/'prefixed.epub',self.work/'html-input.epub'
        rich_epub(source)
        with zipfile.ZipFile(source) as z:entries={name:z.read(name) for name in z.namelist()}
        chapter=('<html:html xmlns:html="'+conversion.XH+'" xmlns:s="http://www.w3.org/2000/svg" '
                 'xmlns:l="'+conversion.XL+'" xmlns:m="http://www.w3.org/1998/Math/MathML">'
                 '<html:head><html:title>Title</html:title></html:head><html:body>'+
                 '<html:p/>'*450+'<html:p>Start <html:strong/><html:br/>End.</html:p>'
                 '<s:svg><s:image l:href="pixel.png"/></s:svg><m:math><m:mi>x</m:mi></m:math>'
                 '</html:body></html:html>').encode()
        entries['OPS/one.xhtml']=chapter
        with zipfile.ZipFile(source,'w') as z:
            for name,data in entries.items():z.writestr(name,data)
        original=source.read_bytes()
        conversion.prepare_html_writer_epub(source,output)
        with zipfile.ZipFile(output) as z:
            data=z.read('OPS/one.xhtml');root=conversion.xhtml(data)
            self.assertEqual(sum(n.tag=='{'+conversion.XH+'}p' for n in root.iter()),451)
            self.assertNotIn(b'html:html',data)
            self.assertNotIn(b'<p />',data)
            self.assertIn(b'<p></p>',data)
            self.assertEqual(data.count(b'<br />'),1)
            self.assertNotIn(b'</br>',data)
            # HTML writers replace the root. Foreign QName bindings must remain
            # valid on the retained SVG/MathML subtrees after that replacement.
            replaced=re.sub(rb'<html\b[^>]*>',b'<html xmlns="'+conversion.XH.encode()+b'">',data,count=1)
            tree=conversion.xml(replaced)
            picture=next(n for n in tree.iter() if n.tag=='{http://www.w3.org/2000/svg}image')
            self.assertEqual(picture.get('{'+conversion.XL+'}href'),'pixel.png')
            self.assertTrue(any(n.tag=='{http://www.w3.org/1998/Math/MathML}mi' and n.text=='x' for n in tree.iter()))
            for name,content in entries.items():
                if name.endswith(('.png','.svg','.opf')):self.assertEqual(z.read(name),content)
        self.assertEqual(source.read_bytes(),original)

    def setUp(self):
        scratch = tempfile.TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        self.work = Path(scratch.name)
        self.tools = self.work / 'tools'
        self.source = self.work / 'source.fb2'
        self.original = FB2.format(image=PNG).encode()
        self.source.write_bytes(self.original)

    def test_only_selected_writer_is_requested(self):
        epub = self.work / 'source.epub'
        conversion.convert_book(self.source, epub)
        office = self.work / 'document.docx'
        docx(office)
        for source, profile, component in [(self.source, 'kepub', 'KoboExport'), (epub, 'kepub', 'KoboExport'),
                                           (epub, 'pdf', 'EpubPdfExport'), (office, 'kepub', 'KoboExport'),
                                           (office, 'pdf', 'EpubPdfExport'), (self.source, 'kfx', 'KfxExport'),
                                           (self.source, 'pdf', 'EpubPdfExport'), (self.source, 'md', 'FB2Export'),
                                           (epub, 'kfx', 'KfxExport'), (office, 'azw8', 'KfxExport')]:
            output = self.work / ('book' + advanced_output.OUTPUT_SUFFIXES[profile])
            with self.assertRaises(conversion.ComponentRequired) as failure:
                conversion.convert_book(source, output, output_profile=profile, tools_root=self.tools)
            self.assertEqual(failure.exception.component, component)
            self.assertFalse(output.exists())

    def test_fb2_epub_profiles_keep_publication_fields_and_content(self):
        source = self.work / 'edition.fb2'
        data = self.original.replace(b'</f:description>',
            b'<f:publish-info><f:publisher>Original Publisher</f:publisher><f:year>2002</f:year>'
            b'<f:isbn>5-699-01480-2</f:isbn></f:publish-info></f:description>')
        source.write_bytes(data)
        for version in (2, 3):
            with self.subTest(version=version):
                output = self.work / f'edition-{version}.epub'
                conversion.convert_book(source, output, output_profile=f'epub{version}', tools_root=self.tools)
                with zipfile.ZipFile(output) as archive:
                    package = conversion.xml(archive.read('OEBPS/package.opf'))
                    self.assertTrue(package.get('version').startswith(str(version)))
                    metadata = conversion.first(package, 'metadata')
                    self.assertEqual(conversion.plain(conversion.first(metadata, 'publisher')), 'Original Publisher')
                    self.assertEqual(conversion.plain(conversion.first(metadata, 'date')), '2002')
                    self.assertIn('urn:isbn:5-699-01480-2', [conversion.plain(n) for n in conversion.children(metadata, 'identifier')])
                    chapter = conversion.xhtml(archive.read('OEBPS/body-1.xhtml'))
                    self.assertEqual([conversion.plain(n) for n in chapter.iter('{' + conversion.XH + '}td')], ['Test table'])
                    self.assertTrue(any('#note' in n.get('href', '') for n in chapter.iter('{' + conversion.XH + '}a')))
                    self.assertTrue(any(archive.read(name) == b64decode(PNG) for name in archive.namelist() if name.endswith('.png')))
        self.assertEqual(source.read_bytes(), data)

    def test_epub_markdown_keeps_merged_tables_and_their_content(self):
        fixture = self.work / 'fixture.epub'
        rich_epub(fixture)
        source = self.work / 'complex-table.epub'
        table = '''<p><a href="#value">To the cell</a></p>
          <p>Before<em>. An italic sentence.</em> After <strong>Code: </strong>end.</p>
          <table onclick="danger()"><caption>Source caption</caption>
          <thead><tr><th colspan="2" scope="colgroup">Combined heading</th></tr></thead>
          <tbody><tr><th rowspan="2" scope="rowgroup">Combined row</th>
          <td id="value"><strong>Line one</strong><br/>H<sub>2</sub>O and x<sup>2</sup>
          <img src="pixel.png" alt="&quot;Diagram&quot;"/>
          <a epub:type="noteref" href="appendix/notes.xhtml#n1">1</a>
          <a href="two.xhtml#next">Next chapter</a><a href="javascript:void(0)">Unsafe URL</a>
          <script>danger()</script>&lt;script&gt; literal &amp; text
          <table><tr><td>Nested cell</td></tr></table></td></tr><tr><td>Second row</td></tr></tbody>
          <tfoot><tr><td colspan="2">Table footer</td></tr></tfoot></table>'''
        with zipfile.ZipFile(fixture) as original, zipfile.ZipFile(source, 'x') as book:
            for name in original.namelist():
                data = original.read(name)
                if name == 'OPS/one.xhtml':
                    data = f'<html xmlns="{conversion.XH}" xmlns:epub="{conversion.EP}"><body>{table}</body></html>'.encode()
                book.writestr(name, data)
        original_data = source.read_bytes()
        output = self.work / 'book.md'
        result = conversion.convert_book(source, output, output_profile='md', tools_root=self.tools)
        text = output.read_text(encoding='utf-8')
        import mistune
        rendered = mistune.create_markdown(escape=False, plugins=['table', 'footnotes'])(text)
        document = conversion.xml(('<document>' + rendered + '</document>').encode())
        outer = document.find('table')
        self.assertEqual(document.findtext('p/em'), '. An italic sentence.')
        self.assertEqual(document.findtext('p/strong'), 'Code: ')
        self.assertEqual(outer.findtext('caption'), 'Source caption')
        self.assertEqual(outer.find('thead/tr/th').attrib, {'colspan': '2', 'scope': 'colgroup'})
        self.assertEqual(outer.find('tbody/tr/th').attrib, {'rowspan': '2', 'scope': 'rowgroup'})
        self.assertEqual(outer.findtext('tfoot/tr/td'), 'Table footer')
        cell = outer.find('tbody/tr/td')
        self.assertEqual(cell.findtext('strong'), 'Line one')
        self.assertIsNotNone(cell.find('br'))
        self.assertEqual((cell.findtext('sub'), cell.findtext('sup')), ('2', '2'))
        self.assertEqual(cell.findtext('table/tr/td'), 'Nested cell')
        self.assertIn('[To the cell](#' + cell.get('id') + ')', text)
        self.assertEqual(cell.find('img').get('alt'), '"Diagram"')
        self.assertEqual(b64decode(cell.find('img').get('src').split(',', 1)[1]), b64decode(PNG))
        self.assertIsNotNone(document.find('.//a[@id="hl-note-1"]'))
        self.assertIn('Note body with its own image.', conversion.plain(document))
        self.assertEqual([link.text for link in cell.findall('a')], ['1', 'Next chapter'])
        self.assertEqual(cell.find('a').get('href'), '#hl-note-1')
        self.assertIn('<script> literal & text', conversion.plain(cell))
        self.assertNotIn('danger()', text)
        self.assertNotIn('javascript:', text)
        self.assertFalse(any('Объединённые ячейки' in warning for warning in result['warnings']))
        self.assertEqual(source.read_bytes(), original_data)

    def test_epub_to_markdown_keeps_structure_links_and_local_images(self):
        epub = self.work / 'independent.epub'
        rich_epub(epub)
        original = epub.read_bytes()
        output = self.work / 'book.md'
        result = conversion.convert_book(epub, output, output_profile='md', tools_root=self.tools)
        text = output.read_text(encoding='utf-8')
        self.assertTrue(text.startswith('# Reader fixture\n\nSample Author\n'))
        self.assertLess(text.index('## First chapter'), text.index('## Second chapter'))
        self.assertIn(r'**Bold** and *italic*. \<literal\> \*star\* \&copy;', text)
        self.assertIn('| Header A | Header B |', text)
        self.assertIn('| Cell A | Cell B |', text)
        self.assertIn('3. List item', text)
        self.assertIn(r'\---', text)
        link = re.search(r'\[Go to chapter two\]\(#(hl-chapter-[\d-]+)\)', text)
        self.assertIsNotNone(link)
        self.assertIn(f'<a id="{link[1]}"></a>\n\n## Second chapter', text)
        self.assertEqual(text.count('Note body with its own image.'), 1)
        self.assertIn('[^note-1]: Note body', text)
        self.assertIn('![Note image][hl-image-1]', text)
        self.assertIn('![Same image][hl-image-1]', text)
        self.assertEqual(text.count(PNG), 1)
        svg = re.search(r'data:image/svg\+xml;base64,([^>]+)', text)
        self.assertIsNotNone(svg)
        chart = conversion.xml(b64decode(svg[1]))
        self.assertEqual(conversion.tag(chart[1]), 'rect')
        self.assertIn('After chart.', text)
        self.assertIn('Blocked diagram', text)
        self.assertIn('Outside image', text)
        self.assertIn('![clip.mp4][hl-image-1]', text)
        self.assertIn('Description of the clip.', text)
        self.assertIn('Видео «clip.mp4» доступно в исходной книге.', text)
        self.assertIn('Видео EPUB не перенесено: «clip.mp4».', conversion.damaged_content_warnings(result['warnings']))
        self.assertNotIn('https://example.invalid/a.png', text)
        self.assertIn('[Public link](https://example.invalid/a%28b%29)', text)
        self.assertNotIn('Unsafe source script', text)
        self.assertTrue(any('шрифты' in item for item in result['warnings']))
        self.assertEqual(result['size'], output.stat().st_size)
        self.assertEqual(epub.read_bytes(), original)
        self.assertFalse(list(self.work.glob('homelibre-advanced-*')))

    def test_docx_to_markdown_uses_local_writer_and_image_choice(self):
        source = self.work / 'document.docx'
        docx(source)
        original = source.read_bytes()
        with zipfile.ZipFile(source) as office:
            image = b64encode(office.read('word/media/p.png')).decode('ascii')
        for quality in ('original', 'none'):
            with self.subTest(quality=quality):
                output = self.work / (quality + '.md')
                conversion.convert_book(source, output, output_profile='md', image_quality=quality, tools_root=self.tools)
                text = output.read_text(encoding='utf-8')
                for fragment in ('Глава один', '<td><p>Ячейка</p>', '[^note-1]: Точная сноска'):
                    self.assertIn(fragment, text)
                self.assertEqual(image in text, quality == 'original')
                self.assertEqual('data:image/' in text, quality == 'original')
        self.assertEqual(source.read_bytes(), original)

    def test_markdown_cancel_during_writing_leaves_no_copy(self):
        source = self.work / 'cancel.epub'
        rich_epub(source)
        output = self.work / 'cancel.md'
        writing = False

        def progress(stage, done, total):
            nonlocal writing
            if stage == 'advanced-writing':
                writing = True

        def check():
            if writing:
                raise InterruptedError('cancel')

        with self.assertRaises(InterruptedError):
            conversion.convert_book(source, output, output_profile='md', tools_root=self.tools,
                                    progress=progress, cancel_check=check)
        self.assertFalse(output.exists())
        self.assertFalse(list(self.work.glob('homelibre-advanced-*')))

    def test_missing_kfx_writer_and_existing_output_are_left_alone(self):
        epub = self.work / 'source.epub'
        conversion.convert_book(self.source, epub)
        output = self.work / 'copy.kfx'
        with self.assertRaises(conversion.ComponentRequired) as error:
            conversion.convert_book(epub, output, output_profile='kfx', tools_root=self.tools)
        self.assertEqual(error.exception.component, 'KfxExport')
        self.assertFalse(output.exists())
        output.write_bytes(b'keep this file')
        with self.assertRaises(conversion.ConversionError):
            conversion.convert_book(self.source, output, output_profile='kfx', tools_root=self.tools)
        self.assertEqual(output.read_bytes(), b'keep this file')

    def test_kindle_container_requires_bounded_descriptor_and_payload(self):
        descriptor = b'\xe0\x01\x00\xea'
        head = b'CONT\x02\x00' + struct.pack('<III', 22, 18, 4)
        for profile in ('kfx', 'azw8'):
            output = self.work / ('book.' + profile)
            output.write_bytes(head + descriptor + b'ENTY\x01\x00')
            advanced_output.validate_output(conversion, output, profile)
            for broken in (head[:16], head + descriptor, head + b'junkENTY',
                           head[:10] + struct.pack('<I', 0xffffffff) + head[14:] + descriptor + b'ENTY',
                           head + descriptor + b'junk'):
                with self.subTest(profile=profile, broken=broken):
                    output.write_bytes(broken)
                    with self.assertRaisesRegex(conversion.ConversionError, 'повреждённую книгу Kindle'):
                        advanced_output.validate_output(conversion, output, profile)

    def test_kfx_and_azw8_report_unmapped_publication_fields(self):
        source = self.work / 'edition.epub'
        conversion.convert_book(self.source, source)
        with zipfile.ZipFile(source) as archive:
            entries = {name: archive.read(name) for name in archive.namelist()}
        opf_path = 'OEBPS/package.opf'
        package = conversion.xml(entries[opf_path])
        metadata = conversion.first(package, 'metadata')
        for node in conversion.children(metadata, 'subject'):
            metadata.remove(node)
        writer = self.tools / 'kfx-export' / 'boko.exe'
        writer.parent.mkdir(parents=True)
        writer.touch()

        def write_container(_api, command, _work, _check):
            head = b'CONT\x02\x00' + struct.pack('<III', 22, 18, 4)
            Path(command[-1]).write_bytes(head + b'\xe0\x01\x00\xeaENTY')

        convert_kfx = epub_kfx_output.convert

        def convert_with_fixture_writer(api, source, output, writer, tools, warnings, check, _run_writer):
            return convert_kfx(api, source, output, writer, tools, warnings, check, write_container)

        isbn = '5-699-01480-2'
        for form in ('unlabelled', 'urn', 'scheme', 'onix'):
            with self.subTest(form=form):
                identifier = conversion.element(conversion.DC, 'identifier',
                                                'urn:isbn:' + isbn if form == 'urn' else isbn, id='edition-isbn')
                refinement = conversion.element(conversion.OP, 'meta', '02', refines='#edition-isbn',
                                                scheme='onix:codelist5', property='identifier-type')
                subject = conversion.element(conversion.DC, 'subject', 'Source topic')
                rights = conversion.element(conversion.DC, 'rights', 'Source rights')
                if form == 'scheme':
                    identifier.set(f'{{{conversion.OP}}}scheme', 'ISBN')
                nodes = [identifier]
                if form == 'onix':
                    nodes.extend((refinement, subject, rights))
                metadata.extend(nodes)
                with zipfile.ZipFile(source, 'w') as archive:
                    for name, data in entries.items():
                        archive.writestr(name, conversion.ET.tostring(package) if name == opf_path else data)
                original = source.read_bytes()
                for profile in ('kfx', 'azw8'):
                    with self.subTest(profile=profile), patch.object(epub_kfx_output, 'convert', convert_with_fixture_writer):
                        output = self.work / (form + '.' + profile)
                        result = conversion.convert_book(source, output, output_profile=profile, tools_root=self.tools)
                        notices = conversion.damaged_content_warnings(result['warnings'])
                        fields = 'ISBN, жанры и темы, сведения о правах' if form == 'onix' else 'ISBN'
                        expected = (f'{conversion.KFX_METADATA_LOSS} {profile.upper()} — {fields}. '
                                    'Чтобы сохранить эти сведения в файле, выберите EPUB для отправки через Send to Kindle.')
                        self.assertEqual(notices, [] if form == 'unlabelled' else [expected])
                self.assertEqual(source.read_bytes(), original)
                for node in nodes:
                    metadata.remove(node)

    def test_epub_pdf_server_only_serves_known_resources_with_private_prefix(self):
        epub = self.work / 'source.epub'
        conversion.convert_book(self.source, epub)
        viewer = self.work / 'viewer'
        viewer.mkdir()
        (viewer / 'vivliostyle.js').write_bytes(b'module.exports = {};')
        (viewer / 'private.txt').write_bytes(b'must not be served')
        with closing(conversion.EpubArchive(epub)) as archive:
            with epub_pdf_output.local_book(archive, viewer) as (origin, prefix):
                with urlopen(origin + prefix + 'viewer/host.js', timeout=2) as response:
                    self.assertIn(b'allowScripts: false', response.read())
                    self.assertIn('script-src ' + origin + prefix + 'viewer/',
                                  response.headers['Content-Security-Policy'])
                with urlopen(origin + prefix + 'book/META-INF/container.xml', timeout=2) as response:
                    self.assertIn("script-src 'none'", response.headers['Content-Security-Policy'])
                    self.assertEqual(response.read(), archive.read('META-INF/container.xml'))
                for path in ('/viewer/host.js', prefix + 'viewer/private.txt',
                             prefix + 'book/%2e%2e/viewer/host.js'):
                    with self.assertRaises(HTTPError) as error:
                        urlopen(origin + path, timeout=2)
                    self.assertEqual(error.exception.code, 404)
                    error.exception.close()

    def test_pdf_print_copy_removes_discretionary_hints_but_keeps_links_and_real_hyphens(self):
        source=self.work/'manual-hyphens.epub';rich_epub(source)
        with zipfile.ZipFile(source) as archive:entries={name:archive.read(name) for name in archive.namelist()}
        entries['OPS/one.xhtml']=entries['OPS/one.xhtml'].replace(b'</body>',
            '<p id="soft\u00adid">со&#000173;стояние <strong>мо&#xad;роз</strong> well-known</p>'
            '<a href="#soft\u00adid">Read\u00ading</a></body>'.encode())
        with zipfile.ZipFile(source,'w') as archive:
            for name,data in entries.items():archive.writestr(name,data)
        before=source.read_bytes()
        with closing(conversion.EpubArchive(source)) as archive:
            container=conversion.xml(archive.read('META-INF/container.xml'))
            package_path=next(n.get('full-path') for n in container.iter() if conversion.tag(n)=='rootfile')
            package=conversion.xml(archive.read(package_path))
            replacements=epub_pdf_output.printable_documents(conversion,archive,package_path,package)
            def cancelled():raise InterruptedError('cancelled before printing')
            with self.assertRaises(InterruptedError):
                epub_pdf_output.printable_documents(conversion,archive,package_path,package,cancelled)
        tree=conversion.xhtml(replacements['OPS/one.xhtml']);body=conversion.first(tree,'body')
        self.assertIn('состояние мороз well-known',''.join(body.itertext()))
        self.assertTrue(any(n.get('id')=='soft\u00adid' for n in body.iter()))
        self.assertTrue(any(n.get('href')=='#soft\u00adid' for n in body.iter()))
        self.assertIn('Reading',''.join(body.itertext()));self.assertEqual(source.read_bytes(),before)

    def test_epub_pdf_browser_scratch_is_removed_with_profile(self):
        work = self.work / 'render'
        work.mkdir()
        with patch.object(epub_pdf_output.subprocess, 'Popen') as popen:
            def launch(*_args, env, **_kwargs):
                scratch = Path(env['TEMP'])
                self.assertEqual(env['TMP'], str(scratch))
                self.assertEqual(scratch.parent, work.parent)
                self.assertNotEqual(scratch, work)
                (scratch / 'browser-file.tmp').write_bytes(b'private browser data')
                profile = Path(env['WEBVIEW2_USER_DATA_FOLDER'])
                self.assertEqual(profile.parent, scratch)
                profile.mkdir()
                process = popen.return_value
                process.poll.return_value = process.returncode = 0
                process.communicate.return_value = (None, b'')
                return process

            popen.side_effect = launch
            epub_pdf_output.render_pdf(conversion, self.work / 'renderer', work, 'url', 'prefix', lambda: None)
        self.assertFalse(list(self.work.glob('w2-*')))

    def test_large_pdf_can_finish_after_four_minutes_but_keeps_five_minute_limit(self):
        source=self.work/'large-deadline.epub';rich_epub(source)
        original=source.read_bytes();module=self.work/'pdf-module'
        (module/'runtime').mkdir(parents=True);(module/'viewer').mkdir()
        (module/'runtime/HomeLibEpubPdf.exe').touch()
        (module/'viewer/vivliostyle.js').write_text('// fixture',encoding='utf-8')
        class ReachedPrint(Exception):pass
        modules={'pypdf':types.SimpleNamespace(PdfReader=None,PdfWriter=None),
                 'pypdf.errors':types.SimpleNamespace(PyPdfError=ValueError),
                 'pypdf.xmp':types.SimpleNamespace(XmpInformation=None)}
        for seconds,expected in [(250,ReachedPrint),(301,conversion.ConversionError)]:
            with self.subTest(seconds=seconds):
                now=[0]
                def render(_api,_renderer,_work,_url,_allowed,checkpoint):
                    now[0]=seconds;checkpoint();raise ReachedPrint()
                output=self.work/('deadline-'+str(seconds)+'.pdf')
                with patch.dict(sys.modules,modules), \
                     patch.object(epub_pdf_output.time,'monotonic',side_effect=lambda:now[0]), \
                     patch.object(epub_pdf_output,'render_pdf',side_effect=render), \
                     self.assertRaises(expected):
                    epub_pdf_output.convert(conversion,source,output,module,None)
                self.assertEqual(source.read_bytes(),original)
                self.assertFalse(output.exists())

    @unittest.skipUnless(os.environ.get('HOMELIBRE_EPUB_PDF_TOOLS'), 'needs the packaged WebView2 writer and Runtime')
    def test_epub_pdf_preserves_text_and_leaves_no_runtime_profile(self):
        tools = Path(os.environ['HOMELIBRE_EPUB_PDF_TOOLS'])
        source_fb2 = self.work / 'annotated.fb2'
        source_fb2.write_bytes(self.original.replace(b'<f:lang>en</f:lang>',
            b'<f:annotation><f:p>Source annotation.</f:p></f:annotation><f:lang>en</f:lang>').replace(
            b'</f:description>', b'<f:publish-info><f:publisher>Original Publisher</f:publisher>'
            b'<f:year>2002</f:year><f:isbn>5-699-01480-2</f:isbn></f:publish-info></f:description>'))
        generated = self.work / 'generated.epub'
        conversion.convert_book(source_fb2, generated)
        epub = self.work / 'source.epub'
        # The source TOC must survive even when visible titles use plain paragraphs.
        with zipfile.ZipFile(generated) as source, zipfile.ZipFile(epub, 'x') as changed:
            for member in source.infolist():
                data = source.read(member)
                if member.filename == 'OEBPS/body-1.xhtml':
                    self.assertIn(b'<html:h2 ', data)
                    data = data.replace(b'<html:h2 ', b'<html:p ').replace(b'</html:h2>', b'</html:p>')
                changed.writestr(member, data)
        original = epub.read_bytes()
        # Exercise a temporary path long enough to reproduce WebView2 startup
        # failures when its scratch directory is nested under the browser profile.
        work = self.work / ('pdf-' + 'x' * max(0, 168 - len(str(self.work / 'pdf-'))))
        work.mkdir()
        output = work / 'book.pdf'
        with patch.dict(os.environ, {
            'WEBVIEW2_BROWSER_EXECUTABLE_FOLDER': str(self.work / 'missing-browser'),
            'WEBVIEW2_USER_DATA_FOLDER': str(self.work / 'outside-profile'),
        }):
            result = conversion.convert_book(epub, output, output_profile='pdf', tools_root=tools)
        from pypdf import PdfReader
        pdf = PdfReader(output)
        text = ' '.join(page.extract_text() for page in pdf.pages)
        self.assertIn('Text before the illustration.', text)
        self.assertIn('Test table', text)
        self.assertIn('Note body.', text)
        self.assertEqual(pdf.metadata.title, 'Export fixture')
        self.assertEqual(pdf.metadata.subject, 'Source annotation.')
        self.assertEqual(pdf.xmp_metadata.dc_publisher, ['Original Publisher'])
        self.assertEqual(pdf.xmp_metadata.dc_identifier, 'urn:isbn:5-699-01480-2')
        self.assertEqual([d.year for d in pdf.xmp_metadata.dc_date], [2002])
        bookmark = next(entry for entry in pdf.outline if entry.title == 'First chapter')
        self.assertIn('Text before the illustration.', pdf.pages[pdf.get_destination_page_number(bookmark)].extract_text())
        self.assertEqual(output.stat().st_size, result['size'])
        self.assertEqual(epub.read_bytes(), original)
        self.assertFalse((self.work / 'outside-profile').exists())
        self.assertEqual(list(work.iterdir()), [output])

    @unittest.skipUnless(os.environ.get('HOMELIBRE_ADVANCED_WRITERS'), 'needs pinned installed writers')
    def test_real_writers_preserve_content_and_use_separate_modules(self):
        tools = Path(os.environ['HOMELIBRE_ADVANCED_WRITERS'])
        for profile, suffix in advanced_output.OUTPUT_SUFFIXES.items():
            with self.subTest(profile=profile):
                output = self.work / (profile + suffix)
                result = conversion.convert_book(self.source, output, output_profile=profile, tools_root=tools)
                self.assertEqual(result['size'], output.stat().st_size)
        epub = self.work / 'epub3.epub'
        kobo = self.work / 'direct.kepub.epub'
        conversion.convert_book(epub, kobo, output_profile='kepub', tools_root=tools)
        with zipfile.ZipFile(epub) as before, zipfile.ZipFile(kobo) as after:
            for name in before.namelist():
                if name.endswith(('.css', '.png', '.jpg', '.svg', '.ttf')):
                    self.assertEqual(before.read(name), after.read(name), name)
            chapters = b' '.join(after.read(n) for n in after.namelist() if n.endswith('.xhtml'))
            for text in (b'koboSpan', b'Test table', b'Note body.', b'Text after the illustration.'):
                self.assertIn(text, chapters)
        stripped = self.work / 'stripped.epub'
        conversion.convert_book(self.source, stripped, output_profile='epub3', image_quality='none', tools_root=tools)
        with zipfile.ZipFile(stripped) as archive:
            chapters = b' '.join(archive.read(n) for n in archive.namelist() if n.endswith('.xhtml'))
            self.assertIn(b'Text after the illustration.', chapters)
            self.assertFalse(any(n.lower().endswith(('.png', '.jpg', '.jpeg', '.gif', '.svg')) for n in archive.namelist()))
        self.assertEqual(self.source.read_bytes(), self.original)
        self.assertFalse(list(self.work.glob('homelibre-advanced-*')))

    @unittest.skipUnless(os.environ.get('HOMELIBRE_ADVANCED_WRITERS') and os.environ.get('HOMELIBRE_EPUB_PDF_TOOLS'),
                         'needs the packaged Kobo and WebView2 writers')
    def test_docx_uses_epub_preparation_preserving_notes_tables_and_image(self):
        tools = Path(os.environ['HOMELIBRE_ADVANCED_WRITERS'])
        source = self.work / 'document.docx'
        docx(source)
        original = source.read_bytes()
        kobo = self.work / 'document.kepub.epub'
        conversion.convert_book(source, kobo, output_profile='kepub', tools_root=tools)
        with zipfile.ZipFile(source) as office, zipfile.ZipFile(kobo) as converted:
            image = office.read('word/media/p.png')
            self.assertTrue(any(converted.read(name) == image for name in converted.namelist() if name.endswith('.png')))
            content = b' '.join(converted.read(name) for name in converted.namelist() if name.endswith('.xhtml'))
            for fragment in ('Глава один', 'Ячейка', 'Точная сноска'):
                self.assertIn(fragment.encode(), content)
            self.assertIn(b'koboSpan', content)
        output = self.work / 'document.pdf'
        conversion.convert_book(source, output, output_profile='pdf', tools_root=tools)
        from pypdf import PdfReader
        document = PdfReader(output)
        content = ' '.join(page.extract_text() for page in document.pages)
        for fragment in ('Глава один', 'Ячейка', 'Точная сноска'):
            self.assertIn(fragment, content)
        self.assertTrue(any(page.images for page in document.pages))
        self.assertEqual(source.read_bytes(), original)
        self.assertFalse(list(self.work.glob('homelibre-advanced-*')))

    def test_cancel_running_writer_terminates_child(self):
        process = None
        start = advanced_output.subprocess.Popen

        def capture(*args, **kwargs):
            nonlocal process
            process = start(*args, **kwargs)
            return process

        def cancel():
            raise InterruptedError('cancel')

        with patch.object(advanced_output.subprocess, 'Popen', side_effect=capture):
            with self.assertRaises(InterruptedError):
                advanced_output.run_writer(conversion, [sys.executable, '-c', 'import time; time.sleep(60)'],
                                           self.work, cancel)
        self.assertIsNotNone(process)
        self.assertIsNotNone(process.poll())


if __name__ == '__main__':
    unittest.main()
