import { existsSync } from 'node:fs';
import { test as base, expect } from '@playwright/test';
import { packedEntryScene } from '../../tools/hosting/entry-scene.mjs';
import { canvasLabels, decorationHudClip, tapOrClick } from './canvas-input.mjs';
import { readSaveSlot } from './ch02-storage.mjs';
import { withCanvasFrames } from './canvas-frames.mjs';

const test = base.extend({ visual: withCanvasFrames });

// These RGB samples identify the CH-03 to CH-05 placeholders. See README.md before replacing the art.
const placeholderColors = {
  roomFrame: '6e4a3d',
  sofa: 'b66664',
  lamp: 'e6b866',
  plant: '71845e',
  puzzleSolution: '70515e',
  puzzleTray: '765246',
  puzzleSelection: '75432e',
  searchFrame: '69483c',
};

const runtime = path => existsSync(new URL('../../' + path, import.meta.url));
const roomFirst = runtime('scenes/home/decoration_inventory.gd');
const readState = async page => JSON.parse(await readSaveSlot(page));

test.skip(Boolean(process.env.HOSTING_URL), 'Mechanics checks run against the local CI artifact');

async function action(page, visual, isMobile, label, clip) {
  await visual.step('Activate ' + label, async () => {
    const find = await canvasLabels(page, [label], [label], 'por', { clip, capture: visual.capture });
    await tapOrClick(page, isMobile, find(label));
    await visual.paint();
  });
}

