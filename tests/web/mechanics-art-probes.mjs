import { gridFrame, hasSurfaceGrid } from './room-geometry-fixture.mjs';
import { melHome, gameArea, homeDock, hasLocalPaint, portrait } from './portrait-fixture.mjs';
import { portraitSprites, portraitTextures } from './portrait-art.mjs';
import { existsSync } from 'node:fs';
import { expect } from '@playwright/test';
import { PNG } from 'playwright-core/lib/utilsBundle';

const paths = portrait ? portraitTextures : [
  'room/living_room.png',
  'visual_fits/sofa.png', 'visual_fits/plant.png', 'visual_fits/floor_lamp.png',
  'decoration/fixed_shelf.png', 'decoration/framed_show_poster_r2.png', 'decoration/vintage_figure_fit.png',
  'minigames/davi_poster.png', 'minigames/nataliana_room.png',
].map(path => 'assets/art/ch06/' + path);
const ceilingPath = 'assets/art/v02/ceiling.svg';
const continuousRoom = existsSync(new URL('../../' + ceilingPath, import.meta.url));
const azulejoPath = 'scenes/home/azulejo.svg';
export const hasAzulejo = !portrait && existsSync(new URL('../../' + azulejoPath, import.meta.url));

export const hasMechanicsArt = paths.some(path => existsSync(new URL('../../' + path, import.meta.url)));

