import { playfield, isPortraitGame, melHome, hasPackedMelHome, hasPackedHomeDock, homeDock } from './portrait-fixture.mjs';
import { createHash } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { expect } from '@playwright/test';
import { PNG } from 'playwright-core/lib/utilsBundle';
import { cropScreenshot } from './screenshot-bounds.mjs';

function normalize(text) {
  return text.toLowerCase().normalize('NFD').replace(/\p{M}/gu, '')
    .replace(/[^\p{L}\p{N}]+/gu, ' ').trim();
}

// Rotating the phone often reproduces identical button crops. Reuse only
// Tesseract's words for byte-identical OCR inputs in this worker. Capture,
// label matching, coordinates and interaction checks still run on every frame.
const recognized = new Map();

function readWords(png, language, mode) {
  const ocr = spawnSync('tesseract', ['stdin', 'stdout', '-l', language, '--psm', mode, 'tsv'], {
    input: png, env: { ...process.env, OMP_THREAD_LIMIT: '1' }, encoding: 'utf8', timeout: 5_000,
  });
  if (ocr.error) throw ocr.error;
  expect(ocr.status, ocr.stderr).toBe(0);
  const rows = ocr.stdout.split('\n').map(row => row.split('\t'));
  const lines = new Map();
  for (const row of rows.filter(row => row[0] === '5')) {
    const label = normalize(row[11] ?? '');
    if (!label) continue;
    const key = row.slice(1, 5).join('/');
    const line = lines.get(key) ?? [];
    line.push({ label, x: Number(row[6]), y: Number(row[7]), w: Number(row[8]), h: Number(row[9]) });
    lines.set(key, line);
  }

  return lines;
}

function scanLabels(png, labels, language, mode, exact, recordOcr) {
  const key = language + '/' + mode + '/' + createHash('sha256').update(png).digest('hex');
  let lines = recognized.get(key);
  if (!lines) {
    const start = performance.now();
    try {
      lines = readWords(png, language, mode);
    } finally {
      recordOcr(Math.round(performance.now() - start));
    }
    if (recognized.size >= 256) recognized.delete(recognized.keys().next().value);
    recognized.set(key, lines);
  }
  const matches = new Map(labels.map(label => [label, []]));
  for (const line of lines.values()) {
    const words = line.flatMap(box => box.label.split(' ').map(label => ({ ...box, label })));
    for (const label of labels) {
      const wanted = normalize(label).split(' ');
      if (exact && words.length !== wanted.length) continue;
      for (let i = 0; i <= words.length - wanted.length; i++) {
        if (!wanted.every((word, j) => words[i + j].label === word)) continue;
        const first = words[i];
        const last = words[i + wanted.length - 1];
        matches.get(label).push({ x: (first.x + last.x + last.w) / 2, y: first.y + first.h / 2 });
      }
    }
  }
  return matches;
}

// Small type over detailed artwork benefits from a second reading at 2x.
// Only transform the OCR input. Keep all target coordinates in CSS pixels.
function doubleSize(png) {
  const { width, height, data } = PNG.sync.read(png);
  const result = new PNG({ width: width * 2, height: height * 2 });
  for (let y = 0; y < result.height; y++) {
    for (let x = 0; x < result.width; x++) {
      const source = 4 * ((y >> 1) * width + (x >> 1));
      result.data.writeUInt32LE(data.readUInt32LE(source), 4 * (y * result.width + x));
    }
  }
  return PNG.sync.write(result);
}

