import { spawnSync } from 'node:child_process';
import { expect } from '@playwright/test';
import { cropScreenshot } from './screenshot-bounds.mjs';

function normalize(text) {
  return text.toLowerCase().normalize('NFD').replace(/\p{M}/gu, '')
    .replace(/[^\p{L}\p{N}]+/gu, ' ').trim();
}

function scanLabels(png, labels, language, mode, exact) {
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

export function portugueseHomeLabels(pack) {
  // Read the actual artifact. A hosted PR can run against a verifier from an older main.
  const roomFirst = pack.includes(Buffer.from('msgid "DECOR_ROOM_VIEW"'));
  return [roomFirst ? 'Ver sala' : 'Casa', 'Inventário', 'Vizinhança'];
}

export function decorationHudClip(page) {
  const { width, height } = page.viewportSize();
  const scale = Math.min(width, height) / 360;
  return { x: 0, y: Math.floor(16 * scale), width, height: Math.ceil(33 * scale) };
}

export function homeLabelOptions(page, labels) {
  if (labels[0] !== 'Ver sala') return {};
  const clip = decorationHudClip(page);
  const { width, height } = page.viewportSize();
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
  { clip, inset, onMatch, exact = false, fullFrame = false, frame } = {}) {
  const canvas = page.locator('canvas');
  const deadline = performance.now() + 20_000;
  const scan = (png, words, mode) => {
    const start = performance.now();
    try {
      return scanLabels(png, words, language, mode, exact);
    } finally {
      recordOcr(Math.round(performance.now() - start));
    }
  };
  // The generated Godot loader removes its overlay once the game starts.
  await expect(page.locator('#status')).toHaveCount(0, { timeout: 20_000 });
  let matches;
  let matchedImage;
  await observe('Expected visible canvas labels and unambiguous actions', deadline, async () => {
    const region = typeof clip === 'function' ? await clip() : clip;
    // An explicitly supplied whole frame is from the same observed state. If its
    // labels do not match, the next observation captures the current frame.
    const whole = frame ?? await capture(fullFrame ? undefined : region);
    const png = region && (fullFrame || frame) ? cropScreenshot(whole, region) : whole;
    frame = undefined;
    matches = scan(png, labels, '11');
    const missing = labels.filter(label => matches.get(label).length === 0);
    if (missing.length) {
      // Sparse OCR may omit legible controls next to a dense illustration.
      const fallback = scan(png, missing, '6');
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
    const topMissing = labels.filter(label => matches.get(label).length === 0);
    if (!region && topMissing.length) {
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
