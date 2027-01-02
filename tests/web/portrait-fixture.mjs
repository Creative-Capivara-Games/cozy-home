import { existsSync } from 'node:fs';
import { expect } from '@playwright/test';

// The protected tests also run on the pre-selection game. The mechanics
// fixture verifies all four new mask paths in the exact exported PCK.
export const hasLocalPaint = existsSync(new URL('../../assets/art/v02/cabinet_mask.svg', import.meta.url));
const controlsMarker = 'assets/ui/home/decorate.svg';
const melMarker = 'scenes/mel/menu_vignette.gd';
export const melHome = existsSync(new URL('../../' + melMarker, import.meta.url));
export const homeDock = existsSync(new URL('../../' + controlsMarker, import.meta.url));
const marker = 'assets/art/v02/sofa.svg';
export const portrait = existsSync(new URL('../../' + marker, import.meta.url));

// Hosted previews may be verified from a different main. Select their contract
// from the exact entry in the previously validated Godot directory.
const packedRuntime = new WeakMap();
function packedPresentation(pack) {
  let cursor = Number(pack.readBigUInt64LE(32));
  const count = pack.readUInt32LE(cursor);
  cursor += 4;
  let found = false, dock = false, mel = false;
  for (let i = 0; i < count; i++) {
    const length = pack.readUInt32LE(cursor);
    cursor += 4;
    const path = pack.toString('utf8', cursor, cursor + length).replace(/\0+$/, '').replace(/^res:\/\//, '');
    if (path === marker + '.import') found = true;
    if (path === melMarker || path === melMarker + '.remap') mel = true;
    if (path === controlsMarker + '.import') dock = true;
    cursor += length + 36;
  }
  expect(cursor).toBeLessThanOrEqual(pack.length);
  if (!process.env.HOSTING_URL) expect(dock, 'Packed Home controls match the checkout').toBe(homeDock && !melHome);
  if (!process.env.HOSTING_URL) expect(mel, 'Packed Mel home matches the checkout').toBe(melHome);
  return { found, dock, mel };
}

export const hasPackedMelHome = pack => packedPresentation(pack).mel;
export const hasPackedHomeDock = pack => packedPresentation(pack).dock;

export function usePackedPresentation(page, pack) {
  const { found } = packedPresentation(pack);
  if (!process.env.HOSTING_URL) expect(found, 'Packed portrait art matches the checkout').toBe(portrait);
  packedRuntime.set(page, found);
}

export const isPortraitGame = page => packedRuntime.get(page) ?? portrait;

export function gameArea(frame, vertical = portrait) {
  const { width, height } = frame;
  const w = !vertical || width <= height * 0.72 ? width : Math.floor(height * 9 / 16);
  return { x: Math.floor((width - w) / 2), y: 0, width: w, height };
}

export const playfield = page => gameArea(page.viewportSize(), isPortraitGame(page));

// The hosted check uses the packed game's presentation, including when
// the trusted verifier and the preview come from different branches.
export async function expectPortraitCanvas(page) {
  if (!isPortraitGame(page)) return;
  const expected = playfield(page);
  expect(expected.height).toBeGreaterThan(expected.width);
  const canvas = page.locator('canvas');
  await expect(canvas).toHaveJSProperty('inert', false);
  expect(await canvas.boundingBox(), 'Portrait playfield centered within the browser').toEqual(expected);
}

export async function expectRotationPrompt(page) {
  const prompt = page.locator('#cozy-rotate');
  await expect(prompt).toBeVisible();
  await expect(prompt).toContainText('Gire o celular para continuar');
  await expect(page.locator('canvas')).toHaveJSProperty('inert', true);
  expect(await prompt.evaluate(element =>
    document.elementFromPoint(innerWidth / 2, innerHeight / 2) === element
  ), 'The rotation prompt covers the game and receives touch input').toBe(true);
}

// Perform the actual orientation change while a gesture is in flight, then
// recover the same screen in portrait before releasing the old finger.
export async function resumePortrait(page, size = { width: 390, height: 844 }) {
  if (!isPortraitGame(page)) return;
  await expectRotationPrompt(page);
  await page.setViewportSize(size);
  await expect(page.locator('#cozy-rotate')).toBeHidden();
  await expect(page.locator('canvas')).toHaveJSProperty('inert', false);
}
