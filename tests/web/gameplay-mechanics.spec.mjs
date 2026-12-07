import { existsSync } from 'node:fs';
import { test, expect } from '@playwright/test';
import { packedEntryScene } from '../../tools/hosting/entry-scene.mjs';
import { canvasLabels, tapOrClick } from './canvas-input.mjs';
import { readSaveSlot } from './ch02-storage.mjs';

// These RGB samples identify the CH-03 to CH-05 placeholders. See README.md before replacing the art.
const placeholderColors = {
  roomFrame: '6e4a3d',
  sofa: 'b66664',
  lamp: 'e6b866',
  puzzleSolution: '70515e',
  puzzleTray: '765246',
  searchFrame: '69483c',
};

const runtime = path => existsSync(new URL('../../' + path, import.meta.url));
const readState = async page => JSON.parse(await readSaveSlot(page));

test.skip(Boolean(process.env.HOSTING_URL), 'Mechanics checks run against the local CI artifact');

async function action(page, isMobile, label, clip) {
  const find = await canvasLabels(page, [label], [label], 'por', { clip });
  await tapOrClick(page, isMobile, find(label));
}

async function start(page, errors) {
  page.on('pageerror', error => errors.push(error.message));
  page.on('console', message => {
    if (message.type() === 'error') errors.push(message.text());
  });
  const info = await (await page.request.get('/build-info.json')).json();
  const pack = await page.request.get('/' + info.entrypoint.replace(/\.html$/, '.pck'));
  expect(packedEntryScene(await pack.body())).toBe('shell');
  await page.goto('/');
  await page.waitForURL('**/' + info.entrypoint);
}

async function bounds(page, hex) {
  const rgb = hex.match(/../g).map(value => parseInt(value, 16));
  let result;
  await expect.poll(async () => {
    const png = (await page.screenshot({ scale: 'css' })).toString('base64');
    result = await page.evaluate(async ({ png, rgb }) => {
      const image = await createImageBitmap(await (await fetch('data:image/png;base64,' + png)).blob());
      const canvas = new OffscreenCanvas(image.width, image.height);
      const ctx = canvas.getContext('2d');
      ctx.drawImage(image, 0, 0);
      const { width, height } = image;
      const { data } = ctx.getImageData(0, 0, width, height);
      let left = width;
      let top = height;
      let right = 0;
      let bottom = 0;
      let count = 0;
      for (let i = 0; i < width * height; i++) {
        if (data[4 * i] !== rgb[0] || data[4 * i + 1] !== rgb[1] || data[4 * i + 2] !== rgb[2]) continue;
        const x = i % width;
        const y = Math.floor(i / width);
        left = Math.min(left, x);
        top = Math.min(top, y);
        right = Math.max(right, x);
        bottom = Math.max(bottom, y);
        count++;
      }
      return { left, top, width: right - left + 1, height: bottom - top + 1, count };
    }, { png, rgb });
    return result.count;
  }, { message: 'Expected the visible game area for #' + hex }).toBeGreaterThan(20);
  return result;
}

function at(rect, x, y) {
  return { x: Math.round(rect.left + x * rect.width), y: Math.round(rect.top + y * rect.height) };
}

async function drag(page, isMobile, from, to, { cancel = false, beforeRelease } = {}) {
  if (isMobile) {
    const client = await page.context().newCDPSession(page);
    await client.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [from] });
    for (const fraction of [0.25, 0.5, 0.75, 1]) {
      const x = from.x + fraction * (to.x - from.x);
      const y = from.y + fraction * (to.y - from.y);
      await client.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [{ x, y }] });
    }
    if (beforeRelease) await beforeRelease();
    await client.send('Input.dispatchTouchEvent', { type: cancel ? 'touchCancel' : 'touchEnd', touchPoints: [] });
    await client.detach();
  } else {
    await page.mouse.move(from.x, from.y);
    await page.mouse.down();
    await page.mouse.move(to.x, to.y, { steps: 4 });
    if (beforeRelease) await beforeRelease();
    await page.mouse.up();
  }
}

test('room persists a valid mouse or touch drop across reload', async ({ page, isMobile }, info) => {
  test.skip(!runtime('scenes/home/decoration_home.gd'), 'CH-03 runtime has not landed');
  const errors = [];
  await start(page, errors);
  await action(page, isMobile, 'Novo jogo');
  let room = await bounds(page, placeholderColors.roomFrame);
  let grip = await bounds(page, placeholderColors.sofa);
  const current = await readState(page);
  await drag(page, isMobile, at(grip, 0.5, 0.5), at(room, 0.43, 0.35));
  expect(await readState(page)).toEqual(current);
  if (isMobile) {
    room = await bounds(page, placeholderColors.roomFrame);
    grip = await bounds(page, placeholderColors.sofa);
    await drag(page, true, at(grip, 0.5, 0.5), at(room, 0.43, 0.86), { cancel: true });
    expect(await readState(page)).toEqual(current);
  }

  room = await bounds(page, placeholderColors.roomFrame);
  grip = await bounds(page, placeholderColors.sofa);
  await drag(page, isMobile, at(grip, 0.5, 0.5), at(room, 0.43, 0.86));
  await expect.poll(async () => (await readState(page)).placements).toMatchObject([
    { item_id: 'sofa', surface_id: 'floor', order: 0 },
  ]);
  const committed = await readState(page);
  expect(committed.revision).toBe(current.revision + 1);
  await info.attach('room-placed', { body: await page.screenshot(), contentType: 'image/png' });

  if (isMobile) await page.setViewportSize({ width: 844, height: 390 });
  await page.reload();
  await expect(page.locator('canvas')).toBeVisible();
  await action(page, isMobile, 'Continuar');
  room = await bounds(page, placeholderColors.roomFrame);
  grip = await bounds(page, placeholderColors.sofa);
  expect(grip.top).toBeGreaterThan(room.top + room.height / 2);
  expect(grip.left + grip.width).toBeLessThan(room.left + room.width);
  expect(await readState(page)).toEqual(committed);
  expect(errors).toEqual([]);
});