// Sparse OCR can omit compact controls or light text beside detailed room art.
// Read the interiors of exact Azulejo button fills without changing coordinates.
function azulejoActionInteriors(png, viewport) {
  const { data, width, height } = PNG.sync.read(png);
  const uiScale = Math.min(viewport.width, viewport.height) / 360;
  const petrol = new Set([0x23656e, 0x2a737b, 0x184c55]);
  const light = new Set([0xfffaee, 0xf2f7fa, 0xffd3ab, 0xffe2c8, 0xe8ac81]);
  const mask = new Uint8Array(width * height);
  for (let i = 0; i < mask.length; i++) {
    const offset = i * 4;
    const fill = (data[offset] << 16) | (data[offset + 1] << 8) | data[offset + 2];
    if (petrol.has(fill)) mask[i] = 1;
    else if (light.has(fill)) mask[i] = 2;
    else if (fill === 0xfffaeb) mask[i] = 3; // Village sign including its portrait header.
  }
  const areas = [];
  for (let start = 0; start < mask.length; start++) {
    const kind = mask[start];
    if (!kind) continue;
    const pending = [start];
    mask[start] = 0;
    let left = width, right = 0, top = height, bottom = 0;
    while (pending.length) {
      const pixel = pending.pop();
      const x = pixel % width;
      const y = Math.floor(pixel / width);
      left = Math.min(left, x);
      right = Math.max(right, x);
      top = Math.min(top, y);
      bottom = Math.max(bottom, y);
      for (const neighbor of [x > 0 ? pixel - 1 : -1, x + 1 < width ? pixel + 1 : -1, pixel - width, pixel + width]) {
        if (mask[neighbor] !== kind) continue;
        mask[neighbor] = 0;
        pending.push(neighbor);
      }
    }
    if (kind === 3) {
      // Read the sign header independently from the illustration and visit button.
      if (right - left < 130 * uiScale || bottom - top < 60 * uiScale) continue;
      const x = left + Math.round(42 * uiScale);
      const y = top + Math.round(4 * uiScale);
      const area = { x, y, width: right - x - 5, height: Math.round(32 * uiScale) };
      areas.push({ x, y, scale: 2, compact: false, png: doubleSize(cropScreenshot(png, area)) });
      continue;
    }
    if (right - left < 36 || bottom - top < 12 || bottom - top > 110) continue;
    const scale = bottom - top < 32 ? 3 : bottom - top < 38 ? 2 : 1;
    const pad = 8 * scale;
    const sampleWidth = (right - left - 4) * scale;
    const sampleHeight = (bottom - top - 5) * scale;
    const interior = new PNG({ width: sampleWidth + 2 * pad, height: sampleHeight + 2 * pad });
    interior.data.fill(255);
    const x = left + 4;
    const y = top + 3;
    for (let row = 0; row < sampleHeight; row++) {
      for (let col = 0; col < sampleWidth; col++) {
        const input = ((Math.floor(row / scale) + y) * width + Math.floor(col / scale) + x) * 4;
        const output = ((row + pad) * interior.width + col + pad) * 4;
        const ink = kind === 1 ? data[input] > 125 : data[input] < 145;
        interior.data.fill(ink ? 0 : 255, output, output + 3);
      }
    }
    const iconSpace = Math.round((viewport.width < 350 ? 12 : 15) * uiScale) * scale;
    areas.push({ x: x - pad / scale, y: y - pad / scale, scale, iconSpace: pad + iconSpace,
      primary: kind === 1, compact: sampleHeight / (scale * uiScale) < 44,
      width: interior.width, height: interior.height, png: PNG.sync.write(interior) });
  }
  return areas;
}

export const villageLabel = homeDock ? 'Vila' : 'Vizinhança';
export const storageLabel = homeDock ? 'Guardar' : 'Guardar no inventário';
export const returnLabel = homeDock ? 'Voltar' : 'Editar sala';

export function portugueseHomeLabels(pack) {
  // Read the actual artifact. A hosted PR can run against a verifier from an older main.
  if (hasPackedMelHome(pack)) return ['Ver sala', 'Guardados', 'Vila'];
  if (hasPackedHomeDock(pack)) return ['Ver sala', 'Decorar', 'Vila'];
  const roomFirst = pack.includes(Buffer.from('msgid "DECOR_ROOM_VIEW"'));
  return [roomFirst ? 'Ver sala' : 'Casa', 'Inventário', 'Vizinhança'];
}

// Godot expands the short portrait canvas horizontally. Keep all OCR regions
// relative to its own coordinates, including safe insets and desktop gutters.
export function homeClip(page, x, y, w, h, area = playfield(page)) {
  const unit = Math.min(area.width / 360, area.height / 640);
  const left = x < 0 ? area.width + x * unit : x * unit;
  const top = y < 0 ? area.height + y * unit : y * unit;
  return { x: area.x + Math.round(left), y: area.y + Math.round(top),
    width: Math.round(w * unit), height: Math.round(h * unit) };
}

