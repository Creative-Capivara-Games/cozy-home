// Local diagnostic adapted from study/surface-grids 2eb6177. The observer
// only runs in this browser context. No export files are changed.
import { expect } from '@playwright/test';
import { test } from '../../tests/web/canvas-frames.mjs';
import { toggleTray } from '../../tests/web/canvas-input.mjs';
import { readSaveSlot } from '../../tests/web/ch02-storage.mjs';
import { gridFloorAnchor, pointerForAnchor } from '../../tests/web/room-geometry-fixture.mjs';

// Select the study's 1x sample density explicitly when comparing it with
// the project's 2x mobile profile. Both observe a 390 x 844 CSS viewport.
const dpr = Number(process.env.AUDIO_DPR ?? 2);
test.use({ deviceScaleFactor: dpr });

// Prepare the loopback server's immutable gzip cache without warming any
// browser context. This probe measures gameplay, not cold transport.
test.beforeAll(async ({ request }) => {
  const info = await (await request.get('/build-info.json')).json();
  for (const ext of ['wasm', 'pck']) {
    const response = await request.get('/' + info.entrypoint.replace(/html$/, ext),
      { headers: { 'Accept-Encoding': 'gzip' } });
    expect(response.ok()).toBe(true);
    await response.dispose();
  }
});