export function checkPackedMechanicsArt(pack) {
  let cursor = Number(pack.readBigUInt64LE(32));
  const count = pack.readUInt32LE(cursor);
  cursor += 4;
  const files = new Set();
  for (let index = 0; index < count; index++) {
    const bytes = pack.readUInt32LE(cursor);
    cursor += 4;
    files.add(pack.toString('utf8', cursor, cursor + bytes).replace(/\0+$/, '').replace(/^res:\/\//, ''));
    cursor += bytes + 36;
  }
  expect(cursor).toBeLessThanOrEqual(pack.length);
  for (const path of paths) {
    expect(existsSync(new URL('../../' + path, import.meta.url)), path).toBe(hasMechanicsArt);
    const frontalPaper = melHome && path === 'assets/art/v02/paper.svg';
    expect(files.has(path + '.import'), 'Packed texture: ' + path).toBe(hasMechanicsArt && !frontalPaper);
  }
  if (melHome) {
    const textures = ['room', 'room_back', 'room_left', 'room_floor', 'fixed_shelf', 'floor_lamp',
      'clock', 'books', 'radio', 'vintage_figure', 'framed_show_poster', 'plant', 'cabinet', 'sofa', 'rug'];
    for (const id of ['sofa', 'cabinet', 'rug']) {
      for (const turn of ['turn', 'q2', id === 'sofa' ? 'q1' : 'q3']) textures.push(id + '_' + turn);
    }
    for (const id of textures) {
      const file = 'assets/art/mel/' + id;
      expect(files.has(file + '.png.import'), file).toBe(true);
      if (/^(sofa|cabinet|plant|floor_lamp|fixed_shelf)/.test(id)) {
        expect(files.has(file + '_finish.png.import'), file + ' finish').toBe(true);
      }
    }
    expect(files.has('scenes/mel/mel_room.tscn.remap')).toBe(true);
    expect(files.has('scenes/home/home.tscn.remap')).toBe(false);
  }
  for (const item of ['plant', 'fixed_shelf', 'cabinet', 'floor_lamp']) {
    const mask = 'assets/art/v02/' + item + '_mask.svg';
    expect(existsSync(new URL('../../' + mask, import.meta.url)), mask).toBe(hasLocalPaint);
    expect(files.has(mask + '.import'), 'Packed tint mask: ' + item).toBe(hasLocalPaint);
  }
  expect(files.has(ceilingPath + '.import'), 'Packed ceiling matches the room').toBe(continuousRoom);
  expect(files.has(azulejoPath + '.import'), 'Packed Home backdrop').toBe(hasAzulejo);
}

// Independent sample positions in the accepted 2x raster. A single swatch is
// insufficient: the room, furniture and HUD share many RGB values. Locate the
// silhouette from the relative positions and colors of its opaque landmarks.
const sprites = portrait ? portraitSprites : {
  sofa: { size: [136, 68], silhouette: [0, 7, 136, 68], samples: [
    [68, 13, 'a6933d'], [121, 64, 'ec590f'], [19, 64, 'ec590f'], [122, 29, 'e2c35d'],
    [74, 46, '718d3e'], [14, 34, 'ec590f'], [27, 14, 'a6933d'], [105, 12, 'a6933d'],
    [47, 29, '77717d'], [85, 29, '3c592e'], [125, 46, 'ec590f'], [55, 58, 'ec590f'],
    [93, 58, 'ec590f'], [14, 49, 'f06014'], [100, 42, 'f0a555'], [39, 42, 'fce4b8'],
  ] },
  plant: { size: [44, 64], silhouette: [0, 0, 43, 64], samples: [
    [27, 29, 'a6933d'], [4, 13, 'a6933d'], [16, 59, 'f9c16d'], [37, 2, '718d3e'],
    [8, 37, 'a6933d'], [23, 9, 'a6933d'], [36, 18, 'a6933d'], [31, 55, '1e161b'],
    [14, 14, 'a6933d'], [36, 38, '718d3e'], [20, 42, '3c592e'], [15, 31, '3c592e'],
    [7, 23, 'a6933d'], [31, 10, 'a6933d'], [24, 58, 'f9c16d'], [13, 49, 'fed193'],
  ] },
  lamp: { size: [44, 108], silhouette: [4, 0, 39, 108], samples: [
    [32, 33, 'f5822b'], [14, 104, 'cd4112'], [7, 25, 'f9c16d'], [20, 64, 'f5822b'],
    [21, 9, 'ffe9a0'], [32, 104, '1e161b'], [23, 99, 'f5822b'], [20, 37, 'ec590f'],
    [14, 17, 'ffe9a0'], [28, 17, 'ffe9a0'], [27, 2, 'f5822b'], [24, 81, '65312b'],
    [34, 19, 'e2c35d'], [22, 22, 'ffe9a0'], [15, 2, 'f5822b'], [11, 34, 'f5822b'],
  ] },
  shelf: { size: [92, 24], silhouette: [0, 0, 92, 24], samples: [
    [56, 7, 'ec590f'], [13, 18, 'cd4112'], [3, 4, 'f5822b'], [78, 20, 'cd4112'],
    [88, 4, 'f5822b'], [32, 2, 'f5822b'], [33, 12, '1e161b'], [75, 13, '4c2224'],
    [6, 11, '1e161b'], [67, 2, 'f5822b'], [77, 8, 'cd4112'], [32, 7, 'ec590f'],
    [49, 2, 'f5822b'], [53, 12, '1e161b'], [16, 7, 'cd4112'], [16, 2, 'f5822b'],
  ] },
  figure: { size: [32, 36], silhouette: [1, 4, 30, 36], samples: [
    [18, 22, '7aa395'], [17, 7, '7aa395'], [5, 34, '65312b'], [26, 34, '65312b'],
    [7, 21, '7aa395'], [27, 8, '7aa395'], [15, 33, 'a75c3c'], [26, 19, '374e49'],
    [20, 15, '7aa395'], [13, 19, 'a3c5aa'], [10, 28, '63423b'], [21, 29, 'a4512f'],
    [22, 7, '7aa395'], [10, 34, '65312b'], [23, 24, '345b79'], [14, 23, '7aa395'],
  ] },
  poster: { size: [58, 74], silhouette: [0, 0, 58, 42], samples: [
    [29, 6, '82579c'], [7, 35, 'eb6351'], [50, 35, 'eb6351'], [6, 6, 'cd363b'],
    [51, 6, 'cd363b'], [26, 30, '82579c'], [40, 20, '512d60'], [15, 21, '512d60'],
    [17, 7, 'a13032'], [40, 6, 'a13032'], [37, 41, '43242a'], [51, 19, 'eb6351'],
    [30, 19, 'fbc331'], [1, 21, '88432d'], [18, 41, '43242a'], [37, 30, '82579c'],
  ] },
};

const hex = value => Number.parseInt(value, 16);
const roomBackdrop = new Set((hasAzulejo ? ['ddebf5', 'b2cee2', 'c5dcee'] : ['c2caa3']).map(hex));

function pixel(frame, x, y) {
  if (x < 0 || y < 0 || x >= frame.width || y >= frame.height) return -1;
  const i = (y * frame.width + x) * 4;
  return (frame.data[i] << 16) | (frame.data[i + 1] << 8) | frame.data[i + 2];
}

function matchSample(frame, color, x, y) {
  const px = Math.floor(x);
  const py = Math.floor(y);
  if (pixel(frame, px, py) === color) return 3;
  // Subpixel CDP raster positions and the inventory reduction may shift an
  // opaque texel by one CSS pixel at the same geometric position.
  for (let dy = -1; dy <= 1; dy++)
    for (let dx = -1; dx <= 1; dx++)
      if (pixel(frame, px + dx, py + dy) === color) return 1;
  return 0;
}

function artScales(frame, size, inventory, zoom) {
  const area = gameArea(frame);
  const room = (hasSurfaceGrid ? gridFrame(frame).width / 960 : portrait ? area.width / 960 : Math.min(frame.width / 480, frame.height / 360)) * zoom;
  const ui = portrait ? Math.min(area.width / 360, area.height / 640) : Math.min(area.width, area.height) / 360;
  const trayWidth = Math.min(448, area.width / ui);
  const tileWidth = Math.floor((trayWidth - 18) / 5) - 6;
  const grip = ui * (homeDock ? Math.min((tileWidth - 12) / size[0], 48 / size[1])
    : Math.min(32 / size[0], 34 / size[1]));
  // Small objects like the lake figure are larger in the tray than in
  // the room. Carry the role explicitly instead of comparing scale factors.
  const projections = [{ scale: room, tray: false }, { scale: grip, tray: true }];
  return projections.filter(p => inventory === undefined || inventory === p.tray);
}

// Active cells tint the bottom of a floor object and the entire poster.
// Check the expected composite in addition to exposed opaque landmarks.
// WebGL's fixed-point alpha blend can round each channel by one.
function underGuide(actual, source) {
  if (actual < 0) return false;
  for (const shift of [0, 8, 16]) {
    const expected = ((source >> shift) & 255) * 0.58 + ((0x086559 >> shift) & 255) * 0.42;
    if (Math.abs(((actual >> shift) & 255) - expected) > 1.5) return false;
  }
  return true;
}

function locateSprite(frame, id, area, inventory, zoom = 1, preview = false) {
  const { size, silhouette, samples } = sprites[id];
  const [ax, ay, color] = samples[0];
  const candidates = samples.slice(1).map(([x, y, sample]) => [x - ax, y - ay, hex(sample)]);
  const wanted = hex(color);
  let best = null;
  const game = gameArea(frame);
  for (const { scale, tray } of artScales(frame, size, inventory, zoom)) {
    for (let y = area.y; y < area.y + area.height; y++) {
      for (let x = area.x; x < area.x + area.width; x++) {
        const base = pixel(frame, x, y);
        if (base !== wanted && !(preview && underGuide(base, wanted))) continue;
        if (portrait) {
          if (x < game.x || x >= game.x + game.width) continue;
          const inTray = y > game.height - (homeDock ? 95 : 86) * game.width / 360;
          if ((inventory === undefined || tray) && tray !== inTray) continue;
          // The curtain and figurine share the lagoon paint. Only the shelf
          // can support a placed figurine. The shelf trim shares wall colors.
          if (!inTray && !hasSurfaceGrid && (id === 'figure' || id === 'shelf')
              && (x < game.x + game.width * 0.65 || y < game.height / 2 - game.width / 4
                || y > game.height / 2)) continue;
        }
        if (hasSurfaceGrid && !tray && (id === 'figure' || id === 'shelf')) {
          const fit = gridFrame(frame);
          const pixelScale = fit.width / 240;
          if (x < fit.left + 145 * pixelScale || y < fit.top + 31 * pixelScale
              || y > fit.top + 115 * pixelScale) continue;
        }
        let score = 0;
        let hits = 0;
        let ink = 0;
        for (const [dx, dy, sample] of candidates) {
          let weight = matchSample(frame, sample, x + 0.5 + dx * scale, y + 0.5 + dy * scale);
          if (!weight && preview) {
            const px = Math.round(x + dx * scale);
            const py = Math.round(y + dy * scale);
            if (underGuide(pixel(frame, px, py), sample)) weight = 3;
            for (let oy = -1; !weight && oy <= 1; oy++)
              for (let ox = -1; !weight && ox <= 1; ox++)
                if (underGuide(pixel(frame, px + ox, py + oy), sample)) weight = 1;
          }
          score += weight;
          if (weight > 0) {
            hits++;
            if (sample !== 0xfff5d9) ink++;
          }
        }
        // The compact empty panel is the poster's paper color. A real poster
        // tile must also contain a printed mark at its authored offset.
        if (hasLocalPaint && tray && id === 'poster' && !ink) continue;
        if (hits < 10 || (best && score <= best.score)) continue;
        const [x1, y1, x2, y2] = silhouette;
        const left = x + 0.5 + (x1 - ax - 0.5) * scale;
        const top = y + 0.5 + (y1 - ay - 0.5) * scale;
        best = { left, top, width: (x2 - x1) * scale, height: (y2 - y1) * scale, count: hits, score };
      }
    }
  }
  return best;
}

export function mechanicsSpriteBounds(png, id, clip, zoom = 1, preview = false) {
  const frame = PNG.sync.read(png);
  return locateSprite(frame, id, clip, false, zoom, preview);
}

function currentRoomImage(frame, overview = false) {
  const game = gameArea(frame);
  const fit = hasSurfaceGrid ? gridFrame(frame) : null;
  const scale = fit ? fit.width / 240 : Math.min(game.width / 240, game.height / 180);
  const width = 240 * scale;
  const height = fit ? fit.height : 180 * scale;
  const left = game.x + (game.width - width) / 2;
  const top = fit ? fit.top : (frame.height - height) / 2;
  const xAt = x => Math.round(left + x * scale);
  const yAt = y => Math.round(top + y * scale);
  const pixelAt = (x, y) => pixel(frame, xAt(x), yAt(y));
  if (portrait) {
    // On the 14 cm floor sample the clear centres of adjacent unstained boards.
    // The wall, rail and wood must still agree in both outer thirds of the frame.
    const columns = hasLocalPaint ? [19, 20, 24, 25, 205, 206, 210, 211]
      : continuousRoom ? [18, 21, 24, 27, 218, 221, 230, 233] : [20, 26, 32, 38, 200, 206, 212, 218];
    const intact = columns.map(x => pixelAt(x, 124) === 0xb46a45 && pixelAt(x, hasLocalPaint ? 132 : 130) === 0xeaaa70);
    if (intact.filter(Boolean).length < 5 || intact.slice(0, 4).filter(Boolean).length < 2
        || intact.slice(4).filter(Boolean).length < 2) return null;
    if (pixelAt(150, 45) !== 0xffedcb || pixelAt(hasLocalPaint ? 19 : 12, continuousRoom ? 133 : 145) !== 0xeaaa70) return null;
    if (continuousRoom) {
      // In edit mode the rejection notice can cover the middle of the
      // cornice. In overview Voltar covers the left edge on short screens.
      const trimX = hasSurfaceGrid && !overview ? 10 : 80;
      if (pixelAt(80, -30) !== 0xb1c8b1 || pixelAt(trimX, -7) !== 0xaf6740) return null;
      if (hasLocalPaint) {
        // The clear front board at (230,183) composites #f1b67a38 over #eaaa70.
        if (pixelAt(230, 183) !== 0xecad72) return null;
      } else if (pixelAt(231, homeDock ? 181 : 182) !== 0xeaaa70) return null;
    } else {
      const paper = [0xe9efdb, 0xfff9e6, 0xc8dcbf, 0xd4debd, 0xffcc61];
      if (!paper.includes(pixel(frame, game.x + 6, Math.round(top * 0.75)))) return null;
    }
    return { left, top, width, height, count: 1 };
  }
  const tile = pixelAt(88, 88);
  const floor = pixelAt(220, 147);
  if ((tile >> 16) > 110 || (tile & 255) < 135 || (floor >> 16) < 170
    || ((floor >> 8) & 255) > 121) return null;
  // The tiled wall ends at authored Y=127. Locate the dark join along clear
  // room columns instead of requiring a legacy flat-color horizon edge.
  const center = yAt(127);
  const seam = y => {
    const clearColumns = [20, 26, 32, 38, 200, 206, 212, 218];
    const matches = clearColumns.map(logicalX => {
      const rgb = pixel(frame, xAt(logicalX), y);
      const below = pixel(frame, xAt(logicalX), y + 1);
      return (rgb >> 16) < 140 && ((rgb >> 8) & 255) < 54 && (rgb & 255) < 52
        && (below >> 16) - (rgb >> 16) > 25;
    });
    return matches.slice(0, 4).filter(Boolean).length >= 2
      && matches.slice(4).filter(Boolean).length >= 2 && matches.filter(Boolean).length >= 5;
  };
  if (![center - 2, center - 1, center, center + 1].some(seam)) return null;
  if (top > 4 && !roomBackdrop.has(pixel(frame, Math.round(frame.width / 2), Math.floor(top / 2)))) return null;
  if (left > 4 && !roomBackdrop.has(pixel(frame, 1, Math.round(frame.height / 2)))) return null;
  return { left, top, width, height, count: 1 };
}

function colorBounds(frame, value) {
  const color = hex(value);
  let left = frame.width;
  let top = frame.height;
  let right = -1;
  let bottom = -1;
  let count = 0;
  for (let y = 0; y < frame.height; y++) {
    for (let x = 0; x < frame.width; x++) {
      if (pixel(frame, x, y) !== color) continue;
      left = Math.min(left, x);
      top = Math.min(top, y);
      right = Math.max(right, x);
      bottom = Math.max(bottom, y);
      count++;
    }
  }
  return { left, top, width: right - left + 1, height: bottom - top + 1, count };
}

function artProbe(frame, key) {
  if (key === '@stage' || key === '@stage:overview') return currentRoomImage(frame, key === '@stage:overview');
  if (key.startsWith('@')) {
    const area = { x: 0, y: 0, width: frame.width, height: frame.height };
    // Keep room and tray roles separate so unexpected duplicates are observable.
    const [id, role, scale = '1'] = key.slice(1).split(':');
    if (role === 'room') {
      const game = gameArea(frame);
      area.height -= Math.round(95 * Math.min(game.width / 360, game.height / 640));
    }
    if (role) return locateSprite(frame, id, area, role === 'tray', Number(scale), role === 'preview');
    return locateSprite(frame, id, area);
  }
  return colorBounds(frame, key);
}

export function withMechanicsArt(visual) {
  if (!hasMechanicsArt) return visual;
  return {
    ...visual,
    async bounds(name, probes, options = {}) {
      const { absent = [], matchesFrame = () => true } = options;
      if (![...probes, ...absent].some(key => key.startsWith('@'))) return visual.bounds(name, probes, options);
      return visual.step(name, async () => {
        let result;
        await expect.poll(async () => {
          await visual.paint();
          const png = await visual.capture();
          const frame = PNG.sync.read(png);
          const matches = probes.map(key => artProbe(frame, key));
          result = { png, matches };
          const errors = probes.filter((key, i) => key.startsWith('@') ? !matches[i] : matches[i].count <= 20)
            .map(key => 'Missing ' + key);
          errors.push(...absent.filter(key => artProbe(frame, key)?.count > 0).map(key => 'Still visible ' + key));
          if (!errors.length && !matchesFrame(matches)) errors.push('Unexpected bounds');
          return errors;
        }, { timeout: 5_000, message: name }).toEqual([]);
        return result;
      });
    },
  };
}
