"""Bounded scan export: choose once, split before resizing, encode small batches (MIT)."""
import base64
from concurrent.futures import ThreadPoolExecutor
import hashlib
import importlib.util
import json
from pathlib import Path
import tempfile
import time
import zlib


def excluded_pages(value):
    import re
    if len(value)>256: raise ValueError('Слишком длинный список исключений сканов.')
    if not value.strip(): return set()
    result=set()
    for part in value.split(','):
        if not re.fullmatch(r'\s*\d{1,4}\s*(?:-\s*\d{1,4}\s*)?',part): raise ValueError('Неверные номера сканов.')
        numbers=[int(n) for n in part.split('-')]; first=numbers[0]; last=numbers[-1]
        if not 1<=first<=last<=5000: raise ValueError('Номера сканов должны быть от 1 до 5000.')
        result.update(range(first,last+1))
    return result


class ScanExport:
    def __init__(self, book, context):
        self.book, self.context = book, context
        spec = importlib.util.spec_from_file_location('homelib_scan_quality', Path(__file__).with_name('image_quality.py'))
        self.codec = importlib.util.module_from_spec(spec); spec.loader.exec_module(self.codec)
        self.storage = self.codec.image_storage(context['target'],context.get('container'))
        self.pending = []; self.done = 0; self.total = 0; self.chosen = False
        self.bilevel_pages = {}
        self.illustrations = {}
        self.illustration_paths = {}
        self.unsplit = set()
        self.grayscale = context.get('grayscale', False)
        self.check = context.get('check')
        self.profile = context['profile']; self.layout = context.get('layout', 'keep')
        self.measure_only = context.get('measure_scans', False)
        if self.measure_only:
            self.measured = {(layout, profile): {} for layout in ('keep','split','auto')
                             for profile in self.codec.SCAN_PROFILES}
            self.sample_costs = {key: {} for key in self.measured} if context.get('sample_groups') else None
            self.repeated_sample = False
        try: self.excluded=excluded_pages(context.get('exclude',''))
        except ValueError as error: book.fail(str(error))
        self.tool = book.c.image_processor_path(book.tools_root)
        if not self.tool.is_file(): book.require('ImageProcessing', 'Для обработки сканов нужен модуль HomeLibre Images.')
        context['handled'] = True

    def add(self, data, number, total, *, preview=False, bilevel=None):
        if bilevel is not None:
            self.bilevel_pages[number] = bilevel
        section = None if preview else self.book.scan_section(number)
        self.pending.append((data, section, number)); self.total = max(self.total, total or number)
        # The first sample and each later batch fit within a small memory budget.
        maximum = 9 if not self.chosen or (self.storage != 'raw' and self.profile in ('balanced','economy','maximum')) else 12
        if len(self.pending) >= maximum or sum(len(item[0]) for item in self.pending) >= 32*1024*1024:
            self.flush()
        return section

    def add_illustration(self, data, node=None):
        if node is None:
            node = self.book.el('img', alt='')
        key = hashlib.sha256(data).digest()
        if key in self.illustration_paths:
            node.set('src', self.illustration_paths[key])
        else:
            entry = self.illustrations.setdefault(key, (data, []))
            entry[1].append(node)
            if len(self.illustrations) >= 9 or sum(len(data) for data, _ in self.illustrations.values()) >= 16*1024*1024:
                self.flush_illustrations()
        return node

    def flush_illustrations(self):
        if not self.illustrations:
            return
        profile = 'high' if self.profile == 'original' else self.profile
        pictures = [data for data, _ in self.illustrations.values()]
        with tempfile.TemporaryDirectory(prefix='homelibre-illustration-batch-', dir=self.book.work_root) as temporary:
            encoded = self.codec.run(self.book.c, self.tool, pictures, Path(temporary), profile,
                                     lambda *_: None, storage=self.storage, check=self.check,
                                     grayscale=self.grayscale)[profile]
        for (key, (_, nodes)), data in zip(self.illustrations.items(), encoded):
            path = self.book.image(data).get('src')
            self.illustration_paths[key] = path
            for node in nodes:
                node.set('src', path)
        self.illustrations.clear()

    def prepare_early_illustrations(self):
        # An interactive choice is made before storing any scan resources.
        if self.profile in {'original', 'high'} and not self.grayscale:
            return
        originals = self.book.resources
        if not originals:
            return
        self.book.resources, self.book.images, self.book.total = {}, {}, 0
        placements = {}
        for node in self.book.body.iter():
            source = node.get('src')
            if source in originals:
                placements.setdefault(source, []).append(node)
        for source, nodes in placements.items():
            if self.check is not None:
                self.check()
            data, _ = originals[source]
            if isinstance(data, Path):
                data = data.read_bytes()
            for node in nodes:
                self.add_illustration(data, node)
        self.flush_illustrations()
        for source, (data, _) in originals.items():
            if isinstance(data, Path) and source not in self.book.resources:
                data.unlink()

    def prefer_bilevel(self, encoded, pending):
        if not self.bilevel_pages or 'maximum' not in encoded:
            return
        maximum = encoded['maximum']
        cost_index = 0 if self.storage == 'raw' else 1
        for index, (_, _, number) in enumerate(pending):
            candidate = self.bilevel_pages.get(number)
            pages = maximum[index]
            # Split pages still use their cropped raster. A smaller source
            # mask is appropriate only for a complete, proven bilevel page.
            if candidate is not None and len(pages) == 1 and candidate is not pages[0]:
                if self.image_cost(candidate)[cost_index] < self.image_cost(pages[0])[cost_index]:
                    maximum[index] = [candidate]

    def encode_estimates(self, directory, pictures, progress):
        kept = self.codec.run(self.book.c,self.tool,pictures,directory,'estimate-maximum',progress,'keep',self.storage,check=self.check,grayscale=self.grayscale)
        # The decoder has validated these PNGs. Portrait/square pages cannot
        # split in either mode, and PNG has no JPEG EXIF orientation here.
        # Reuse their exact results rather than encoding every profile thrice.
        unchanged = all(data.startswith(b'\x89PNG\r\n\x1a\n') and len(data)>=24 and
                        int.from_bytes(data[16:20],'big') <= int.from_bytes(data[20:24],'big')*1.10
                        for data in pictures)
        estimates = {'keep': kept}
        for layout in ('split','auto'):
            estimates[layout] = kept if unchanged else self.codec.run(
                self.book.c,self.tool,pictures,directory,'estimate-maximum',progress,layout,self.storage,check=self.check,grayscale=self.grayscale)
        return estimates

    def choose(self, directory, complete):
        pictures = [item[0] for item in self.pending]
        if self.profile != 'ask':
            self.chosen = True; return None
        estimates = self.encode_estimates(directory,pictures,self.book.progress)
        for encoded in estimates.values():
            self.prefer_bilevel(encoded, self.pending)
        total = len(pictures) if complete else max(len(pictures),self.total)
        target = self.context['target']
        def size(pages):
            return sum(4*((len(data)+2)//3) if target=='.fb2' else len(zlib.compress(data)) for data in pages)
        sizes = {layout: {p: max(1,4096+round(sum(size(pages) for pages in encoded[p])*total/len(pictures))+total*160)
                          for p in self.codec.SCAN_PROFILES} for layout,encoded in estimates.items()}
        for values in sizes.values(): values['none'] = 0  # Page pictures contain the book itself.
        zip_sizes = {layout: {p: max(1,512+4096+round(sum(
            sum(self.codec.deflated_size(base64.b64encode(data)) if target=='.fb2'
                else len(zlib.compress(data)) for data in pages)
            for pages in encoded[p])*total/len(pictures))+total*160)
            for p in self.codec.SCAN_PROFILES} for layout,encoded in estimates.items()}
        for values in zip_sizes.values(): values['none'] = 0
        payload = {'format':target[1:].upper(),'images':total,'sampled':len(pictures),
                   'sizes':sizes['keep'],'split_sizes':sizes['split'],'auto_sizes':sizes['auto'],
                   'zip_sizes':zip_sizes['keep'],'zip_split_sizes':zip_sizes['split'],'zip_auto_sizes':zip_sizes['auto'],
                   'scan_pages':True,'first_samples':True}
        self.select_profile(payload)
        if self.layout=='auto':
            self.unsplit.update(self.pending[i][2] for i in estimates['auto']['_unsplit'] if self.pending[i][2] not in self.excluded)
        return [estimates['keep' if number in self.excluded else self.layout][self.profile][i]
                for i,(_data,_section,number) in enumerate(self.pending)]

    def select_profile(self, payload):
        value = self.publish_and_wait(payload)
        parts=value.split('|')
        if len(parts)>3 or parts[0] not in self.codec.SCAN_PROFILES or (len(parts)>=2 and parts[1] not in ('split','auto')) or (len(parts)==3 and not parts[2].startswith('except=')):
            self.book.fail('Некорректный выбор обработки сканов.')
        self.profile=parts[0]; self.layout=parts[1] if len(parts)>=2 else 'keep'; self.chosen=True
        try: self.excluded=excluded_pages(parts[2][7:] if len(parts)==3 else '')
        except ValueError as error: self.book.fail(str(error))
        self.prepare_early_illustrations()

    def offer_sampled_scan_choice(self, samples, groups, page_count):
        estimator = ScanExport(self.book, dict(self.context, measure_scans=True, sample_groups=groups,
                                               preview_choice=True))
        for number, image, bilevel in samples:
            estimator.add(image, number, page_count, preview=True, bilevel=bilevel)
        if not estimator.can_use_samples():
            return
        options = estimator.measurement_options()
        if self.measure_only:
            self.publish_and_wait(options)
            self.book.fail('Оценка размера завершена без записи копии.')
        self.select_profile(options)

    def publish_and_wait(self, payload):
        if not self.context.get('options') or not self.context.get('choice'):
            self.book.fail('Не указан канал выбора качества.')
        options, choice = Path(self.context['options']), Path(self.context['choice'])
        if options.exists() or choice.exists(): self.book.fail('Канал выбора качества уже занят.')
        staging = options.with_suffix('.new'); staging.write_text(json.dumps(payload,ensure_ascii=False),encoding='utf-8'); staging.rename(options)
        started=time.monotonic()
        while not choice.is_file():
            if time.monotonic()-started>21600: self.book.fail('Выбор качества не завершён. Экспорт отменён.')
            time.sleep(.1)
        if choice.stat().st_size>4096: self.book.fail('Некорректный выбор обработки сканов.')
        value=choice.read_text(encoding='utf-8-sig').strip()
        if value=='cancel': self.book.fail('Экспорт отменён.')
        return value

    def image_cost(self, data):
        if self.context['target'] == '.fb2':
            packed = self.codec.deflated_size(base64.b64encode(data))
            return 4*((len(data)+2)//3)+96, packed
        # The EPUB writer deflates each resource separately. Count both ZIP
        # headers and the fixed-width path of each image, plus its OPF entry.
        size = self.codec.deflated_size(data)+76+2*len('OEBPS/images/'+32*'0'+'.png')+40
        return size, size

    def measure_batch(self, directory):
        def encode(batch, folder):
            pictures = [data for data, _section, _number in batch]
            result = self.encode_estimates(folder, pictures, lambda *_: None)
            for encoded in result.values():
                self.prefer_bilevel(encoded, batch)
            return result

        if self.sample_costs is not None and len(self.pending)>1:
            # A short representative sample can encode two small batches
            # independently. Ordinary export and complete scans stay serial.
            first, second = self.pending[::2], self.pending[1::2]
            other = directory/'second'; other.mkdir()
            with ThreadPoolExecutor(max_workers=2) as workers:
                task = workers.submit(encode, second, other)
                estimates = [(first, encode(first, directory)), (second, task.result())]
        else:
            estimates = [(self.pending, encode(self.pending, directory))]
        costs = {}
        for (layout, profile), images in self.measured.items():
            for batch, encoded in estimates:
                for (_, _, number), pages in zip(batch, encoded[layout][profile]):
                    raw = packed = 0
                    for data in pages:
                        key = hashlib.sha256(data).digest()
                        if key not in images:
                            if key not in costs: costs[key] = self.image_cost(data)
                            images[key] = costs[key]
                        elif self.sample_costs is not None:
                            self.repeated_sample = True
                        size, compressed = images[key]
                        raw += size; packed += compressed
                    if self.sample_costs is not None:
                        self.sample_costs[layout, profile][number] = raw, packed

    def can_use_samples(self):
        self.flush()
        groups = self.context['sample_groups']
        if self.done == len(groups) and not self.repeated_sample:
            return True
        self.sample_costs = None
        return False

    def sample_size(self, costs, column, overhead):
        groups = self.context['sample_groups']
        pages = sum(weight for _, weight in groups)
        content = sum(costs[page][column]*weight for page, weight in groups)
        total = overhead+round(content)
        average = content/pages
        # Widen the provisional range when sampled pages differ in cost.
        variation = round(sum(abs(costs[page][column]-average)*weight for page, weight in groups))
        # A single page cannot bound variety across a whole book tightly.
        minimum_margin = (total+2)//3 if len(groups) == 1 and pages > 1 else (total+9)//10
        return total, max(minimum_margin, variation)

    def measure_illustrations(self):
        pictures = [data for data, _ in self.book.resources.values()]
        costs = {profile: {} for profile in self.codec.SCAN_PROFILES}
        approximate = dict.fromkeys(costs, (0, 0))
        if not pictures:
            return costs, approximate
        if not self.grayscale:
            originals = {hashlib.sha256(data).digest(): self.image_cost(data) for data in pictures}
            costs['original'] = costs['high'] = originals
        indices, weights = self.codec.estimate_image_samples(pictures)
        # Estimate the compression of representative illustrations; scan
        # layout settings only apply to full pages.
        with tempfile.TemporaryDirectory(prefix='homelibre-illustration-estimate-', dir=self.book.work_root) as temporary:
            encoded = self.codec.run(self.book.c, self.tool, [pictures[i] for i in indices],
                                     Path(temporary), 'estimate-maximum', self.book.progress,
                                     storage=self.storage, check=self.check, grayscale=self.grayscale)
        if self.grayscale:
            encoded['original'] = encoded['high']
        for profile, images in encoded.items():
            if not self.grayscale and profile == 'high':
                continue
            if len(indices) == len(pictures):
                costs[profile] = {hashlib.sha256(data).digest(): self.image_cost(data) for data in images}
            else:
                sizes = [self.image_cost(data) for data in images]
                approximate[profile] = tuple(round(sum(size[column]*weight for size, weight in zip(sizes, weights)))
                                             for column in (0, 1))
        return costs, approximate

    def mixed_image_costs(self, samples, directory, scan):
        layouts = ('keep', 'split', 'auto')
        profiles = self.codec.SCAN_PROFILES
        images = {}
        for weight, _scan, _body, pictures in samples:
            for data in pictures:
                key = hashlib.sha256(data).digest()
                if key not in images:
                    images[key] = data, weight, weight
                else:
                    first, _weight, projected = images[key]
                    images[key] = first, 1, projected + weight
        assets = list(images.values())
        totals = {(layout, profile): [] for layout in layouts for profile in profiles}
        cached = {}

        def costs(data):
            key = hashlib.sha256(data).digest()
            if key not in cached:
                if self.storage == 'raw':
                    # The selected output is uncompressed FB2. Its unused ZIP
                    # projection is approximate. FB2.ZIP measures its real
                    # deflate cost in the separate ZIP estimation request.
                    size = len(data)
                    cached[key] = 4 * ((size + 2) // 3) + 96, size + size // 50
                else:
                    cached[key] = self.image_cost(data)
            return cached[key]

        for start in range(0, len(assets), 9):
            chunk = assets[start:start + 9]
            batch = [data for data, _weight, _projected in chunk]
            if scan:
                encoded = self.encode_estimates(directory, batch, lambda *_: None)
            else:
                illustrations = self.codec.run(self.book.c, self.tool, batch, directory,
                    'estimate-maximum', lambda *_: None, storage=self.storage,
                    check=self.check, grayscale=self.grayscale)
                if self.grayscale:
                    illustrations['original'] = illustrations['high']
                else:
                    illustrations['original'] = illustrations['high'] = batch
                illustrations = {key: [[data] for data in values]
                                 for key, values in illustrations.items() if key in profiles}
                encoded = dict.fromkeys(layouts, illustrations)
            for layout in layouts:
                for profile in profiles:
                    for (_data, weight, projected), parts in zip(chunk, encoded[layout][profile]):
                        sizes = tuple(map(costs, parts))
                        raw, packed = (sum(size[column] for size in sizes) for column in (0, 1))
                        totals[layout, profile].append((weight, raw, packed, projected))
        return totals

    def finish_mixed_measurement(self, samples, pages, text_baseline):
        layouts = ('keep', 'split', 'auto')
        profiles = self.codec.SCAN_PROFILES
        totals = {(layout, profile): [] for layout in layouts for profile in profiles}
        fb2 = self.context['target'] == '.fb2'
        if text_baseline is None:
            raw = sum(weight * (len(body) if fb2 else self.codec.deflated_size(body))
                      for weight, _scan, body, _pictures in samples)
            packed = sum(weight * self.codec.deflated_size(body)
                         for weight, _scan, body, _pictures in samples)
            text_baseline = 1200 + raw, 1712 + packed

        with tempfile.TemporaryDirectory(prefix='homelibre-pdf-estimate-', dir=self.book.work_root) as temp:
            with ThreadPoolExecutor(max_workers=2) as workers:
                jobs = []
                for scan in (False, True):
                    group = [sample for sample in samples if sample[1] == scan]
                    directory = Path(temp) / ('scans' if scan else 'illustrations')
                    directory.mkdir()
                    jobs.append(workers.submit(self.mixed_image_costs, group, directory, scan))
                for task in jobs:
                    for mode, costs in task.result().items():
                        totals[mode].extend(costs)

        sizes = {layout: {'none': 0} for layout in layouts}
        zip_sizes = {layout: {'none': 0} for layout in layouts}
        margins = {layout: {} for layout in layouts}
        zip_margins = {layout: {} for layout in layouts}
        for (layout, profile), costs in totals.items():
            for column, (outputs, uncertainty) in enumerate(((sizes, margins), (zip_sizes, zip_margins)), 1):
                image_size = sum(row[0] * row[column] for row in costs)
                size = text_baseline[column - 1] + image_size
                average = image_size / pages
                variation = round(sum(row[0] * abs(row[column] - average) for row in costs))
                repeated = sum((row[3] - row[0]) * row[column] for row in costs)
                outputs[layout][profile] = size
                uncertainty[layout][profile] = max((size + 9) // 10, variation, repeated)
        self.publish_and_wait({'format': self.context['target'][1:].upper(),
            'images': pages, 'sampled': len(samples), 'scan_pages': True, 'all_scan_pages': False,
            'distributed_samples': True, 'margins': margins, 'zip_margins': zip_margins,
            'sizes': sizes['keep'], 'split_sizes': sizes['split'], 'auto_sizes': sizes['auto'],
            'zip_sizes': zip_sizes['keep'], 'zip_split_sizes': zip_sizes['split'],
            'zip_auto_sizes': zip_sizes['auto']})
        self.book.fail('Оценка размера завершена без записи копии.')

    def measurement_options(self):
        illustrations, approximate = self.measure_illustrations()
        body = self.book.c.serialized(self.book.body)
        sampled = self.sample_costs is not None
        pages = self.total if sampled else self.done
        if sampled:
            body = b''  # All sampled pages belong to an image-only document.
        fb2 = self.context['target'] == '.fb2'
        overhead = 800+len(body)+115*pages if fb2 else 1200+self.codec.deflated_size(body)+32*pages
        packed_overhead = 400+self.codec.deflated_size(body)+25*pages if fb2 else overhead+512
        sizes, zip_sizes, margins, zip_margins = {}, {}, {}, {}
        for (layout, profile), images in self.measured.items():
            if sampled:
                costs = self.sample_costs[layout, profile]
                size, margin = self.sample_size(costs, 0, overhead)
                packed_size, packed_margin = self.sample_size(costs, 1, packed_overhead)
                margins.setdefault(layout, {})[profile] = margin
                zip_margins.setdefault(layout, {})[profile] = packed_margin
            else:
                assets = (images | illustrations[profile]).values()
                raw_illustrations, packed_illustrations = approximate[profile]
                size = overhead+raw_illustrations+sum(raw for raw, _packed in assets)
                packed_size = packed_overhead+packed_illustrations+sum(packed for _raw, packed in assets)
            sizes.setdefault(layout, {'none': 0})[profile] = size
            zip_sizes.setdefault(layout, {'none': 0})[profile] = packed_size
        return {'format': self.context['target'][1:].upper(),
            'images': pages, 'sampled': self.done, 'scan_pages': True, 'all_scan_pages': not sampled,
            'distributed_samples': sampled, 'margins': margins, 'zip_margins': zip_margins,
            'sizes': sizes['keep'], 'split_sizes': sizes['split'], 'auto_sizes': sizes['auto'],
            'zip_sizes': zip_sizes['keep'], 'zip_split_sizes': zip_sizes['split'], 'zip_auto_sizes': zip_sizes['auto']}

    def finish_measurement(self):
        self.publish_and_wait(self.measurement_options())
        self.book.fail('Оценка размера завершена без записи копии.')

    def flush(self, complete=False):
        if not self.pending: return
        with tempfile.TemporaryDirectory(prefix='homelibre-scan-batch-',dir=self.book.work_root) as temporary:
            directory=Path(temporary); encoded=None
            if self.measure_only:
                self.measure_batch(directory)
                self.done += len(self.pending); self.pending.clear(); self.bilevel_pages.clear()
                if self.context.get('preview_choice'):
                    self.book.progress('scan-estimates', self.done, len(self.context['sample_groups']))
                else:
                    self.book.progress('scan-images',self.done,max(self.done,self.total))
                return
            if not self.chosen: encoded=self.choose(directory,complete)
            if encoded is None:
                encoded=[None]*len(self.pending)
                for layout in ('keep','split','auto'):
                    indices=[i for i,(_,_,number) in enumerate(self.pending) if ('keep' if number in self.excluded else self.layout)==layout]
                    if not indices: continue
                    result=self.codec.run(self.book.c,self.tool,[self.pending[i][0] for i in indices],directory,
                                          self.profile,lambda *_: None,layout,self.storage,check=self.check,grayscale=self.grayscale)
                    self.prefer_bilevel(result, [self.pending[i] for i in indices])
                    self.unsplit.update(self.pending[indices[i]][2] for i in result['_unsplit'])
                    for i,pages in zip(indices,result[self.profile]): encoded[i]=pages
            for (_data,section,number),pages in zip(self.pending,encoded):
                insert_at = 0 if self.context['target'] == '.fb2' else 1
                for half,data in enumerate(pages):
                    paragraph=self.book.el('p'); section.insert(insert_at+half,paragraph)
                    image=self.book.image(data)
                    image.set('alt','Страница '+str(number)+(' · '+('левая' if half==0 else 'правая') if len(pages)==2 else ''))
                    paragraph.append(image)
            self.done+=len(self.pending); self.pending.clear(); self.bilevel_pages.clear()
            self.book.progress('scan-images',self.done,max(self.done,self.total))

    def finish(self):
        self.flush(True)
        if self.measure_only: self.finish_measurement()
        self.flush_illustrations()
        if not self.done:
            return
        self.book.warnings.add('Сканы обработаны небольшими порциями: '+{'original':'исходное разрешение изображений','high':'высокое качество','balanced':'сбалансированный режим','economy':'экономный режим','maximum':'максимальная экономия'}[self.profile]+'. Исходная книга сохранена.')
        if self.layout=='split':
            self.book.warnings.add('Горизонтальные сканы разворотов разделены по центру: сначала левая, затем правая страница. Вертикальные страницы сохранены целиком.')
        elif self.layout=='auto':
            self.book.warnings.add('Автоматическое разделение: граница ищется отдельно на каждом развороте по сгибу или свободному промежутку между страницами; порядок — слева направо. Вертикальные страницы сохранены целиком.')
            if self.unsplit:
                self.book.warnings.add('Не найдена уверенная граница разворота: '+str(len(self.unsplit))+' сканов сохранены целиком (№ '+', '.join(map(str,sorted(self.unsplit)[:20]))+('…' if len(self.unsplit)>20 else '')+'). Можно выбрать разделение по центру.')
