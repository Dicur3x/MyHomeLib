'use strict';
// Offline native popup and installer tests. Every installation and archive is
// newly created in TEMP, and HTTP serves only these fixtures over loopback.
const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),cp=require('node:child_process'),http=require('node:http');
const crypto=require('node:crypto'),assert=require('node:assert/strict');
const [viewsArg,testArg,runtimeArg,python='python',packagesArg]=process.argv.slice(2),runtime=path.resolve(runtimeArg);
const root=fs.mkdtempSync(path.join(os.tmpdir(),'HomeLibRu-native-HomeLibRu-update-test-batch-popup-'));
const sha=b=>crypto.createHash('sha256').update(b).digest('hex');
const app=fs.readFileSync(path.resolve(testArg)),platform=app.readUInt16LE(app.readUInt32LE(0x3c)+4)===0x8664?'Win64':'Win32';
const helperName='HomeLibreUpdater.exe';
const currentTag=fs.readFileSync(path.resolve(__dirname,'../Units/unit_ProgramUpdates.pas'),'utf8')
 .match(/PROGRAM_RELEASE_VERSION\s*=\s*'([^']+)'/)[1];
const tag=packagesArg?'2.7.0_pre5.16':currentTag.replace(/\d+$/,suffix=>'9'.repeat(suffix.length));
assert.notEqual(tag,currentTag,'The fixture needs a higher test release than the running build');
const before=Buffer.from('2.7.0_pre5.11','utf16le'),after=Buffer.from(tag,'utf16le');
// The installer compares the fixed numeric file version separately from the release tag.
const [major,minor,patch,,build]=tag.match(/\d+/g).map(Number);
const fixed=app.indexOf(Buffer.from([0xbd,0x04,0xef,0xfe,0,0,1,0]));
assert(fixed>=0,'Fixture has no fixed version resource');
app.writeUInt32LE(major*65536+minor,fixed+8);
app.writeUInt32LE(patch*65536+build,fixed+12);
let n=app.indexOf(before),replaced=0;
while(n>=0){after.copy(app,n);replaced++;n=app.indexOf(before,n+before.length);}assert(replaced>0);
function zip(name,entries,component){
 const manifest={format:1,release:tag,platform,files:entries.map(([p,b])=>({path:p,size:b.length,sha256:sha(b)}))};
 if(component){manifest.component=component;manifest.version='9.0.0.0';}
 entries.push(['HomeLibRu.update.json',Buffer.from(JSON.stringify(manifest))]);
 const target=path.join(root,name+'.zip');
 const result=cp.spawnSync(python,['-c','import sys,json,zipfile,base64\nwith zipfile.ZipFile(sys.argv[1],"w",zipfile.ZIP_DEFLATED) as z:\n for n,d in json.load(sys.stdin): z.writestr(n,base64.b64decode(d))',target],{
  input:JSON.stringify(entries.map(([p,b])=>[p,b.toString('base64')])),encoding:'utf8',windowsHide:true});
 assert.equal(result.status,0,result.stderr);return fs.readFileSync(target);
}
const helper=fs.readFileSync(path.join(runtime,helperName));
const helperTag=Buffer.from(currentTag,'utf16le');
assert.equal(helperTag.length,after.length,'Fixture tag must fit the helper version resource');
n=helper.indexOf(helperTag);assert(n>=0,'The fixture requires the updater built for the current tag');
while(n>=0){after.copy(helper,n);n=helper.indexOf(helperTag,n+helperTag.length);}
const originalSqlite=fs.readFileSync(path.join(runtime,'sqlite3.dll'));
const payloads={app:zip('app',[['HomeLibre.exe',app],[helperName,helper],['sqlite3.dll',originalSqlite],
 ['LICENSE',Buffer.from('fixture license')],['NOTICE',Buffer.from('fixture notice')]])};