test('room scrolls on touch outside the drag grips', async ({ page, isMobile }) => {
  test.skip(!isMobile || !runtime('scenes/home/decoration_home.gd'), 'CH-03 touch scroll needs a mobile runtime');
  const errors = [];
  await page.setViewportSize({ width: 844, height: 390 });
  await start(page, errors);
  await action(page, true, 'Novo jogo');
  const sofa = at(await bounds(page, placeholderColors.sofa), 0.5, 0.5);
  const name = { x: Math.round((sofa.x + 810) / 2), y: sofa.y };
  const untouched = await readState(page);
  await drag(page, true, name, { x: name.x, y: name.y - 135 });
  await bounds(page, placeholderColors.lamp);
  expect(await readState(page)).toEqual(untouched);
  expect(errors).toEqual([]);
});

async function enterActivity(page, isMobile, encounter) {
  await action(page, isMobile, 'Novo jogo');
  await action(page, isMobile, 'Vizinhança');
  const { width, height } = page.viewportSize();
  const cards = isMobile ? { x: 0, y: 0, width, height: Math.ceil(height * 0.47) } : undefined;
  await action(page, isMobile, encounter, cards);
  await action(page, isMobile, 'Jogar', cards);
}

async function expectReward(page, id, reward) {
  await expect.poll(async () => (await readState(page)).completed_activity_ids).toEqual([id]);
  const state = await readState(page);
  expect(state.owned_item_ids.filter(item => item === reward)).toHaveLength(1);
  expect(state.revision).toBe(2);
}

test('poster puzzle completes by dragging its six pieces', async ({ page, isMobile }, info) => {
  test.skip(!runtime('scenes/minigames/puzzle/puzzle.tscn'), 'CH-04 runtime has not landed');
  const errors = [];
  await start(page, errors);
  await enterActivity(page, isMobile, 'espetáculo');
  let solution = await bounds(page, placeholderColors.puzzleSolution);
  let tray = await bounds(page, placeholderColors.puzzleTray);
  const center = (rect, index) => at(rect, ((index % 3) + 0.5) / 3, (Math.floor(index / 3) + 0.5) / 2);
  const from = index => center(tray, (index + 3) % 6);
  const to = index => center(solution, index);
  const before = await readState(page);
  await drag(page, isMobile, from(0), to(2));
  expect(await readState(page)).toEqual(before);
  if (isMobile) {
    await drag(page, true, from(0), to(0), {
      beforeRelease: async () => {
        await page.setViewportSize({ width: 844, height: 390 });
        await bounds(page, placeholderColors.puzzleSolution);
      },
    });
    solution = await bounds(page, placeholderColors.puzzleSolution);
    tray = await bounds(page, placeholderColors.puzzleTray);
  }
  await info.attach('puzzle', { body: await page.screenshot(), contentType: 'image/png' });
  for (let index = 0; index < 6; index++) await drag(page, isMobile, from(index), to(index));
  await expectReward(page, 'davi_show_poster', 'framed_show_poster');
  expect(errors).toEqual([]);
});

test('search identifies three targets by mouse or touch', async ({ page, isMobile }, info) => {
  test.skip(!runtime('scenes/minigames/search/hidden_objects.tscn'), 'CH-05 runtime has not landed');
  const errors = [];
  await start(page, errors);
  await enterActivity(page, isMobile, 'criatura');
  let image = await bounds(page, placeholderColors.searchFrame);
  const before = await readState(page);
  await tapOrClick(page, isMobile, at(image, 0.03, 0.04));
  await tapOrClick(page, isMobile, at(image, 0.18, 0.48));
  await tapOrClick(page, isMobile, at(image, 0.18, 0.48));
  expect(await readState(page)).toEqual(before);
  if (isMobile) {
    await page.setViewportSize({ width: 844, height: 390 });
    image = await bounds(page, placeholderColors.searchFrame);
  }
  await info.attach('search', { body: await page.screenshot(), contentType: 'image/png' });
  await tapOrClick(page, isMobile, at(image, 0.75, 0.65));
  await tapOrClick(page, isMobile, at(image, 0.48, 0.77));
  await expectReward(page, 'nataliana_lake_creature', 'vintage_figure');
  expect(errors).toEqual([]);
});
