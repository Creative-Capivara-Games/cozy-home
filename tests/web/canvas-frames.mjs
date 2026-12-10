import { expect, test } from '@playwright/test';
import { screenshotColorBounds } from './screenshot-bounds.mjs';

const elapsed = start => Math.round(performance.now() - start);

export async function withCanvasFrames({ page }, use, info) {
  const captures = [];
  const stages = [];
  let client;

  async function session() {
    client ??= await page.context().newCDPSession(page);
    return client;
  }

  async function paint() {
    // Let the input handler, Godot's frame and the browser compositor run.
    await page.locator('canvas').evaluate(() =>
      new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
  }

  async function capture(clip = { x: 0, y: 0, ...page.viewportSize() }) {
    const cdp = await session();
    const start = performance.now();
    const entry = { clip, captureMs: 0 };
    captures.push(entry);
    try {
      const { data } = await cdp.send('Page.captureScreenshot', {
        format: 'png',
        optimizeForSpeed: true,
        clip: { ...clip, scale: 1 },
      });
      const png = Buffer.from(data, 'base64');
      expect([png.readUInt32BE(16), png.readUInt32BE(20)], 'Capture dimensions in CSS pixels')
        .toEqual([clip.width, clip.height]);
      return png;
    } finally {
      entry.captureMs = elapsed(start);
    }
  }

  async function step(name, run) {
    return test.step(name, async () => {
      const start = performance.now();
      const firstCapture = captures.length;
      try {
        return await run();
      } finally {
        stages.push({ name, ms: elapsed(start), firstCapture, captures: captures.length - firstCapture });
      }
    });
  }

  async function bounds(name, colors, { clip, absent = [], matchesFrame = () => true } = {}) {
    return step(name, async () => {
      await paint();
      const probes = [...colors, ...absent];
      let frame;
      await expect.poll(async () => {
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
      }, { message: 'Expected the visible game areas for ' + colors.map(hex => '#' + hex).join(', ') }).toEqual([]);
      return frame;
    });
  }

  try {
    await use({ session, paint, capture, step, bounds });
  } finally {
    if (client) await client.detach();
    if (stages.length) {
      console.log('Gameplay frames:', JSON.stringify({ stages, captures: captures.length }));
      await info.attach('canvas-frame-timings', {
        body: JSON.stringify({ stages, captures }, null, 2),
        contentType: 'application/json',
      });
    }
  }
}