export function primaryMenuClip(page, area = playfield(page)) {
  const unit = Math.min(area.width / 360, area.height / 640);
  return { x: Math.round(area.x + area.width / 2 - 92 * unit),
    y: Math.round(area.y + area.height / 2 - 49 * unit),
    width: Math.round(184 * unit), height: Math.round(40 * unit) };
}

export function dockClip(page, area = playfield(page)) {
  const unit = Math.min(area.width / 360, area.height / 640);
  const h = Math.ceil(42 * unit);
  return { x: area.x, y: area.y + area.height - h - Math.round(16 * unit), width: area.width, height: h };
}

export function contextualClip(page) {
  return homeClip(page, 10, 15, 142, 42);
}

export async function toggleTray(page, visual, isMobile, open, { empty = false } = {}) {
  const label = open ? 'Decorar' : 'Pronto';
  const clip = open ? dockClip(page) : homeClip(page, -118, empty ? -62 : -145, 110, 44);
  const find = await visual.labels([label], isMobile ? [] : [label], 'por', { clip });
  await tapOrClick(page, isMobile, find(label));
}

export function decorationHudClip(page) {
  if (melHome) return homeClip(page, 0, 0, 360, 64);
  return homeDock ? dockClip(page) : legacyHeaderClip(page);
}

function legacyHeaderClip(page) {
  const { width, height } = playfield(page);
  const scale = Math.min(width, height) / 360;
  return { x: playfield(page).x, y: Math.floor(16 * scale), width, height: Math.ceil(33 * scale) };
}

export function homeLabelOptions(page, labels) {
  if (labels.includes('Guardados')) {
    const clip = playfield(page);
    const line = (...args) => {
      const rect = homeClip(page, ...args);
      return { ...rect, x: rect.x - clip.x, y: rect.y - clip.y };
    };
    return { clip, textLines: {
      'Ver sala': line(102, 13, 128, 38),
      Vila: line(38, 15, 51, 36),
      Guardados: line(13, -154, 97, 42),
    } };
  }
  if (labels[0] !== 'Ver sala') return {};
  if (labels.includes('Decorar')) return { clip: dockClip(page) };
  const clip = legacyHeaderClip(page);
  const { width, height } = playfield(page);
  const scale = Math.min(width, height) / 360;
  const widthOfHud = Math.floor(331 * scale);
  const left = Math.floor(8 * scale);
  const landscape = width > height;
  const x = landscape ? width - widthOfHud : left;
  const roomViewStart = (landscape ? width : widthOfHud) - Math.ceil(73 * scale);
  const interior = {
    y: Math.floor(18 * scale) - clip.y,
    height: Math.ceil(28 * scale),
  };
  return {
    clip,
    // Reuse the same frame when the row borders make sparse OCR miss a label.
    inset: [
      ...[...new Set([x, left])].map(start => ({ ...interior, x: start, width: widthOfHud - left })),
      { ...interior, x, width: Math.floor(90 * scale) },
      {
        x: roomViewStart, y: Math.floor(21 * scale) - clip.y,
        width: Math.floor(64 * scale), height: Math.ceil(25 * scale),
      },
    ],
  };
}

export async function settingsPanelClip(page) {
  const r = await page.locator('canvas').boundingBox();
  const scale = Math.min(r.width, r.height) / 360;
  const width = Math.floor(274 * scale);
  const height = Math.floor(256 * scale);
  return { x: Math.round(r.x + (r.width - width) / 2), y: Math.round(r.y + (r.height - height) / 2),
    width, height };
}

