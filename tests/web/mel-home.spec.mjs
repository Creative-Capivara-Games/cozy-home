import { expect } from '@playwright/test';
import { test } from './canvas-frames.mjs';
import { homeClip, homeLabelOptions, primaryMenuClip, tapOrClick } from './canvas-input.mjs';
import { melHome, playfield } from './portrait-fixture.mjs';
import { readSaveSlot } from './ch02-storage.mjs';

test.skip(!melHome || Boolean(process.env.HOSTING_URL), 'Local Mel save and room integration');

test('Mel keeps finishes, rug turns and undo across the inventory and reload', async ({ page, visual, isMobile }) => {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  page.on('console', message => {
    if (message.type() === 'error' && /SCRIPT ERROR|ERROR:/.test(message.text())) errors.push(message.text());
  });
  const checkLabel = (text, x, y, width, height) => visual.labels([text], [], 'por', {
    clip: homeClip(page, x, y, width, height),
  });
  const rugActions = async () => {
    await checkLabel('Tapete', 85, -145, 171, 45);
    await checkLabel('Girar', -169, -69, 151, 38);
  };
  const read = async () => JSON.parse(await readSaveSlot(page));
  const open = async label => {
    await page.goto('/');
    await page.waitForURL('**/versions/*/index.html');
    const menu = await visual.labels([label], [label], 'por', { clip: primaryMenuClip(page) });
    await tapOrClick(page, isMobile, menu(label));
    const labels = ['Ver sala', 'Guardados', 'Vila'];
    await visual.labels(labels, [], 'por', homeLabelOptions(page, labels));
  };
  await open('Novo jogo');
  const { x, y, width, height } = playfield(page);
  const unit = Math.min(width / 360, height / 640);
  const tap = async (dx, offset) => {
    await tapOrClick(page, isMobile, { x: x + width / 2 + dx * unit, y: y + offset });
    await visual.paint();
  };
  const room = (dx, dy) => tap(dx, height / 2 + (dy - 77) * unit);
  const tray = (dx, dy) => tap(dx, height - dy * unit);
  const initial = await read();
  await room(-70, 9);
  await checkLabel('Personalizar', -115, -68, 102, 38);
  await tray(110, 48);
  await tray(129, 34);
  await checkLabel('Aplicar', -105, -214, 90, 38);
  expect(await read()).toEqual(initial);
  await tray(118, 194);
  await expect.poll(async () => (await read()).mel.finishes).toEqual({ sofa: 'lilac' });
  await room(0, 80);
  await rugActions();
  await tray(90, 48);
  await expect.poll(async () => (await read()).mel.turns).toEqual({ rug: 1 });
  await tray(-90, 48);
  await expect.poll(async () => (await read()).mel.positions.rug).toBeUndefined();
  await tap(88, 32 * unit);
  await expect.poll(async () => (await read()).mel.positions.rug).toBeDefined();
  const decorated = await read();
  expect(decorated.mel.turns.rug).toBe(1);
  await tray(116, 132);
  await expect.poll(async () => (await read()).mel.positions).toEqual({});
  await tap(88, 32 * unit);
  await expect.poll(async () => (await read()).mel).toEqual(decorated.mel);
  const saved = await read();
  await open('Continuar');
  expect(await read()).toEqual(saved);
  await room(0, 80);
  await rugActions();
  expect(errors).toEqual([]);
});
