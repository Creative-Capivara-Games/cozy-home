import { delayNextCapture } from './capture-stress.mjs';
import { expect } from '@playwright/test';
import { test } from './canvas-frames.mjs';

const fixture = `<!doctype html><meta name="viewport" content="width=device-width, initial-scale=1">
<style>body { margin: 0; } canvas { display: block; width: 100vw; height: 100vh; }</style>
<canvas id="canvas"></canvas>
<script>
  const canvas = document.querySelector('canvas');
  function render() {
    canvas.width = innerWidth * devicePixelRatio;
    canvas.height = innerHeight * devicePixelRatio;
    const ctx = canvas.getContext('2d');
    ctx.scale(devicePixelRatio, devicePixelRatio);
    ctx.fillStyle = '#ffffff';
    ctx.fillRect(0, 0, innerWidth, innerHeight);
    ctx.fillStyle = '#347155';
    ctx.fillRect(20, 20, 60, 40);
    ctx.fillStyle = '#000000';
    ctx.font = 'bold 26px Arial';
    ctx.fillText('Capture test', 20, 105);
  }
  addEventListener('resize', render);
  render();
</script>`;

test('slow canonical observations keep CSS coordinates across resize and reload', async ({ page, visual }) => {
  const path = '**/__cozy_capture_fixture__';
  await page.route(path, route => route.fulfill({ contentType: 'text/html', body: fixture }));
  await page.goto('/__cozy_capture_fixture__');

  const delayed = await delayNextCapture(visual);
  const slow = await visual.bounds('Accept a matching frame even when CDP exceeds five seconds', ['347155']);
  expect(slow.matches[0]).toMatchObject({ left: 20, top: 20, width: 60, height: 40 });
  expect(delayed()).toBeGreaterThan(5_000);

  await page.setViewportSize({ width: 844, height: 390 });
  await page.reload();
  const clip = { x: 10, y: 70, width: 230, height: 50 };
  const labels = await visual.labels(['Capture test'], [], 'eng', { clip });
  const point = labels('Capture test');
  expect(point.x).toBeGreaterThan(20);
  expect(point.x).toBeLessThan(210);
  expect(point.y).toBeGreaterThan(78);
  expect(point.y).toBeLessThan(110);

  const current = await visual.bounds('The session survives reload and resize', ['347155']);
  expect(current.clip).toEqual({ x: 0, y: 0, width: 844, height: 390 });
  expect(current.matches[0]).toMatchObject({ left: 20, top: 20, width: 60, height: 40 });
});
