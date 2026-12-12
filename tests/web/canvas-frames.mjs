import { setTimeout as delay } from 'node:timers/promises';
import { expect, test as base } from '@playwright/test';
import { canvasLabels } from './canvas-input.mjs';
import { screenshotColorBounds } from './screenshot-bounds.mjs';

const elapsed = start => Math.round(performance.now() - start);

export async function withCanvasFrames({ page }, use, info) {
  const captures = [];
  const stages = [];
  let client;
  let last;
  let capturePending = false;
  let ending = false;

  async function session() {
    client ??= await page.context().newCDPSession(page);
    return client;
  }

  async function paint() {
    // Advance input and compositor work; the following visual assertion confirms the actual frame.
    await page.locator('canvas').evaluate(() =>
      new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
  }

  async function capture(clip, diagnostic = false) {
    if (ending && !diagnostic) throw new Error('Canvas fixture is closing');
    const start = performance.now();
    const entry = { captureMs: 0 };
    captures.push(entry);
    capturePending = true;
    try {
      const cdp = await session();
      // Playwright's configured viewport can be stale while the browser is fullscreen.
      // CDP reports the current CSS layout viewport, independent of the backing-store DPR.
      const { cssLayoutViewport: viewport } = await cdp.send('Page.getLayoutMetrics');
      const region = clip ?? { x: 0, y: 0, width: viewport.clientWidth, height: viewport.clientHeight };
      entry.clip = region;
      if (ending && !diagnostic) throw new Error('Canvas fixture is closing');
      const { data } = await cdp.send('Page.captureScreenshot', {
        format: 'png',
        optimizeForSpeed: true,
        clip: { ...region, x: viewport.pageX + region.x, y: viewport.pageY + region.y, scale: 1 },
      });
      const png = Buffer.from(data, 'base64');
      expect([png.readUInt32BE(16), png.readUInt32BE(20)], 'Capture dimensions in CSS pixels')
        .toEqual([region.width, region.height]);
      last = { png, clip: region };
      return png;
    } finally {
      entry.captureMs = elapsed(start);
      capturePending = false;
    }
  }

  function lastFrame() {
    if (!last) throw new Error('No canvas frame has been captured');
    return last.png;
  }

  async function step(name, run) {
    return base.step(name, async () => {
      const start = performance.now();
      const firstCapture = captures.length;
      try {
        return await run();
      } finally {
        stages.push({ name, ms: elapsed(start), firstCapture, captures: captures.length - firstCapture });
      }
    });
  }

  // Budget additional observations of mismatching frames. An in-flight CDP observation
  // is governed by the scenario deadline; a matching frame never fails just because
  // the compositor took longer than the convergence budget.
  async function observe(message, deadline, sample) {
    const intervals = [100, 250, 500, 1_000]; // Same mismatch-poll pacing as Playwright.
    let attempt = 0;
    let problems;
    for (;;) {
      if (ending) throw new Error('Canvas fixture is closing');
      await paint();
      if (ending) throw new Error('Canvas fixture is closing');
      problems = await sample();
      if (!problems.length) return;
      const remaining = deadline - performance.now();
      if (remaining <= 0) break;
      await delay(Math.min(remaining, intervals[Math.min(attempt++, intervals.length - 1)]));
      if (performance.now() >= deadline) break;
    }
    expect(problems, message).toEqual([]);
  }

  function recordOcr(ms) {
    const entry = captures.at(-1);
    if (entry) {
      entry.ocrMs = (entry.ocrMs ?? 0) + ms;
      entry.ocrPasses = (entry.ocrPasses ?? 0) + 1;
    }
  }

  function labels(words, actions, language, options) {
    return step('Labels: ' + words.join(', '),
      () => canvasLabels(page, { capture, observe, recordOcr }, words, actions, language, options));
  }

  async function bounds(name, colors, { clip, absent = [], matchesFrame = () => true } = {}) {
    return step(name, async () => {
      const probes = [...colors, ...absent];
      let frame;
      await observe('Expected the visible game areas for ' + colors.map(hex => '#' + hex).join(', '),
        performance.now() + 5_000, async () => {
          const region = typeof clip === 'function' ? await clip() : clip;
          const png = await capture(region);
          const start = performance.now();
          const matches = screenshotColorBounds(png, probes);
          const missing = colors.filter((_, index) => matches[index].count <= 20).map(hex => 'Missing #' + hex);
          const unexpected = absent.filter((_, index) => matches[colors.length + index].count > 0);
          const problems = [...missing, ...unexpected.map(hex => 'Still visible #' + hex)];
          if (!missing.length && !matchesFrame(matches)) problems.push('Unexpected bounds');
          Object.assign(captures.at(-1), {
            scanMs: elapsed(start),
            pixels: Object.fromEntries(probes.map((hex, index) => ['#' + hex, matches[index].count])),
          });
          frame = { png, matches, clip: captures.at(-1).clip };
          return problems;
        });
      return frame;
    });
  }

  try {
    await use({ session, paint, capture, lastFrame, step, labels, bounds });
  } finally {
    ending = true;
    try {
      // Keep a canonical frame with the retained action trace. Never start another
      // capture after a timed-out in-flight command just to generate evidence.
      if (info.status !== info.expectedStatus) {
        if (last) await info.attach('last-canvas-frame', { body: last.png, contentType: 'image/png' });
        if (!capturePending && !page.isClosed() && await page.locator('canvas').count()) {
          try {
            await info.attach('failure-canvas', { body: await capture(undefined, true), contentType: 'image/png' });
          } catch (error) {
            await info.attach('failure-capture-error', { body: String(error), contentType: 'text/plain' });
          }
        }
      }
      if (captures.length || stages.length) {
        const summary = {
          stages, captures: captures.length,
          captureMs: captures.reduce((total, entry) => total + entry.captureMs, 0),
          ocrMs: captures.reduce((total, entry) => total + (entry.ocrMs ?? 0), 0),
          ocrPasses: captures.reduce((total, entry) => total + (entry.ocrPasses ?? 0), 0),
          longestCaptureMs: Math.max(0, ...captures.map(entry => entry.captureMs)),
        };
        console.log('Canvas timings:', JSON.stringify(summary));
        await info.attach('canvas-frame-timings', {
          body: JSON.stringify({ ...summary, captures }, null, 2),
          contentType: 'application/json',
        });
      }
    } finally {
      if (client && !page.isClosed()) await client.detach();
    }
  }
}

export const test = base.extend({ visual: withCanvasFrames });