async function newGame(page, visual, isMobile) {
  await action(page, visual, isMobile, 'Novo jogo');
  return visual.step('Wait for the committed starter save', async () => {
    let serialized;
    await expect.poll(async () => {
      serialized = await readSaveSlot(page);
      return typeof serialized;
    }).toBe('string');
    return JSON.parse(serialized);
  });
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

function at(rect, x, y) {
  return { x: Math.round(rect.left + x * rect.width), y: Math.round(rect.top + y * rect.height) };
}

async function drag(page, visual, isMobile, from, to, { cancel = false, beforeRelease } = {}) {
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

test('room persists a valid mouse or touch drop across reload', async ({ page, visual, isMobile }, info) => {
  test.skip(!runtime('scenes/home/decoration_home.gd'), 'CH-03 runtime has not landed');
  const errors = [];
  await visual.step('Load the shell', () => start(page, errors));
  const current = await newGame(page, visual, isMobile);
  const roomAndSofa = name => visual.bounds(name, [placeholderColors.roomFrame, placeholderColors.sofa]);
  let { matches: [room, grip] } = await roomAndSofa('Locate the room and inventory sofa');

  await visual.step('Reject the wall drop', async () => {
    await drag(page, visual, isMobile, at(grip, 0.5, 0.5), at(room, 0.43, 0.35));
    await visual.paint();
    expect(await readState(page)).toEqual(current);
  });
  // The rejected drop can reflow the room. A canceled drag only clears its preview.
  ({ matches: [room, grip] } = await roomAndSofa('Locate the room after the rejected drop'));
  if (isMobile) {
    await visual.step('Cancel the mobile drop', async () => {
      await drag(page, visual, true, at(grip, 0.5, 0.5), at(room, 0.43, 0.86), { cancel: true });
      await visual.paint();
      expect(await readState(page)).toEqual(current);
    });
  }

  const committed = await visual.step('Place the sofa and verify the saved revision', async () => {
    await drag(page, visual, isMobile, at(grip, 0.5, 0.5), at(room, 0.43, 0.86));
    let state;
    await expect.poll(async () => (state = await readState(page)).placements).toMatchObject([
      { item_id: 'sofa', surface_id: 'floor', order: 0 },
    ]);
    expect(state.revision).toBe(current.revision + 1);
    return state;
  });
  await visual.step('Record the placed sofa', async () => {
    await visual.paint();
    await info.attach('room-placed', { body: await visual.capture(), contentType: 'image/png' });
  });

  await visual.step('Rotate and reload the game', async () => {
    if (isMobile) await page.setViewportSize({ width: 844, height: 390 });
    await page.reload();
    await expect(page.locator('canvas')).toBeVisible();
  });
  await action(page, visual, isMobile, 'Continuar');
  ({ matches: [room, grip] } = await roomAndSofa('Locate the restored sofa'));
  expect(grip.top).toBeGreaterThan(room.top + room.height / 2);
  expect(grip.left + grip.width).toBeLessThan(room.left + room.width);
  expect(await readState(page)).toEqual(committed);
  expect(errors).toEqual([]);
});

test('room scrolls on touch outside the drag grips', async ({ page, visual, isMobile }) => {
  test.skip(!isMobile || !runtime('scenes/home/decoration_home.gd'), 'CH-03 touch scroll needs a mobile runtime');
  const errors = [];
  if (!roomFirst) await page.setViewportSize({ width: 844, height: 390 });
  await visual.step('Load the shell', () => start(page, errors));
  const untouched = await newGame(page, visual, true);
  const { sofa, lamp, plant } = placeholderColors;
  const gripColors = roomFirst ? [sofa, plant] : [sofa];
  const { matches: [initialGrip, initialPlant] } = await visual.bounds('Locate inventory grips', gripColors);
  if (roomFirst) {
    const name = at(initialGrip, 2.25, 0.5);
    await drag(page, visual, true, name, { x: name.x - 135, y: name.y });
    await visual.bounds('Verify the portrait tray scrolled horizontally', [plant], {
      matchesFrame: ([grip]) => grip.left < initialPlant.left - 5,
    });
    await page.setViewportSize({ width: 844, height: 390 });
    const { matches: [rotatedGrip, rotatedPlant] } = await visual.bounds('Locate the rotated tray', gripColors, {
      matchesFrame: ([grip, nextGrip]) => grip.left > page.viewportSize().width / 2
        && nextGrip.top > grip.top + grip.height,
    });
    const rotatedName = at(rotatedGrip, 2.25, 0.5);
    await drag(page, visual, true, rotatedName, { x: rotatedName.x, y: rotatedName.y - 135 });
    await visual.bounds('Verify the landscape tray scrolled vertically', [plant], {
      matchesFrame: ([grip]) => grip.top < rotatedPlant.top - 3,
    });
  } else {
    const grip = at(initialGrip, 0.5, 0.5);
    const name = { x: Math.round((grip.x + 810) / 2), y: grip.y };
    await drag(page, visual, true, name, { x: name.x, y: name.y - 135 });
    await visual.bounds('Verify the lamp scrolled into view', [placeholderColors.lamp]);
  }
  expect(await readState(page)).toEqual(untouched);
  expect(errors).toEqual([]);
});

async function enterActivity(page, visual, isMobile, encounter) {
  await newGame(page, visual, isMobile);
  await action(page, visual, isMobile, 'Vizinhança', roomFirst ? decorationHudClip(page) : undefined);
  const { width, height } = page.viewportSize();
  const cards = isMobile ? { x: 0, y: 0, width, height: Math.ceil(height * 0.47) } : undefined;
  await action(page, visual, isMobile, encounter, cards);
  await action(page, visual, isMobile, 'Jogar', cards);
}

async function expectReward(page, id, reward) {
  await expect.poll(async () => (await readState(page)).completed_activity_ids).toEqual([id]);
  const state = await readState(page);
  expect(state.owned_item_ids.filter(item => item === reward)).toHaveLength(1);
  expect(state.revision).toBe(2);
}

test('poster puzzle completes by dragging its six pieces', async ({ page, visual, isMobile }, info) => {
  test.skip(!runtime('scenes/minigames/puzzle/puzzle.tscn'), 'CH-04 runtime has not landed');
  const errors = [];
  await visual.step('Load the shell', () => start(page, errors));
  await enterActivity(page, visual, isMobile, 'espetáculo');
  const boardColors = [placeholderColors.puzzleSolution, placeholderColors.puzzleTray];
  let board = await visual.bounds('Locate the puzzle grid and tray', boardColors);
  let [solution, tray] = board.matches;
  const center = (rect, index) => at(rect, ((index % 3) + 0.5) / 3, (Math.floor(index / 3) + 0.5) / 2);
  const from = index => center(tray, (index + 3) % 6);
  const to = index => center(solution, index);
  const before = await readState(page);
  await drag(page, visual, isMobile, from(0), to(2));
  expect(await readState(page)).toEqual(before);
  if (isMobile) {
    const target = to(0);
    await drag(page, visual, true, from(0), target, {
      beforeRelease: async () => {
        await visual.bounds('Verify the active drag reaches the solution', [placeholderColors.puzzleSelection], {
          matchesFrame: ([outline]) => outline.left < target.x && target.x < outline.left + outline.width
            && outline.top < target.y && target.y < outline.top + outline.height,
        });
        await page.setViewportSize({ width: 844, height: 390 });
        board = await visual.bounds('Verify the rotated board and canceled drag before release', boardColors, {
          absent: [placeholderColors.puzzleSelection],
          matchesFrame: ([grid, pieces]) => grid.left + grid.width <= pieces.left
            && grid.top < pieces.top + pieces.height && pieces.top < grid.top + grid.height,
        });
      },
    });
    [solution, tray] = board.matches;
  }
  await info.attach('puzzle', { body: board.png, contentType: 'image/png' });
  const place = index => drag(page, visual, isMobile, from(index), to(index));
  if (!isMobile) await place(0);
  for (let index = 1; index < 6; index++) await place(index);
  if (isMobile) {
    await visual.step('Verify the released piece did not snap during rotation', async () => {
      await canvasLabels(page, ['5 de 6'], [], 'por', { capture: visual.capture });
      expect(await readState(page)).toEqual(before);
    });
    await place(0);
  }
  await expectReward(page, 'davi_show_poster', 'framed_show_poster');
  expect(errors).toEqual([]);
});

test('search identifies three targets by mouse or touch', async ({ page, visual, isMobile }, info) => {
  test.skip(!runtime('scenes/minigames/search/hidden_objects.tscn'), 'CH-05 runtime has not landed');
  const errors = [];
  await visual.step('Load the shell', () => start(page, errors));
  await enterActivity(page, visual, isMobile, 'criatura');
  const searchFrame = name => visual.bounds(name, [placeholderColors.searchFrame]);
  let frame = await searchFrame('Locate the search image');
  let [image] = frame.matches;
  const before = await readState(page);
  await tapOrClick(page, isMobile, at(image, 0.03, 0.04));
  await tapOrClick(page, isMobile, at(image, 0.18, 0.48));
  await tapOrClick(page, isMobile, at(image, 0.18, 0.48));
  expect(await readState(page)).toEqual(before);
  if (isMobile) {
    await page.setViewportSize({ width: 844, height: 390 });
    frame = await searchFrame('Locate the rotated search image');
    [image] = frame.matches;
  }
  await info.attach('search', { body: frame.png, contentType: 'image/png' });
  await tapOrClick(page, isMobile, at(image, 0.75, 0.65));
  await tapOrClick(page, isMobile, at(image, 0.48, 0.77));
  await expectReward(page, 'nataliana_lake_creature', 'vintage_figure');
  expect(errors).toEqual([]);
});
