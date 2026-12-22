import { mechanicsSpriteBounds } from './mechanics-art-probes.mjs';
import { gameArea, portrait } from './portrait-fixture.mjs';
import assert from 'node:assert/strict';
import { existsSync } from 'node:fs';
import { expect } from '@playwright/test';
import { PNG } from 'playwright-core/lib/utilsBundle';
import { hasSurfaceGrid, logicalRoom } from './room-geometry-fixture.mjs';

const roomPath = 'assets/art/ch06/room/living_room.png';
const sofaPath = 'assets/art/ch06/visual_fits/sofa.png';
const shelfPath = 'assets/art/ch06/decoration/fixed_shelf.png';
const texturePaths = portrait
  ? ['wall', 'wall_mask', 'floor', 'sofa', 'sofa_mask', 'fixed_shelf'].map(name => 'assets/art/v02/' + name + '.svg')
  : [roomPath, sofaPath, shelfPath];
const hasAzulejo = existsSync(new URL('../../scenes/home/azulejo.svg', import.meta.url));

export const hasCameraArt = portrait || existsSync(new URL('../../' + roomPath, import.meta.url));

export function assertPackedCameraArt(pack) {
  let cursor = Number(pack.readBigUInt64LE(32));
  const count = pack.readUInt32LE(cursor);
  cursor += 4;
  const seen = new Set();
  for (let i = 0; i < count; i++) {
    const bytes = pack.readUInt32LE(cursor);
    cursor += 4;
    const path = pack.toString('utf8', cursor, cursor + bytes)
      .replace(/\0+$/, '').replace(/^res:\/\//, '');
    if (texturePaths.some(texture => path === texture + '.import')) seen.add(path);
    cursor += bytes + 36;
  }
  assert(cursor <= pack.length, 'Expected verified Godot pack directory');
  const expected = hasCameraArt ? texturePaths.map(texture => texture + '.import') : [];
  expect([...seen].sort(), 'Packed camera and furniture textures match the checked-out runtime').toEqual(expected.sort());
}

function screenBounds(image, clip, predicate) {
  const { data, width, height } = image;
  let left = width, top = height, right = -1, bottom = -1, count = 0;
  for (let y = Math.max(0, Math.floor(clip.top)); y < Math.min(height, Math.ceil(clip.bottom)); y++) {
    for (let x = Math.max(0, Math.floor(clip.left)); x < Math.min(width, Math.ceil(clip.right)); x++) {
      const i = (y * width + x) * 4;
      if (!predicate(data[i], data[i + 1], data[i + 2])) continue;
      count++;
      left = Math.min(left, x);
      top = Math.min(top, y);
      right = Math.max(right, x);
      bottom = Math.max(bottom, y);
    }
  }
  return { left, top, width: right - left + 1, height: bottom - top + 1, count };
}

const blueTile = (r, g, b) => r < 115 && g > r + 18 && b > g + 5 && b > 100;
const floorSeam = (r, g, b) => r >= 30 && r < 90 && g > 15 && g < 50 && b > 10 && b < 50;
// Screen antialiasing between the petrol button and its peach focus ring
// makes muted teal pixels. The authored window corners are warmer.
const windowFrame = portrait ? (r, g, b) => r === 85 && g === 170 && b === 162
  : (r, g, b) => r < 126 && g >= r + 13 && g >= b + 5
  && (!hasAzulejo || (b < 86 && g >= b + 12));
const wood = (r, g, b) => r === 180 && g === 106 && b === 69;
const shelfPaint = portrait ? wood : (r, g, b) => r === 205 && g === 65 && b === 18;
const sofaPaint = portrait ? (r, g, b) => r === 237 && g === 128 && b === 109
  : (r, g, b) => r === 166 && g === 147 && b === 61;

function strongestRow(image, start, predicate) {
  const { width, height } = image;
  let best = { count: 0 };
  for (let y = start; y < height; y++) {
    const next = screenBounds(image, { left: 0, right: width, top: y, bottom: y + 1 }, predicate);
    if (next.count > best.count) best = next;
  }
  return best;
}

export function cameraArtBounds(png, fit, probes) {
  const image = PNG.sync.read(png);
  const game = gameArea(image);
  const minimumRoomWidth = Math.min(game.width, game.height * 4 / 3);
  // The blue tiles near raster row 184 form a stronger horizontal band than
  // the window glass. The continuous dark seam at row 253 occurs beneath it.
  // The new baseboard spans the wall immediately above the floor. Find
  // the last continuous row of its own ink, independent of the camera zoom.
  // In the expanded room the plinth can be above the viewport midpoint.
  // Its full-width ink still has to pass the same continuity threshold.
  const tiles = portrait ? strongestRow(image, Math.floor(image.height / (hasSurfaceGrid ? 3 : 2)), wood)
    : strongestRow(image, 0, blueTile);
  let seam = portrait ? tiles : tiles.count >= minimumRoomWidth * 0.35
    ? strongestRow(image, tiles.top + 1, floorSeam) : { count: 0 };
  if (portrait && tiles.count) {
    for (let y = tiles.top + 1; y < image.height; y++) {
      const row = screenBounds(image, { left: game.x, right: game.x + game.width, top: y, bottom: y + 1 }, wood);
      if (row.count < minimumRoomWidth * 0.60) break;
      seam = row;
    }
  }
  const hasSeam = seam.count >= minimumRoomWidth * 0.60;
  const skin = {};
  if (hasSeam) {
    skin.horizon = seam;
    skin.window = screenBounds(image, {
      left: seam.left, right: seam.left + seam.width, top: 0, bottom: tiles.top,
    }, windowFrame);
  }
  // The fixed shelf lies within logically authored x=161..207, y=62..74.
  // Restrict the ink match to its region so similarly shaded furniture does
  // not satisfy the assertion. This probe is only used at the complete fit.
  if (probes.includes('shelf')) {
    const scale = fit.width / 240;
    skin.shelf = screenBounds(image, {
      left: fit.left + 161 * scale - 2, right: fit.left + 207 * scale + 2,
      top: fit.top + 62 * scale - 2, bottom: fit.top + 74 * scale + 2,
    }, shelfPaint);
  }
  // The sofa marker is also on the plant. Limit inventory detection to the
  // first grip, and check the whole fitted room separately for an illegal sofa.
  if (probes.includes('sofa') || probes.includes('sofaInRoom')) {
    const bottomTray = game.width < game.height;
    const uiScale = Math.min(game.width, game.height) / 360;
    const inventory = bottomTray
      ? { left: game.x, right: game.x + 68 * uiScale, top: image.height - 85 * uiScale, bottom: image.height }
      : { left: 0, right: 70 * uiScale, top: 64 * uiScale, bottom: 129 * uiScale };
    skin.sofa = screenBounds(image, inventory, sofaPaint);
    // A coral roof is visible through the window. Match the upholstery,
    // feet and cushions together when checking for an unintended placement.
    skin.sofaInRoom = portrait ? mechanicsSpriteBounds(png, 'sofa', {
      x: Math.floor(fit.left), y: Math.floor(fit.top), width: Math.ceil(fit.width), height: Math.ceil(fit.height),
    }) : screenBounds(image, {
      left: fit.left, right: fit.left + fit.width, top: fit.top, bottom: fit.top + fit.height,
    }, sofaPaint);
  }
  return probes.map(name => skin[name] ?? { count: 0 });
}

export function expectCameraBounds(page, visual, name, probes, options = {}) {
  if (!hasCameraArt) return visual.bounds(name, probes, options);
  const { absent = [], matchesFrame = () => true } = options;
  return visual.step(name, async () => {
    let frame;
    await expect.poll(async () => {
      await visual.paint();
      const png = await visual.capture();
      const matches = cameraArtBounds(png, logicalRoom(page), [...probes, ...absent]);
      frame = { png, matches };
      const problems = [];
      for (const [i, probe] of probes.entries()) {
        if (matches[i].count <= 20) problems.push('Missing ' + probe);
      }
      for (const [i, probe] of absent.entries()) {
        if (matches[probes.length + i].count > 0) problems.push('Still visible ' + probe);
      }
      if (!problems.length && !matchesFrame(matches)) problems.push('Unexpected bounds ' + JSON.stringify(matches));
      return problems;
    }, { timeout: 5_000, message: name }).toEqual([]);
    return frame;
  });
}

// The authored art has a narrower green window frame than the placeholder
// glass. The expectations below describe the independent visible raster and
// its exact room projection rather than testing the authored PNG on disk.
export function cameraArtFullFit(page, window, horizon, shelf) {
  const fit = logicalRoom(page);
  if (portrait) {
    const scale = fit.width / 240;
    return Math.abs(window.left - (fit.left + 15 * scale)) < 3
      && Math.abs(window.top - (fit.top + 41 * scale)) < 3
      && Math.abs(window.width - 54 * scale) < 4
      && Math.abs(window.height - 44 * scale) < 4
      && Math.abs(horizon.top - (fit.top + 126 * scale)) < 3
      && Math.abs(horizon.left - fit.left) < 2
      && Math.abs(horizon.width - fit.width) < 3
      && (!shelf || (Math.abs(shelf.left - (fit.left + 162 * scale)) < 4
        && Math.abs(shelf.width - 44 * scale) < 5));
  }
  const scale = fit.width / 480;
  return Math.abs(window.left - (fit.left + 58 * scale)) < 3
    && Math.abs(window.top - (fit.top + 48 * scale)) < 4
    && Math.abs(window.width - 53 * scale) < 4
    && Math.abs(window.height - 66 * scale) < 4
    && Math.abs(horizon.top - (fit.top + 253 * scale)) < 3
    && Math.abs(horizon.left - fit.left) < 2
    && Math.abs(horizon.width - fit.width) < 3
    && (!shelf || (Math.abs(shelf.left - (fit.left + 324 * scale)) < 4
      && Math.abs(shelf.width - 88 * scale) < 5));
}
