'use strict';
// Validate the actual ZIP and install it over a previous release in TEMP only.
const fs = require('node:fs'), path = require('node:path'), os = require('node:os');
const cp = require('node:child_process'), crypto = require('node:crypto');
const assert = require('node:assert/strict');
const args = process.argv.slice(2).filter(arg => arg !== '--keep');
const option = name => args.find(arg => arg.startsWith(name + '='))?.slice(name.length + 1);
const client = option('--legacy-client'), feed = option('--release-feed');
assert.equal(Boolean(client), Boolean(feed), 'Supply both --legacy-client= and --release-feed=');
const [testerArg, previousArg, candidateArg, python = 'python', expectedRelease = '2.7.0_pre5.18', readerArg] =
  args.filter(arg => !arg.startsWith('--legacy-client=') && !arg.startsWith('--release-feed='));
const root = fs.mkdtempSync(path.join(os.tmpdir(), 'HomeLibRu-update-test-real-release-'));
require('../../tools/test_temp_root')(root, 'HomeLibRu-update-test-real-release-');
const installation = path.join(root, 'installation'), job = path.join(root, 'job');
const archive = path.join(root, 'release.zip'), unpacked = path.join(root, 'unpacked');
const tester = fs.realpathSync(testerArg);
const sha = bytes => crypto.createHash('sha256').update(bytes).digest('hex');
const read = filename => fs.readFileSync(filename);
function rootFile(directory, names) {
  const found = names.filter(name => fs.existsSync(path.join(directory, name)));
  assert.equal(found.length, 1, 'Expected one file from ' + names.join(', '));
  return found[0];
}
const manifestNames = ['HomeLibre.update.json', 'HomeLibRu.update.json'];
const helperNames = ['HomeLibreUpdater.exe', 'HomeLibRuUpdater.exe'];
function execute(exe, args) {
  const run = cp.spawnSync(exe, args, {encoding: 'utf8', windowsHide: true, timeout: 60000});
  assert.ifError(run.error); assert.equal(run.status, 0, run.stdout + run.stderr);
  return run.stdout;
}
function unpack(source, destination) {
  // Published/candidate distributions are also checked by the native validator.
  const script = 'import sys,zipfile,pathlib\nroot=pathlib.Path(sys.argv[2]).resolve()\nwith zipfile.ZipFile(sys.argv[1]) as z:\n assert z.testzip() is None\n for n in z.namelist():\n  p=(root/n).resolve()\n  assert p.is_relative_to(root)\n z.extractall(root)';
  execute(python, ['-c', script, source, destination]);
}
function files(folder, prefix = '') {
  return fs.readdirSync(folder, {withFileTypes: true}).flatMap(item => {
    const name = prefix + item.name, full = path.join(folder, item.name);
    return item.isDirectory() ? files(full, name + '/') : [name];
  });
}
fs.copyFileSync(candidateArg, archive);
unpack(previousArg, installation); unpack(archive, unpacked);
const manifestName = rootFile(unpacked, manifestNames);
const manifest = JSON.parse(read(path.join(unpacked, manifestName)));
assert.equal(manifest.release, expectedRelease);
const payload = new Set(manifest.files.map(entry => entry.path));
assert.equal(payload.size, manifest.files.length);
for (const entry of manifest.files) {
  const bytes = read(path.join(unpacked, entry.path));
  assert.equal(bytes.length, entry.size); assert.equal(sha(bytes), entry.sha256);
  assert(!/^(Data|Presets)\//i.test(entry.path));
}
assert.deepEqual(files(unpacked).sort(), [...payload, manifestName].sort());
fs.writeFileSync(path.join(installation, 'uselocaldata'), '');
// Build disposable data with the current fixture generator. Older releases
// contain obsolete self-test expectations for empty FB2 descriptors. Restore
// their exact executable before the real update so this still tests installation
// over the original, complete previous distribution.
const fixtureBuilder = path.join(installation, 'MHLMcpServer.exe');
const candidateBuilder = path.join(unpacked, 'MHLMcpServer.exe');
if (fs.existsSync(fixtureBuilder) && fs.existsSync(candidateBuilder)) {
  const previousBuilder = read(fixtureBuilder);
  try {
    fs.copyFileSync(candidateBuilder, fixtureBuilder);
    execute(fixtureBuilder, ['--make-fixture', 'uselocaldata', 'user', 'mcpfixture']);
  } finally {
    fs.writeFileSync(fixtureBuilder, previousBuilder);
  }
  assert.equal(sha(read(fixtureBuilder)), sha(previousBuilder));
}
const profiles = {'myhomelib2.ini': '[SYSTEM]\r\nCheckUpdates=0\r\n',
  'HomeLibre.ini': '[SYSTEM]\r\nCheckUpdates=0\r\n',
  'HomeLibreReader.ini': '[SYSTEM]\r\nCheckUpdates=0\r\n',
  'book-views.ini': '[Format]\r\nVersion=1\r\n; Сортировки и фильтры пользователя: ё, ї, ў\r\n',
  'presets.cxml2': 'isolated saved presets', 'Readers/AlReader/options.ini': 'saved reader options',
  'Readers/SumatraPDF/SumatraPDF-settings.txt': 'saved reading history',
  'Data/reader.ini': '[Reader]\r\nFontSize=19\r\nFontName=Georgia\r\n[Book.night-test]\r\nPosition=7234\r\n',
  'Data/reader-notes.json': JSON.stringify({version:1, notes:[{id:'saved-note',book:'night-test',bookTitle:'Книга',title:'Мысль',text:'Сохранить ё и цитату',quote:'Отрывок',place:'Страница 12',created:'2026-10-12T12:00:00Z',position:7234}]}),
  'Data/reader-notes.json.bak': JSON.stringify({version:1, notes:[]}),
  // Opaque profile sentinel: the installer must never inspect or replace it.
  'Data/author-favorites.sqlite': 'saved favorite authors: Кинг; ё; baseline and viewed state',
  'Data/ReviewDrafts/preserved.txt': 'Книга: Кинг — Под куполом\r\nОтзыв: Мои мысли — ё, ї, ў\r\nАннотация: сохранённый черновик'};
for (const [name, contents] of Object.entries(profiles)) {
  const filename = path.join(installation, name);
  fs.mkdirSync(path.dirname(filename), {recursive: true});
  fs.writeFileSync(filename, contents);
}
// The helper consumes the backup SQLite payload in the job directory.
// Both manifest entries must match the single installed runtime.
const installedName = name => name === 'tools/updates/catalogue/HomeLibre.exe' ? 'HomeLibre.exe'
  : name === 'tools/updates/catalogue-sqlite.dll' ? 'sqlite3.dll' : name;
const installedPayload = new Set([...payload].map(installedName));
const protectedFiles = files(installation).filter(name => !installedPayload.has(name) && !manifestNames.includes(name));
const before = protectedFiles.map(name => sha(read(path.join(installation, name))));
if (client) {
  // Use the previous client's feed parser, download thread and validation.
  // Installation itself belongs to the helper shipped with the new release.
  const previous = JSON.parse(read(path.join(installation, rootFile(installation, manifestNames))));
  assert.equal(previous.platform, manifest.platform);
  const releases = JSON.parse(read(feed));
  const asset = releases.find(r => r.tag_name === previous.release)?.assets
    .find(a => a.name === path.basename(previousArg));
  assert.equal(asset?.digest, 'sha256:' + sha(read(previousArg)), 'Unexpected previous archive');
  // The Delphi test client links sqlite3 at startup. Run it beside the
  // matching previous release's DLL, never a conflicting DLL from PATH.
  const legacy = path.join(root, 'legacy');
  fs.mkdirSync(legacy);
  const oldTester = path.join(legacy, 'ProgramUpdateInstallerTest.exe');
  fs.copyFileSync(client, oldTester);
  fs.copyFileSync(path.join(installation, 'sqlite3.dll'), path.join(legacy, 'sqlite3.dll'));
  const [tag, url, hash, size] = JSON.parse(execute(oldTester, ['--parse', feed]).split(/\r?\n/)[0]);
  assert.equal(tag, manifest.release);
  assert.equal(new URL(url).pathname.split('/').pop(), path.basename(candidateArg));
  assert.equal(hash.toLowerCase(), sha(read(archive)));
  assert.equal(Number(size), fs.statSync(archive).size);
  execute(oldTester, ['--download', url, String(size), hash, tag, job]);
  execute(oldTester, ['--prepared-helper', job, tag, hash]);
  assert.equal(sha(read(path.join(job, 'release.zip'))), hash.toLowerCase());
  console.log(`PASS ${manifest.platform}: ${previous.release} -> ${tag} via ${new URL(url).host}, download and helper verification`);
} else {
  execute(tester, ['--prepare', archive, sha(read(archive)), manifest.release, job]);
}
execute(tester, ['--install', job, installation]);
assert.deepEqual(protectedFiles.map(name => sha(read(path.join(installation, name)))), before);
for (const entry of manifest.files) {
  assert.equal(sha(read(path.join(installation, installedName(entry.path)))), entry.sha256);
}
console.log(`PASS ${manifest.platform}: actual ZIP CRC, ${payload.size} manifest files, installation over previous release, ${protectedFiles.length} profile/library files preserved`);
if (readerArg) {
  const readerArchive = path.join(root, 'reader.zip'), readerFiles = path.join(root, 'reader');
  const readerJob = path.join(root, 'reader-job'), combined = path.join(root, 'combined');
  fs.copyFileSync(readerArg, readerArchive);
  unpack(readerArchive, readerFiles);
  const reader = JSON.parse(read(path.join(readerFiles, rootFile(readerFiles, manifestNames))));
  assert.equal(reader.component, 'HomeLibReader');
  const helper = rootFile(unpacked, helperNames);
  const readerHelper = rootFile(readerFiles, helperNames);
  const catalogueHelperHash = sha(read(path.join(unpacked, helper)));
  assert.notEqual(sha(read(path.join(readerFiles, readerHelper))), catalogueHelperHash,
    'Use a Reader package from a different release to exercise the shared updater collision');
  execute(tester, ['--prepare-component', readerArchive, sha(read(readerArchive)), reader.release,
    readerJob, reader.component, reader.version]);
  execute(tester, ['--combine', combined, manifest.release, job, readerJob]);
  const combinedHash = sha(read(path.join(combined, 'release.zip')));
  execute(tester, ['--prepared-helper', combined, manifest.release, combinedHash]);
  execute(tester, ['--install', combined, installation]);
  assert.equal(sha(read(path.join(installation, helper))), catalogueHelperHash);
  const readerExecutable = reader.files.find(file => /^HomeLib(re)?Reader\.exe$/.test(file.path));
  assert(readerExecutable);
  const installedReader = reader.reader_application || readerExecutable.path;
  assert.equal(sha(read(path.join(installation, installedReader))), readerExecutable.sha256);
  const readerPayload = new Set(reader.files.map(file => file.path));
  readerPayload.add(installedReader);
  for (const [index, name] of protectedFiles.entries()) {
    if (!readerPayload.has(name)) assert.equal(sha(read(path.join(installation, name))), before[index]);
  }
  console.log(`PASS ${manifest.platform}: catalogue ${manifest.release} + Reader ${reader.version} install with catalogue updater`);
}
console.log(`Artifacts: ${root}`);
