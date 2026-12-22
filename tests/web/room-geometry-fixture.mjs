import { gameArea, playfield, isPortraitGame } from './portrait-fixture.mjs';
import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';

const cameraPath = 'scripts/domain/room_camera.gd';
const gridPath = 'scripts/domain/surface_grid.gd';
const backdropPath = 'scenes/home/grid_backdrop.gd';
export const hasSurfaceGrid = existsSync(new URL('../../' + gridPath, import.meta.url));
export const hasRoomCamera = existsSync(new URL('../../' + cameraPath, import.meta.url));
export const hasHomePresentation = hasRoomCamera
  && readFileSync(new URL('../../scenes/home/home.tscn', import.meta.url), 'utf8').includes('[node name="ZoomIn"');

export function hasPackedHomePresentation(pack) {
  return pack.includes(Buffer.from('msgid "DECOR_ZOOM_IN"'));
}

// The protected-only PR still exercises the previous artifact exactly. Match
// the runtime marker by its validated PCK directory entry, never pixel heuristics.
export function hasPackedRoomCamera(pack) {
  let cursor = Number(pack.readBigUInt64LE(32));
  const count = pack.readUInt32LE(cursor);
  cursor += 4;
  let found = false, grid = false, backdrop = false;
  for (let index = 0; index < count; index++) {
    const pathBytes = pack.readUInt32LE(cursor);
    cursor += 4;
    const path = pack.toString('utf8', cursor, cursor + pathBytes)
      .replace(/\0+$/, '').replace(/^res:\/\//, '');
    if (path === cameraPath || path === cameraPath + '.remap') found = true;
    if (path === gridPath || path === gridPath + '.remap') grid = true;
    if (path === backdropPath || path === backdropPath + '.remap') backdrop = true;
    cursor += pathBytes + 36;
  }
  assert(cursor <= pack.length, 'Expected verified Godot pack directory');
  if (grid) assert(backdrop, 'Packed surface grid requires its Home backdrop');
  if (!process.env.HOSTING_URL) assert.equal(grid, hasSurfaceGrid, 'Packed surface grid must match the checkout');
  return found;
}

// Independent expectations for the owner-approved room and the explicitly
// approved item geometry. Keep these expectations independent of runtime resources.
export const roomSize = { width: hasRoomCamera ? 240 : 180, height: hasSurfaceGrid ? 254 : 180 };
export const floorTop = hasRoomCamera ? 127 : 115;
// Legacy floor positions remain normalized to the original rectangle.
export const floorHeight = 180 - floorTop;
export const sofaEdge = hasRoomCamera ? 34 : 26;
export const shelfCenter = hasRoomCamera ? { x: 184, y: 66 } : { x: 141, y: 84 };
export const items = hasRoomCamera ? {
  sofa: { width: 68, height: 34, pivotX: 34, pivotY: 34 },
  lamp: { width: 22, height: 54, pivotX: 11, pivotY: 54 },
  poster: { width: 29, height: 37, pivotX: 14.5, pivotY: 0 },
  figure: { width: 16, height: 18, pivotX: 8, pivotY: 18 },
} : {
  sofa: { width: 52, height: 27, pivotX: 26, pivotY: 27 },
  lamp: { width: 16, height: 41, pivotX: 8, pivotY: 41 },
  poster: { width: 25, height: 33, pivotX: 12, pivotY: 0 },
  figure: { width: 12, height: 14, pivotX: 6, pivotY: 14 },
};

// Origins are saved as 10 cm indices. Perspective is measured at the
// footprint's front edge and shared by every object carried on its top.
export function gridFloorAnchor(column, row, itemId) {
  const [width, depth] = { sofa: [18, 8], floor_lamp: [6, 4], cabinet: [14, 6], plant: [4, 4] }[itemId];
  const front = row + depth;
  const scale = 1.08 / (1 + (48 - front) / 200);
  return { x: 120 + (column + width / 2 - 28) * 3.8 * scale,
    y: 131 + front * 2.425 * scale / 1.08, scale };
}

// The drawer keeps the same reserved area whether open or collapsed. A
// compact portrait expands horizontally when it is shorter than 16:9.
// The zoom buttons focus on the canvas center, not the drawer-free center.
export function gridFrame(viewport, zoom = 1) {
  const { x, width, height } = gameArea(viewport);
  const unit = Math.min(width / 360, height / 640);
  const bottom = height - 158 * unit;
  const origin = Math.max(68 * unit, Math.min(216 * unit, bottom - width * 254 / 240 - 48 * unit));
  const available = bottom - origin;
  const fit = Math.min(width / 240, available / 254);
  const w = 240 * fit * zoom;
  const h = 254 * fit * zoom;
  const fullTop = origin + (available - 254 * fit) / 2;
  const focused = height / 2 + (fullTop - height / 2) * zoom;
  const top = h <= available ? origin + (available - h) / 2 : Math.min(origin, Math.max(bottom - h, focused));
  return { left: x + (width - w) / 2, top, width: w, height: h };
}

const initialScales = new WeakMap();
export function resetExpectedCamera(page, scale = 1) {
  initialScales.set(page, scale);
}

// The app preserves relative zoom during a resize; a fresh navigation/reload
// initializes it to the complete fit in either orientation. Existing placement scenarios never pan or zoom.
export function logicalRoom(page, zoom=initialScales.get(page) ?? 1) {
  if (hasSurfaceGrid) return gridFrame(page.viewportSize(), zoom);
  const { width, height } = playfield(page);
  const scale = Math.min(width / roomSize.width, height / roomSize.height) * zoom;
  const w = roomSize.width * scale;
  const h = roomSize.height * scale;
  return { left: playfield(page).x + (width - w) / 2, top: (height - h) / 2, width: w, height: h };
}

export function logicalX(page, x) {
  return (x - logicalRoom(page).left) * roomSize.width / logicalRoom(page).width;
}

export function logicalY(page, y) {
  return (y - logicalRoom(page).top) * roomSize.height / logicalRoom(page).height;
}

export function roomPoint(page, x, y) {
  const r = logicalRoom(page);
  return { x: r.left + x * r.width / roomSize.width, y: r.top + y * r.height / roomSize.height };
}

// Compute the pointer necessary to attain a fixed logical anchor despite the
// documented CH-03B continuously bounded adaptive lift. The committed result is
// then checked independently against the actual rendered geometry and save.
export function pointerForAnchor(page, anchor, grabOffset, itemName, mobile) {
  const target = roomPoint(page, anchor.x, anchor.y);
  const x = target.x + grabOffset.x;
  if (!mobile) return { x, y: target.y + grabOffset.y };
  const { width, height } = playfield(page);
  // Godot expands the logical width on shorter portrait screens. A 48-unit
  // finger lift then scales with the 640-unit design height.
  const css = isPortraitGame(page) ? Math.min(width / 360, height / 640) : Math.min(width, height) / 360;
  const density = logicalRoom(page).height / roomSize.height;
  const item = items[itemName];
  const smooth = f => { f = Math.max(0, Math.min(1, f)); return f * f * (3 - 2 * f); };
  const anchorAt = py => {
    const undisplaced = py - grabOffset.y;
    const top = undisplaced - item.pivotY * density;
    const bottom = top + item.height * density;
    const d = Math.max(48 * css, bottom - py + 10 * css);
    const lift = d * smooth(top / (2 * d)) * smooth((height - py) / (2 * d));
    return undisplaced - lift;
  };
  let a = 0, b = height - 0.001;
  for (let i = 0; i < 35; i++) {
    const y = (a + b) / 2;
    if (anchorAt(y) < target.y) a = y; else b = y;
  }
  assert(Math.abs(anchorAt((a + b) / 2) - target.y) < 0.02, 'Desired anchor must be reachable');
  return { x, y: (a + b) / 2 };
}