const componentFiles={SQLite:'sqlite3.dll',SumatraPDF:'Readers/SumatraPDF/SumatraPDF.exe'},expected={};
const versions={SQLite:'9.0.0.0',SumatraPDF:'9.0.0.0'};
for(const [id,file] of Object.entries(componentFiles)){
 const b=fs.readFileSync(path.join(runtime,file)),offset=b.indexOf(Buffer.from([0xbd,0x04,0xef,0xfe]));assert(offset>=0);
 b.writeUInt32LE(9<<16,offset+8);b.writeUInt32LE(0,offset+12);expected[id]=b;
 payloads[id]=zip(id,[[file,b]],id);
}
if(packagesArg)for(const [id,file] of Object.entries({AlReader:'Readers/AlReader/AlReader2.exe',
 DjVuLibre:'tools/djvu/djvused.exe','7-Zip':'tools/7zip/7z.exe',DocSharp:'tools/doc/DocSharp.Binary.Doc.dll'})){
 const archive=path.resolve(packagesArg,`HomeLibRu-${id}-${platform}.zip`);
 const parsed=cp.spawnSync(python,['-X','utf8','-c','import sys,zipfile\nwith zipfile.ZipFile(sys.argv[1]) as z: print(z.read("HomeLibRu.update.json").decode("utf-8-sig"))',archive],{encoding:'utf8',windowsHide:true});
 assert.equal(parsed.status,0,parsed.stderr);const manifest=JSON.parse(parsed.stdout);
 assert.equal(manifest.release,tag);assert.equal(manifest.platform,platform);assert.equal(manifest.component,id);
 versions[id]=manifest.version;componentFiles[id]=file;expected[id]=fs.readFileSync(path.join(runtime,file));
 payloads[id]=fs.readFileSync(archive);
}
const componentOrder=['SQLite','AlReader','SumatraPDF','DjVuLibre','7-Zip','DocSharp'].filter(id=>componentFiles[id]);
function stage(scenario){
 const folder=path.join(root,'HomeLibRu-native-'+scenario);fs.mkdirSync(folder);
 fs.copyFileSync(path.resolve(viewsArg),path.join(folder,'HomeLibRu.exe'));
 for(const name of ['sqlite3.dll','libzstd.dll','libeay32.dll','ssleay32.dll','homelib_webp.dll',helperName])
  if(fs.existsSync(path.join(runtime,name)))fs.copyFileSync(path.join(runtime,name),path.join(folder,name));
 fs.mkdirSync(path.join(folder,'tools/webp'),{recursive:true});fs.copyFileSync(path.join(runtime,'tools/webp/libwebp.dll'),path.join(folder,'tools/webp/libwebp.dll'));
 fs.mkdirSync(path.join(folder,'Readers/SumatraPDF'),{recursive:true});fs.copyFileSync(path.join(runtime,componentFiles.SumatraPDF),path.join(folder,componentFiles.SumatraPDF));
 if(fs.existsSync(path.join(runtime,'Icons')))fs.cpSync(path.join(runtime,'Icons'),path.join(folder,'Icons'),{recursive:true});
 for(const name of fs.readdirSync(runtime))if(/^genres.*\.glst$/i.test(name))fs.copyFileSync(path.join(runtime,name),path.join(folder,name));
 fs.copyFileSync(path.resolve(__dirname,'../../Installer/Components.json'),path.join(folder,'COMPONENTS.json'));
 for(const name of ['uselocaldata','uselocaltemp'])fs.writeFileSync(path.join(folder,name),'');
 fs.writeFileSync(path.join(folder,'native-regression.marker'),'HomeLib Ru isolated native regression v1');
 fs.writeFileSync(path.join(folder,'myhomelib2.ini'),'[SYSTEM]\r\nCheckUpdates=0\r\nCheckLibrusecUpdates=0\r\n[INTERFACE]\r\nLocale=ru\r\n[BEHAVIOR]\r\nCoverPanel=0\r\nShowCover=0\r\nShowAnnotation=0\r\nAutoLoadReview=0\r\nIgnoreAbsentArchives=1\r\n[OPDS]\r\nEnabled=0\r\n');
 return folder;
}
async function test(scenario){
 const folder=stage(scenario),requests=[];
 const cacheRoot=fs.mkdtempSync(path.join(os.tmpdir(),'HomeLibRu-update-test-cache-'));
 const server=http.createServer((req,res)=>{
  const id=req.url.slice(1);requests.push(id);
  if((['failure','bundle-fallback'].includes(scenario)&&id==='SumatraPDF')||(scenario==='application'&&id==='SQLite')){
   res.writeHead(500);res.end('fixture failure');return;
  }
  const payload=payloads[id];if(!payload){res.writeHead(404);res.end();return;}
  res.writeHead(200,{'Content-Length':payload.length});let index=0;
  const timer=setInterval(()=>{res.write(payload.subarray(index,index+65536));index+=65536;
   if(index>=payload.length){clearInterval(timer);res.end();}},5);res.on('close',()=>clearInterval(timer));
 });
 await new Promise(r=>server.listen(0,'127.0.0.1',r));
 try{
  const base='http://127.0.0.1:'+server.address().port;
  const descriptor=path.join(folder,'component-fixtures.json');
  fs.writeFileSync(descriptor,JSON.stringify(componentOrder.map(id=>({id,release:tag,version:versions[id],url:base+'/'+id,size:payloads[id].length,sha256:sha(payloads[id])}))));
  const args=['program-update-download',base+'/app',String(payloads.app.length),sha(payloads.app),descriptor,scenario];
  const child=cp.spawn(path.join(folder,'HomeLibRu.exe'),args,{cwd:folder,windowsHide:true,
    env:{...process.env,LOCALAPPDATA:cacheRoot}});let output='';
  child.stdout.on('data',b=>output+=b);child.stderr.on('data',b=>output+=b);
  const timer=setTimeout(()=>child.kill(),120000);
  const status=await new Promise((resolve,reject)=>{child.on('error',reject);child.on('exit',resolve);});clearTimeout(timer);
  console.log(output);assert.equal(status,0,output);
  if(scenario==='failure'){
   assert.match(output,/PASS failed component download/);
   assert.deepEqual(requests,componentOrder.slice(0,componentOrder.indexOf('SumatraPDF')+1));
   assert.deepEqual(fs.readFileSync(path.join(folder,'HomeLibRu.exe')),fs.readFileSync(path.resolve(viewsArg)));
   assert.deepEqual(fs.readFileSync(path.join(folder,'sqlite3.dll')),fs.readFileSync(path.join(runtime,'sqlite3.dll')));
  }else{
   const modules=componentOrder.filter(id=>id!=='SQLite');
   if(scenario==='components') assert.deepEqual(requests,componentOrder);
   else if(scenario==='bundle') assert.deepEqual(requests,['app',...modules]);
   else if(scenario==='bundle-fallback') assert.deepEqual(requests,['app',...modules.slice(0,modules.indexOf('SumatraPDF')+1)]);
   else assert.deepEqual(requests,['app']);
   if(scenario==='components'){
    assert.match(output,/PASS component batch download restores/);
    const readyFiles=[];function find(dir){for(const item of fs.readdirSync(dir,{withFileTypes:true})){
      const p=path.join(dir,item.name);if(item.isDirectory())find(p);else if(item.name==='ready.json')readyFiles.push(p);}}
    find(cacheRoot);assert.equal(readyFiles.length,1);
    const ready=JSON.parse(fs.readFileSync(readyFiles[0],'utf8').replace(/^\uFEFF/,''));assert.equal(ready.component,'batch');
    const result=cp.spawnSync(path.resolve(testArg),['--install',ready.job,folder],{encoding:'utf8',windowsHide:true,timeout:25000});
    assert.equal(result.status,0,result.stdout+result.stderr);
    assert.deepEqual(fs.readFileSync(path.join(folder,'HomeLibRu.exe')),fs.readFileSync(path.resolve(viewsArg)));
   }else{
    for(let i=0;i<150&&!fs.existsSync(path.join(folder,'update-restarted.txt'));i++)await new Promise(r=>setTimeout(r,100));
    if(!fs.existsSync(path.join(folder,'update-restarted.txt'))){
     const records=fs.readdirSync(cacheRoot,{recursive:true}).filter(p=>/update-error\.log$|result\.txt$/.test(p));
     const errors=records.map(p=>fs.readFileSync(path.join(cacheRoot,p),'utf8')).join('\n');
     assert.fail('Application installation did not restart'+(errors?'\n'+errors:''));
    }
    assert.deepEqual(fs.readFileSync(path.join(folder,'HomeLibre.exe')),app);
   }
   for(const [id,file] of Object.entries(componentFiles)){
    const updated=scenario==='components'||(scenario==='bundle'&&id!=='SQLite');
    const reference=updated?expected[id]:fs.readFileSync(path.join(runtime,file));
    const installed=path.join(folder,file);
    if(updated||id==='SQLite'||id==='SumatraPDF'||fs.existsSync(installed))
     assert.deepEqual(fs.readFileSync(installed),reference);
   }
   assert(fs.existsSync(path.join(folder,'Data','one.hlc2')));
   assert(['HomeLibre.ini','myhomelib2.ini'].some(name=>fs.existsSync(path.join(folder,name))));
  }
  console.log('PASS native batch popup '+scenario+' ('+platform+')');
 }finally{server.closeAllConnections();await new Promise(r=>server.close(r));}
}
(async()=>{for(const scenario of ['application','bundle','bundle-fallback','components','failure'])await test(scenario);console.log('PASS all batch popup scenarios; fixtures: '+root);})().catch(e=>{console.error(e.stack);process.exitCode=1;});
