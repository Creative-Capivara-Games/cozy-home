import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import { createServer } from 'node:http';
import { readFile, writeFile } from 'node:fs/promises';
import { resolve, extname, basename } from 'node:path';
import { performance } from 'node:perf_hooks';

const [webRoot, executablePath, playwrightPath, reportPath] = process.argv.slice(2);
const require = createRequire(import.meta.url);
const { chromium } = require(resolve(playwrightPath));
const playwrightVersion = require(resolve(playwrightPath, 'package.json')).version;
assert.equal(playwrightVersion, '1.62.1');
const root = resolve(webRoot);
const mime = {'.html':'text/html', '.js':'text/javascript', '.wasm':'application/wasm', '.png':'image/png', '.pck':'application/octet-stream'};
const report = { status: 'failed', playwright: playwrightVersion, scenarios: [], audio_observations: [] };
const key = 'cozy-home.audio.preferences.v1';
const server = createServer(async (req, res) => {
  const name = new URL(req.url, 'http://127.0.0.1').pathname.slice(1) || 'index.html';
  if (name === 'blank.html') { res.writeHead(200, {'Content-Type':'text/html'}).end('<title>Audio review navigation target</title>'); return; }
  if (basename(name) !== name) { res.writeHead(404).end(); return; }
  try { const bytes = await readFile(resolve(root,name)); res.writeHead(200, {'Content-Type':mime[extname(name)] ?? 'application/octet-stream','Cache-Control':'no-store'}).end(bytes); }
  catch { res.writeHead(404).end(); }
});
let browser;
try {
  await new Promise((ok, fail) => { server.once('error', fail); server.listen(0, '127.0.0.1', ok); });
  const url = `http://127.0.0.1:${server.address().port}`;
  // Enforce the strict gesture policy, no mute-audio, fake gesture or context resume.
  browser = await chromium.launch({ executablePath, headless: true,
    args: ['--disable-dev-shm-usage','--use-angle=swiftshader','--enable-unsafe-swiftshader','--autoplay-policy=document-user-activation-required'],
    ignoreDefaultArgs: ['--mute-audio'] });
  report.chromium = browser.version();
  assert.equal(report.chromium, '151.0.7922.34');
  const begin = performance.now();
  const scenario = async (name, fn) => {
    const start = performance.now(); await fn();
    const seconds = (performance.now()-start)/1000;
    assert(seconds < 60, `${name} exceeded 60 seconds`);
    report.scenarios.push({name, seconds:Math.round(seconds*1000)/1000});
  };
  const browserErrors = [];
  const sessions = new WeakMap();
  async function evaluate(page, expression) {
    if (!sessions.has(page)) sessions.set(page,await page.context().newCDPSession(page));
    const result = await sessions.get(page).send('Runtime.evaluate', {expression,returnByValue:true,awaitPromise:true,userGesture:false});
    if (result.exceptionDetails) throw Error(result.exceptionDetails.exception?.description??result.exceptionDetails.text);
    return result.result.value;
  }
  async function waitReady(page) {
    const deadline=performance.now()+30000;
    while (performance.now()<deadline) {
      if (await evaluate(page,"typeof window.ch07ReviewCommand==='function' && !!window.ch07ReviewState")) return;
      await new Promise(resolve=>setTimeout(resolve,50)); // bounded readiness probe
    }
    throw Error('Review project did not become ready');
  }
  async function openContext(options = {}, storageFault = '') {
    const context = await browser.newContext(options);
    await context.addInitScript(({key,storageFault}) => {
      // Non-invasive readback of the actual graph feeding the destination.
      // The analyser branch is not connected back to the main output. Never
      // call resume(), change autoplay or insert an audible signal.
      const contexts = [], graph = new WeakMap(), starts = [];
      for (const type of ['AudioContext','webkitAudioContext']) {
        const Real = window[type]; if (!Real) continue;
        window[type] = class extends Real { constructor(...args) { super(...args); contexts.push(this); } };
      }
      const connect = AudioNode.prototype.connect;
      AudioNode.prototype.connect = function(destination, ...args) {
        const result = connect.call(this, destination, ...args);
        if (destination === this.context.destination) {
          if (!graph.has(this.context)) { const analyser=this.context.createAnalyser(); analyser.fftSize=2048; graph.set(this.context, analyser); }
          try { connect.call(this,graph.get(this.context)); } catch { /* never change original connection */ }
        }
        return result;
      };
      const start = AudioBufferSourceNode.prototype.start;
      AudioBufferSourceNode.prototype.start = function(...args) {
        starts.push({duration:this.buffer?.duration ?? 0, loop:this.loop, loopStart:this.loopStart, loopEnd:this.loopEnd, offset:args[1]??0});
        return start.apply(this,args);
      };
      window.ch07AudioObservation = () => ({activation:{active:navigator.userActivation?.isActive,ever:navigator.userActivation?.hasBeenActive},contexts:contexts.map(c=>{
        const analyser=graph.get(c); const data=new Float32Array(analyser?.fftSize??0);
        analyser?.getFloatTimeDomainData(data);
        let sum=0, peak=0; for (const sample of data) {sum+=sample*sample;peak=Math.max(peak, Math.abs(sample));}
        return {state:c.state,time:c.currentTime,sampleRate:c.sampleRate,rms:data.length?Math.sqrt(sum/data.length):0,peak,analyser:!!analyser};
      }), starts:starts.slice()});
      if (storageFault === 'blocked') {
        const get=Storage.prototype.getItem, set=Storage.prototype.setItem;
        Storage.prototype.getItem=function(name){if(name===key)throw new DOMException('Test read failure','SecurityError');return get.call(this,name);};
        Storage.prototype.setItem=function(name,value){if(name===key)throw new DOMException('Test write failure','QuotaExceededError');return set.call(this,name,value);};
      }
      if (storageFault === 'corrupt') localStorage.setItem(key,'not-json');
      if (localStorage.getItem('ch07-unrelated')===null) localStorage.setItem('ch07-unrelated','unrelated fixture');
    }, {key,storageFault});
    const page = await context.newPage();
    page.on('pageerror', error => browserErrors.push(error.message));
    page.on('console', msg => { if (msg.type()==='error' && /SCRIPT ERROR|^ERROR:|Uncaught/.test(msg.text())) browserErrors.push(msg.text()); });
    await page.goto(url, {waitUntil:'load', timeout:30000});
    await waitReady(page);
    return {context,page};
  }
  const command = (page, ...args) => evaluate(page,`window.ch07ReviewCommand(...${JSON.stringify(args)});JSON.parse(window.ch07ReviewState)`);
  const state = page => command(page,'snapshot');
  const until = async (page, predicate, argument = null, timeout = 8000) => {
    await page.waitForFunction(predicate,argument,{timeout}); return state(page);
  };
  const observation = page => evaluate(page,'window.ch07AudioObservation()');
  const audio = async (page, name, audible) => {
    await page.waitForFunction(audible=>{
      const contexts=window.ch07AudioObservation().contexts;
      return contexts.length===1 && contexts.every(c=>c.analyser && c.state==='running' && (audible?c.rms>0.0001:c.rms<0.00001));
    },audible,{timeout:8000});
    report.audio_observations.push({name,...await observation(page)});
  };
  const desktop = await openContext({viewport:{width:640,height:480}});
  const p=desktop.page;
  await scenario('locked startup and trusted mouse activation',async()=>{
    let s=await state(p);
    assert(s.configured&&!s.unlocked&&!s.music_playing); assert.equal(s.music_start_count,0);
    assert.equal(s.music_volume,.5); assert.equal(s.sfx_volume,.7);
    assert.equal((await command(p,'cue','select')).accepted,false);
    const before=await observation(p);
    assert(before.contexts.length===1 && before.starts.length===0 && before.contexts.every(c=>c.rms===0));
    assert.equal(before.activation.ever,false,'No browser user activation should precede trusted input');
    assert(before.contexts.every(c=>c.state==='suspended'),'Strict autoplay gate must suspend the AudioContext before activation');
    report.audio_observations.push({name:'before-gesture',...before});
    await evaluate(p,"document.dispatchEvent(new PointerEvent('pointerup',{bubbles:true}))");
    assert.equal((await state(p)).unlocked,false);
    await p.mouse.click(120,120);
    s=await until(p,()=>{window.ch07ReviewCommand('snapshot');let s=JSON.parse(window.ch07ReviewState);return s.unlocked&&s.music_playing&&s.music_position>0;});
    assert.equal(s.music_start_count,1); await audio(p,'music-after-trusted-mouse',true);
  });
  await scenario('continuous music across scene and independent controls',async()=>{
    const before=await state(p);
    assert.equal((await command(p,'transition')).accepted,true);
    const after=await until(p,()=>{window.ch07ReviewCommand('snapshot');let s=JSON.parse(window.ch07ReviewState);return s.scene==='OtherScreen';});
    assert.equal(after.music_start_count,1); assert(after.music_position>=before.music_position);
    assert.equal((await command(p,'music_volume',.31)).accepted,true);
    assert.equal((await command(p,'sfx_volume',.62)).accepted,true);
    assert.equal((await command(p,'music_mute',true)).accepted,true); await audio(p,'music-bus-muted',false);
    const cue=await command(p,'cue','keepsake_reward'); assert(cue.accepted&&cue.sfx_playing); assert.equal(cue.sfx_play_count,1);
    assert.equal((await command(p,'cue','select')).accepted,false); await audio(p,'sfx-audible-with-music-muted',true);
    await until(p,()=>{window.ch07ReviewCommand('snapshot');return !JSON.parse(window.ch07ReviewState).sfx_playing;});
    assert.equal((await state(p)).sfx_play_count,1); await audio(p,'no-queued-sfx',false);
    assert.equal((await command(p,'sfx_mute',true)).accepted,true);
    assert.equal((await command(p,'cue','select')).accepted,false);
    assert.equal((await command(p,'music_mute',false)).accepted,true); await audio(p,'music-unmuted-with-sfx-muted',true);
    assert.equal((await state(p)).music_start_count,1);
    const pref=await p.evaluate(key=>JSON.parse(localStorage.getItem(key)),key);
    assert.deepEqual(pref,{version:1,music_volume:.31,sfx_volume:.62,music_muted:false,sfx_muted:true});
    assert.equal(await evaluate(p,"localStorage.getItem('ch07-unrelated')"),'unrelated fixture');
    assert.equal(await evaluate(p,"indexedDB.databases().then(d=>d.some(x=>x.name==='cozy-home-saves'))"),false);
  });
  await scenario('visibility bridge hide/show with no restart or queued cue',async()=>{
    assert.equal((await command(p,'sfx_mute',false)).accepted,true);
    assert.equal((await command(p,'cue','keepsake_reward')).accepted,true);
    // Headless shell doesn't hide pages on tab switch. Simulate only the DOM
    // visibility input, not the engine state or trusted gesture; separately
    // test a genuine pagehide event on navigation below.
    await p.evaluate(()=>{Object.defineProperty(document,'visibilityState',{configurable:true,get:()=> 'hidden'});document.dispatchEvent(new Event('visibilitychange'));});
    const hidden=await state(p); assert(!hidden.visible&&hidden.music_paused&&!hidden.sfx_playing);
    assert.equal((await command(p,'cue','select')).accepted,false);
    await audio(p,'visibility-paused',false);
    const paused=await state(p); assert(Math.abs(paused.music_position-hidden.music_position)<.15);
    await p.evaluate(()=>{delete document.visibilityState;document.dispatchEvent(new Event('visibilitychange'));});
    const shown=await state(p); assert(shown.visible&&shown.music_paused&&!shown.unlocked&&shown.music_start_count===1);
    assert.equal((await command(p,'cue','select')).accepted,false);
    await evaluate(p,"document.dispatchEvent(new PointerEvent('pointerup',{bubbles:true}))");
    assert.equal((await state(p)).unlocked,false);
    await p.mouse.click(120,120);
    const resumed=await state(p); assert(resumed.unlocked&&!resumed.music_paused&&resumed.music_start_count===1);
    await audio(p,'visibility-resumed-after-new-trusted-gesture',true); assert.equal((await state(p)).sfx_play_count,2);
  });
  await scenario('actual navigation pagehide plus reload preferences and new unlock',async()=>{
    assert.equal((await command(p,'music_mute',true)).accepted,true);
    assert.equal((await command(p,'sfx_mute',true)).accepted,true);
    await p.evaluate(()=>window.addEventListener('pagehide',()=>{
      window.ch07ReviewCommand('snapshot');sessionStorage.setItem('ch07PagehideEvidence',window.ch07ReviewState);
    }));
    await p.goto(`${url}/blank.html`);
    const hidden=await p.evaluate(()=>JSON.parse(sessionStorage.getItem('ch07PagehideEvidence')));
    assert(hidden&&!hidden.visible&&!hidden.unlocked&&hidden.music_paused&&!hidden.sfx_playing);
    await p.goto(url); await waitReady(p);
    const s=await state(p); assert(s.configured&&!s.music_playing&&!s.unlocked); assert.equal(s.music_volume,.31);assert.equal(s.sfx_volume,.62);assert(s.music_muted&&s.sfx_muted);
    assert.equal((await command(p,'cue','select')).accepted,false);
    assert.equal(await evaluate(p,"localStorage.getItem('ch07-unrelated')"),'unrelated fixture');
    assert.equal(await evaluate(p,"indexedDB.databases().then(d=>d.some(x=>x.name==='cozy-home-saves'))"),false);
  });
  await desktop.context.close();
  await scenario('trusted emulated mobile touch and loop source settings',async()=>{
    const {context,page}=await openContext({viewport:{width:390,height:844},isMobile:true,hasTouch:true,deviceScaleFactor:2});
    assert.equal((await state(page)).unlocked,false);
    await page.touchscreen.tap(120,120);
    await until(page,()=>{window.ch07ReviewCommand('snapshot');let s=JSON.parse(window.ch07ReviewState);return s.unlocked&&s.music_playing&&s.music_position>0;});
    await audio(page,'music-after-trusted-touch',true);
    const obs=await observation(page);
    const loops=obs.starts.filter(s=>s.duration>79&&s.duration<81);
    assert.equal(loops.length,0,'Theme must use the Godot stream mixer, not the Web sample restart backend');
    await command(page,'seek_near_seam');
    const end=await until(page,()=>{window.ch07ReviewCommand('snapshot');const s=JSON.parse(window.ch07ReviewState);return s.music_position>79.1&&s.music_position<80;});
    await audio(page,'music-near-end-before-wrap',true);
    const wrapped=await until(page,()=>{window.ch07ReviewCommand('snapshot');const s=JSON.parse(window.ch07ReviewState);return s.music_position<1&&s.music_playing;});
    assert.equal(wrapped.music_start_count,1); await audio(page,'music-after-wrap',true);
    report.loop_positions={before:end.music_position,after:wrapped.music_position,start_count:wrapped.music_start_count};
    await context.close();
  });
  await scenario('corrupt and blocked preference storage remain playable',async()=>{
    let c=await openContext({},'corrupt'); let s=await state(c.page);
    assert(!s.persistence_available&&s.persistence_error==='invalid_preferences'&&s.music_volume===.5);
    assert.equal(await c.page.evaluate(k=>localStorage.getItem(k),key),'not-json');
    assert.equal((await command(c.page,'music_volume',.4)).accepted,true);
    assert.equal((await state(c.page)).persistence_available,true); await c.context.close();
    c=await openContext({},'blocked');s=await state(c.page);
    assert(!s.persistence_available&&s.persistence_error==='read_failed');
    const result=await command(c.page,'sfx_volume',.2); assert(!result.accepted&&result.sfx_volume===.2&&!result.persistence_available&&result.persistence_error==='write_failed');
    await c.page.mouse.click(120,120); await audio(c.page,'music-with-blocked-storage',true); await c.context.close();
  });
  assert.deepEqual(browserErrors,[]);
  report.seconds = Math.round(performance.now()-begin)/1000;
  report.visibility_evidence='Injected document.visibilityState + DOM visibilitychange for hide/show in headless shell; independently observed genuine pagehide on same-origin navigation. Physical foreground/background and OS audio interruption remain device gates.';
  report.status='passed';
} catch(error) { report.error=String(error.stack??error); process.exitCode=1; }
finally { await browser?.close(); await new Promise(ok=>server.close(ok)); await writeFile(reportPath,JSON.stringify(report,null,2)+'\n'); console.log(JSON.stringify({status:report.status,scenarios:report.scenarios,error:report.error})); }