export async function canvasLabels(page, { capture, observe, recordOcr }, labels, actions = [], language = 'eng',
  { clip, inset, textLines, onMatch, exact = false, fullFrame = false, frame } = {}) {
  const canvas = page.locator('canvas');
  const deadline = performance.now() + 20_000;
  const scan = (png, words, mode) => scanLabels(png, words, language, mode, exact, recordOcr);
  // The generated Godot loader removes its overlay once the game starts.
  await expect(page.locator('#status')).toHaveCount(0, { timeout: 20_000 });
  let matches;
  let matchedImage;
  await observe('Expected visible canvas labels and unambiguous actions', deadline, async () => {
    const requested = typeof clip === 'function' ? await clip() : clip;
    const region = requested ?? (isPortraitGame(page) && !fullFrame && !onMatch ? playfield(page) : undefined);
    // An explicitly supplied whole frame is from the same observed state. If its
    // labels do not match, the next observation captures the current frame.
    const whole = frame ?? await capture(fullFrame ? undefined : region);
    const png = region && (fullFrame || frame) ? cropScreenshot(whole, region) : whole;
    frame = undefined;
    const waitingForLine = isPortraitGame(page) && actions.some(a => ['Avançar', 'Concluir', 'Jogar'].includes(a));
    let dialogueButton, buttonLabels;
    if (waitingForLine) {
      // Check the primary button first. In the middle of a reveal the
      // speaker's sentence is incomplete and cannot yet be asserted.
      const controls = azulejoActionInteriors(png, playfield(page));
      const buttons = controls.filter(area => area.primary && area.width > 160);
      if (buttons.length) {
        const read = scan(buttons[0].png, ['Mostrar fala', ...actions], '11');
        if (read.get('Mostrar fala').length) return labels;
        if (buttons.length === 1) {
          dialogueButton = buttons[0];
          buttonLabels = read;
        }
      }
    }
    const observedLabels = waitingForLine ? [...labels, 'Mostrar fala'] : labels;
    // Read known single-line controls on the same captured frame. Keep
    // all word boxes. Anything missing still needs to pass normal OCR.
    matches = new Map();
    for (const label of observedLabels) {
      const area = textLines?.[label];
      if (!area) continue;
      const words = scan(cropScreenshot(png, area), [label], '7').get(label);
      if (words.length) matches.set(label, words.map(({ x, y }) => ({ x: area.x + x, y: area.y + y })));
    }
    const unread = observedLabels.filter(label => !matches.has(label));
    if (unread.length) {
      for (const [label, points] of scan(png, unread, '11')) matches.set(label, points);
    }
    // Reobserve an unfinished typewriter line instead of trying to read it
    // with every OCR mode. A match still requires all final words and actions.
    if (waitingForLine && matches.get('Mostrar fala').length) return labels;
    // Sparse page OCR can miss light type on the dark dialogue button.
    // Reuse its exact interior from this same frame before enlarging the
    // whole illustration. Keep every match and the cursor checks below.
    if (dialogueButton) {
      const { x, y, scale } = dialogueButton;
      for (const label of actions) {
        if (matches.get(label)?.length === 0) {
          matches.set(label, buttonLabels.get(label).map(p => ({ x: x + p.x / scale, y: y + p.y / scale })));
        }
      }
    }
    const missing = labels.filter(label => matches.get(label).length === 0);
    if (missing.length) {
      // Sparse OCR may omit legible controls next to a dense illustration.
      const fallback = scan(png, waitingForLine ? [...missing, 'Mostrar fala'] : missing, '6');
      if (waitingForLine && fallback.get('Mostrar fala').length) return labels;
      for (const label of missing) matches.set(label, fallback.get(label));
    }
    for (const interior of (Array.isArray(inset) ? inset : inset ? [inset] : [])) {
      const missingInInterior = labels.filter(label => matches.get(label).length === 0);
      if (!missingInInterior.length) break;
      const fallback = scan(cropScreenshot(png, interior), missingInInterior, '11');
      for (const label of missingInInterior) {
        matches.set(label, fallback.get(label).map(point => ({ x: point.x + interior.x, y: point.y + interior.y })));
      }
    }
    if (isPortraitGame(page)) {
      const small = labels.filter(label => matches.get(label).length === 0);
      if (small.length) {
        const area = region ? { x: 0, y: 0 } : playfield(page);
        const field = region ? png : cropScreenshot(png, area);
        const enlarged = scan(doubleSize(field), small, '11');
        for (const label of small) {
          matches.set(label, enlarged.get(label).map(({ x, y }) => ({ x: x / 2 + area.x, y: y / 2 + area.y })));
        }
      }
    }
    const missingActions = labels.filter(label => matches.get(label).length === 0);
    if (language === 'por' && missingActions.length) {
      for (const area of azulejoActionInteriors(png, playfield(page))) {
        const observed = scan(area.png, missingActions, '11');
        // Compact icon-plus-label pairs can OCR as one word (for example the
        // eye and "Ver"). Isolate the text line on this same button sample.
        // The arrow on primary village buttons can merge with the first
        // word. Read the full multiline label again inside the icon gutter.
        const sign = area.primary && isPortraitGame(page) && area.width / area.scale > 120;
        const iconSpace = sign ? Math.round(28 * playfield(page).width / 360) * area.scale : area.iconSpace;
        const separate = (area.compact || sign) && area.width - iconSpace > 28
          && missingActions.every(label => observed.get(label).length === 0);
        const text = separate && cropScreenshot(area.png, { x: iconSpace, y: 0,
          width: area.width - iconSpace, height: area.height });
        const withoutIcon = text ? scan(text, missingActions, sign ? '11' : '7') : null;
        if (sign && withoutIcon) {
          // At phone scale OCR can join the article to the next word.
          const joined = missingActions.filter(label => !withoutIcon.get(label).length);
          if (joined.length) {
            const large = scan(doubleSize(text), joined, '11');
            for (const label of joined) {
              withoutIcon.set(label, large.get(label).map(({ x, y }) => ({ x: x / 2, y: y / 2 })));
            }
          }
        }
        for (const label of missingActions) {
          const found = matches.get(label);
          const points = withoutIcon ? withoutIcon.get(label).map(point => ({ ...point, x: point.x + iconSpace }))
            : observed.get(label);
          for (const point of points) {
            const x = point.x / area.scale + area.x, y = point.y / area.scale + area.y;
            if (!found.some(other => Math.abs(other.x - x) < 5 && Math.abs(other.y - y) < 5)) found.push({ x, y });
          }
        }
      }
    }
    const topMissing = labels.filter(label => matches.get(label).length === 0);
    if (!requested && topMissing.length) {
      // The sparse pass can miss cards above a large blank area.
      const top = { x: 0, y: 0, width: png.readUInt32BE(16), height: Math.ceil(png.readUInt32BE(20) * 0.58) };
      const cropped = cropScreenshot(png, top);
      const fallback = scan(cropped, topMissing, '11');
      for (const label of topMissing) matches.set(label, fallback.get(label));
    }
    const unresolved = labels.filter(label => matches.get(label).length === 0);
    if (region) {
      for (const points of matches.values()) {
        for (const point of points) {
          point.x += region.x;
          point.y += region.y;
        }
      }
    }
    if (unresolved.length) return unresolved;

    // GDScript controls advertise their standard pointing-hand cursor on Web.
    // Headings may share the same text; cursor probes never click the canvas.
    for (const label of actions) {
      const targets = [];
      for (const point of matches.get(label)) {
        await page.mouse.move(point.x, point.y);
        const cursor = await canvas.evaluate(async element => {
          await new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)));
          return getComputedStyle(element).cursor;
        });
        if (cursor === 'pointer') targets.push(point);
      }
      if (targets.length !== 1) unresolved.push(`${label}: ${targets.length} interactive matches`);
      matches.set(label, targets);
    }
    if (!unresolved.length && onMatch) matchedImage = fullFrame ? whole : png;
    return unresolved;
  });
  if (onMatch) await onMatch(matchedImage);
  return label => {
    const points = matches.get(label);
    expect(points, `Expected one target for "${label}"`).toHaveLength(1);
    return points[0];
  };
}

export async function tapOrClick(page, isMobile, point) {
  if (isMobile) await page.touchscreen.tap(point.x, point.y);
  else await page.mouse.click(point.x, point.y);
}

export async function drag(page, visual, isMobile, from, to, { cancel = false, beforeRelease } = {}) {
  if (isMobile) {
    const client = await visual.session();
    await client.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [from] });
    for (const fraction of [0.25, 0.5, 0.75, 1]) {
      const x = from.x + fraction * (to.x - from.x);
      const y = from.y + fraction * (to.y - from.y);
      await client.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [{ x, y }] });
    }
    if (beforeRelease) await beforeRelease();
    await client.send('Input.dispatchTouchEvent', { type: cancel ? 'touchCancel' : 'touchEnd', touchPoints: [] });
  } else {
    await page.mouse.move(from.x, from.y);
    await page.mouse.down();
    await page.mouse.move(to.x, to.y, { steps: 4 });
    if (beforeRelease) await beforeRelease();
    await page.mouse.up();
  }
}