const cpuRate = Number(process.env.AUDIO_CPU_RATE ?? 1);
if (![1, 4, 8].includes(cpuRate)) throw new Error('Expected a CPU rate of 1, 4 or 8');
const route = process.env.AUDIO_ROUTE ?? 'sweep';
if (!['sweep', 'within', 'mute'].includes(route)) throw new Error('Unknown route');
const moves = Number(process.env.AUDIO_MOVES ?? 120);
if (![60, 120].includes(moves)) throw new Error('Expected 60 or 120 moves');
test(route === 'mute' ? 'measure mute and resume in Settings' : `observe Web audio during ${moves} Home touch moves (${route})`, async ({ page, visual }) => {
  const errors = [];
  page.on('pageerror', e => errors.push(e.message));
  page.on('console', e => { if (e.type() === 'error') errors.push(e.text()); });
  const info = await (await page.request.get('/build-info.json')).json();
  const path = '/' + info.entrypoint.replace(/html$/, 'audio.worklet.js');
  const source = await (await page.request.get(path)).text();
  const marker = "// this.port.postMessage('Output buffer has not enough frames! Skipping output frame.');";
  expect(source).toContain(marker);
  expect(source).toContain('this.output.write(p_data);');
  const observeMute = route === 'mute';
  const body = source.replace(marker, 'this.missed = (this.missed || 0) + 1; this.gap = (this.gap || 0) + 1;')
      .replace('this.output.write(p_data);', `
        this.output.write(p_data);
        if (this.lastChunk !== undefined) {
          this.maxRefill = Math.max(this.maxRefill || 0, currentTime - this.lastChunk);
        }
        this.lastChunk = currentTime;`)
      .replace('this.output.read(this.output_buffer);', `
        this.output.read(this.output_buffer);
        if (${observeMute}) {
          const audible = this.output_buffer.some(value => Math.abs(value) > 0.0001);
          if (audible !== this.audible) {
            this.audible = audible;
            this.port.postMessage({ cmd: 'audio-change', time: currentTime, audible });
          }
        }
        this.maxGap = Math.max(this.maxGap || 0, this.gap || 0);
        this.gap = 0;
        if (!this.reported || currentTime - this.reported >= 0.1) {
          this.reported = currentTime;
          this.port.postMessage({ cmd: 'audio-probe', time: currentTime,
            maxRefill: this.maxRefill || 0, channels: output.length, misses: this.missed || 0, maxGap: this.maxGap, rate: sampleRate, samples: this.output.buffer.length,
            peak: this.output_buffer.reduce((p, s) => Math.max(p, Math.abs(s)), 0) });
          this.maxGap = 0;
          this.maxRefill = 0;
        }`);
  await page.addInitScript(({ path, body }) => {
    const addModule = AudioWorklet.prototype.addModule;
    AudioWorklet.prototype.addModule = function (url, ...args) {
      if (new URL(url, location.href).pathname !== path) return addModule.call(this, url, ...args);
      const instrumented = URL.createObjectURL(new Blob([body], { type: 'application/javascript' }));
      window.audioObserved = true;
      return addModule.call(this, instrumented, ...args).finally(() => URL.revokeObjectURL(instrumented));
    };
    window.audioReports = [];
    window.audioChanges = [];
    window.addEventListener('pointerup', event => {
      if (event.isTrusted && window.audioClock) window.lastTap = window.audioClock.currentTime;
    }, true);
    // Count WebGL clears as a rendering proxy, not as rendered frames.
    window.glClears = 0;
    const clear = WebGL2RenderingContext.prototype.clear;
    WebGL2RenderingContext.prototype.clear = function (...args) {
      window.glClears++;
      return clear.apply(this, args);
    };
    window.AudioWorkletNode = class extends AudioWorkletNode {
      constructor(...args) {
        super(...args);
        this.port.addEventListener('message', event => {
          if (event.data?.cmd === 'audio-change') {
            event.stopImmediatePropagation();
            window.audioClock = this.context;
            window.audioChanges.push(event.data);
            return;
          }
          if (event.data?.cmd !== 'audio-probe') return;
          event.stopImmediatePropagation();
          window.audioReports.push(event.data);
        });
      }
    };
  }, { path, body });
  await page.goto('/');
  await page.waitForURL('**/' + info.entrypoint);
  if (observeMute) {
    const menu = await visual.labels(['Configurações'], [], 'por',
      { clip: { x: 48, y: 454, width: 294, height: 117 } });
    const settings = menu('Configurações');
    await page.touchscreen.tap(settings.x, settings.y);
    const labels = await visual.labels(['Música'], [], 'por',
      { clip: { x: 26, y: 250, width: 128, height: 165 } });
    const { y } = labels('Música');
    await page.waitForFunction(() => window.audioChanges.at(-1)?.audible);
    const delays = [];
    for (const audible of [false, true]) {
      const before = await page.evaluate(() => window.audioChanges.length);
      await page.touchscreen.tap(300, y);
      await page.waitForFunction(({ before, audible }) => {
        const last = window.audioChanges.at(-1);
        return window.audioChanges.length > before && last.audible === audible
          && last.time >= window.lastTap && window.audioClock.currentTime - last.time > 0.2;
      }, { before, audible }, { timeout: 5000 });
      delays.push(await page.evaluate(() => 1000 * (window.audioChanges.at(-1).time - window.lastTap)));
    }
    expect(errors).toEqual([]);
    console.log('Audio observation', JSON.stringify({ contentChecksum: info.contentChecksum, dpr, route,
      muteMs: delays[0], resumeMs: delays[1] }));
    return;
  }
  const find = await visual.labels(['Novo jogo'], ['Novo jogo'], 'por', {
    clip: { x: 95, y: 369, width: 200, height: 43 },
  });
  const play = find('Novo jogo');
  await page.touchscreen.tap(play.x, play.y);
  await expect.poll(async () => typeof await readSaveSlot(page)).toBe('string');
  await toggleTray(page, visual, true, true);
  const clip = { x: 10, y: 744, width: 70, height: 79 };
  const { matches: [grip] } = await visual.bounds('Locate sofa in the first drawer slot', ['ed806d'], { clip });
  expect(await page.evaluate(() => window.audioObserved)).toBe(true);
  await expect.poll(() => page.evaluate(() => window.audioReports.some(report => report.peak > 0))).toBe(true);
  // Apply the same renderer slowdown to idle playback and dragging.
  // The context is discarded after the observation.
  const client = await visual.session();
  if (cpuRate !== 1) await client.send('Emulation.setCPUThrottlingRate', { rate: cpuRate });
  // Measure stationary playback on the worklet clock. This interval
  // measures idle audio only and is independent of game readiness.
  const stationary = await page.evaluate(() => window.audioReports.at(-1));
  await page.waitForFunction(t => window.audioReports.at(-1).time >= t + 3, stationary.time);
  const idle = await page.evaluate(() => window.audioReports.at(-1));
  const touch = (type, point) => client.send('Input.dispatchTouchEvent', {
    type, touchPoints: point ? [{ ...point, id: 0 }] : [],
  });
  await touch('touchStart', { x: clip.x + grip.left + grip.width / 2, y: clip.y + grip.top + grip.height / 2 });
  const start = await page.evaluate(() => ({ ...window.audioReports.at(-1), clears: window.glClears }));
  for (let i = 0; i < moves; i++) {
    const col = route === 'within' || i === moves - 1 ? 14 : 2 * Math.round(9 + 8 * Math.sin(i * .14));
    const row = route === 'within' || i === moves - 1 ? 40 : 2 * Math.round(10 + 9 * Math.sin(i * .21));
    const point = pointerForAnchor(page, gridFloorAnchor(col, row, 'sofa'), { x: 0, y: 0 }, 'sofa', true);
    if (route === 'within') point.x += i % 2 ? 2 : -2;
    await touch('touchMove', point);
  }
  const count = await page.evaluate(() => window.audioReports.length);
  await page.waitForFunction(n => window.audioReports.length > n, count);
  const reports = await page.evaluate(t => window.audioReports.filter(r => r.time > t), start.time);
  const clears = await page.evaluate(() => window.glClears) - start.clears;
  await touch('touchEnd');
  if (cpuRate !== 1) await client.send('Emulation.setCPUThrottlingRate', { rate: 1 });
  await expect.poll(async () => JSON.parse(await readSaveSlot(page)).grid?.sofa)
    .toEqual({ surface_id: 'floor', column: 14, row: 40 });
  expect(errors).toEqual([]);
  expect(reports.some(r => r.peak > 0)).toBe(true);
  const end = reports.at(-1);
  const maxRefillMs = Math.max(...reports.map(r => r.maxRefill)) * 1000;
  expect(maxRefillMs).toBeGreaterThan(0);
  const capacityMs = 1000 * end.samples / end.channels / end.rate;
  console.log('Audio observation', JSON.stringify({ contentChecksum: info.contentChecksum, dpr, moves, route, clears,
    cpuRate, capacityMs, maxRefillMs,
    idleSeconds: idle.time - stationary.time, idleMisses: idle.misses - stationary.misses,
    seconds: end.time - start.time, rate: end.rate, samples: end.samples, reports: reports.length,
    maxGap: Math.max(...reports.map(r => r.maxGap)), peak: Math.max(...reports.map(r => r.peak)), missedBlocks: end.misses - start.misses }));
});
