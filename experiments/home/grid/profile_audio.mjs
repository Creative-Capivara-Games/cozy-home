// Local diagnostic for the packed study. Count empty render quanta in the
// pinned Godot worklet while Chromium sends a continuous touch drag.
import assert from 'node:assert/strict';
import { chromium } from 'playwright';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const file = process.argv[2];
const level = Number(process.argv[3] ?? 20);
assert(file && [0, 10, 20, 30].includes(level), 'Usage: node profile_audio.mjs PACKED_STUDY.html [0|10|20|30]');
const browser = await chromium.launch({ args: ['--enable-unsafe-swiftshader'] });
try {
  const page = await browser.newPage({
    viewport: { width: 390, height: 844 }, hasTouch: true, isMobile: true,
  });
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  page.on('console', message => {
    if (message.type() === 'error') errors.push(message.text());
  });
  await page.addInitScript(() => {
    // Only this browser context observes the worklet. Never write the
    // instrumented code into a deliverable or modify the engine on disk.
    const load = AudioWorklet.prototype.addModule;
    AudioWorklet.prototype.addModule = function (url, options) {
      const prefix = 'data:text/javascript;base64,';
      if (typeof url === 'string' && url.startsWith(prefix)) {
        const source = atob(url.slice(prefix.length));
        const missing = "// this.port.postMessage('Output buffer has not enough frames! Skipping output frame.');";
        if (source.includes(missing)) {
          const probe = source.replace(missing, 'this.missed = (this.missed || 0) + 1;')
            .replace('this.output.read(this.output_buffer);', `
              this.output.read(this.output_buffer);
              if (!this.reported || currentTime - this.reported >= 0.1) {
                this.reported = currentTime;
                this.port.postMessage({ cmd: 'audio-probe', time: currentTime,
                  misses: this.missed || 0, rate: sampleRate, samples: this.output.buffer.length,
                  peak: this.output_buffer.reduce((p, s) => Math.max(p, Math.abs(s)), 0) });
              }`);
          url = prefix + btoa(probe);
        }
      }
      return load.call(this, url, options);
    };
    window.audioReports = [];
    window.AudioWorkletNode = class extends AudioWorkletNode {
      constructor(...args) {
        super(...args);
        this.port.addEventListener('message', event => {
          if (event.data?.cmd !== 'audio-probe') return;
          event.stopImmediatePropagation();
          window.audioReports.push(event.data);
        });
      }
    };
  });
  await page.goto(pathToFileURL(resolve(file)).href);
  await page.waitForFunction(() => document.querySelector('#cozy-rotate'));
  if (level !== 20) await page.touchscreen.tap(35 + 64 * level / 10, 39);
  await page.touchscreen.tap(31, 802);
  await page.waitForFunction(() => window.audioReports.some(report => report.peak > 0));
  const session = await page.context().newCDPSession(page);
  const touch = (type, x, y) => session.send('Input.dispatchTouchEvent', {
    type, touchPoints: type === 'touchEnd' ? [] : [{ x, y, id: 0 }],
  });
  await touch('touchStart', 190, 556);
  const start = await page.evaluate(() => window.audioReports.at(-1));
  for (let i = 0; i < 120; ++i) {
    await touch('touchMove', 194 + 94 * Math.sin(i * 0.14), 558 + 85 * Math.sin(i * 0.21));
  }
  await touch('touchEnd');
  const count = await page.evaluate(() => window.audioReports.length);
  await page.waitForFunction(n => window.audioReports.length > n, count);
  const reports = await page.evaluate(() => window.audioReports);
  const end = reports.at(-1);
  assert.deepEqual(errors, []);
  assert(reports.some(r => r.time > start.time && r.peak > 0), 'Expected audible samples during the drag');
  console.log({ level, seconds: end.time - start.time, rate: end.rate, samples: end.samples,
    missedBlocks: end.misses - start.misses });
} finally {
  await browser.close();
}
