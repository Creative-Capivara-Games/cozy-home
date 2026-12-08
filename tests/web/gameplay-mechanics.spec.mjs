import { existsSync } from 'node:fs';
import { test as base, expect } from '@playwright/test';
import { PNG } from 'playwright-core/lib/utilsBundle';
import { packedEntryScene } from '../../tools/hosting/entry-scene.mjs';
import { canvasLabels, decorationHudClip, tapOrClick } from './canvas-input.mjs';
import { readSaveSlot, seedSaveSlots, starterItems } from './ch02-storage.mjs';
import { withCanvasFrames } from './canvas-frames.mjs';

const test = base.extend({ visual: withCanvasFrames });

// These RGB samples identify the CH-03 to CH-05 placeholders. See README.md before replacing the art.
const placeholderColors = {
  roomFrame: '6e4a3d',
  wall: 'f3d6a0',
  floor: 'c78b65',
  horizon: '96674d',
  shelf: '9b6447',
  poster: 'c98166',
  rejected: 'ae5753',
  valid: 'e7ecc0',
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
const placementAssistance = runtime('scripts/domain/placement_resolver.gd');
const validCue = placementAssistance ? '3c6448' : placeholderColors.valid;
const rejectedCue = placementAssistance ? '9c3a40' : placeholderColors.rejected;
const snapCue = '725019';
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

function logicalRoom(page) {
  const { width, height } = page.viewportSize();
  const side = Math.min(width, height);
  return { left: (width - side) / 2, top: (height - side) / 2, width: side, height: side };
}

function fingerOffset(page, isMobile) {
  return placementAssistance && isMobile ? logicalRoom(page).height * 48 / 360 : 0;
}

function overlayPoint(page, x, y, fromBottom = false) {
  const { width, height } = page.viewportSize();
  const scale = Math.min(width, height) / 360;
  return { x: Math.round(x * scale), y: fromBottom ? height - Math.round(y * scale) : Math.round(y * scale) };
}

function stageMatches(page, [wall, floor, horizon]) {
  const room = logicalRoom(page);
  const acrossViewport = area => area.left === 0 && area.width === page.viewportSize().width;
  return [wall, floor, horizon].every(acrossViewport) && wall.top === 0
    && floor.top + floor.height === page.viewportSize().height
    && Math.abs(horizon.top + (horizon.height - 1) / 2 - at(room, 0, 115 / 180).y) <= 2;
}

const stageColors = [placeholderColors.wall, placeholderColors.floor, placeholderColors.horizon];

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
  const roomAndSofa = async name => {
    if (!roomFirst) return visual.bounds(name, [placeholderColors.roomFrame, placeholderColors.sofa]);
    const { matches } = await visual.bounds(name, [...stageColors, placeholderColors.sofa], {
      matchesFrame: visible => stageMatches(page, visible),
    });
    return { matches: [logicalRoom(page), matches.at(-1)] };
  };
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

test('seamless room stays fixed and blocks a covered effective anchor', async ({ page, visual, isMobile }) => {
  test.skip(!roomFirst, 'Room-first runtime lands separately from its tests');
  await page.setViewportSize({ width: 844, height: 390 });
  const errors = [];
  const save = {
    schema_version: 1, revision: 4, owned_item_ids: [...starterItems, 'framed_show_poster'],
    completed_activity_ids: ['davi_show_poster'],
    placements: [
      { item_id: 'sofa', room_id: 'living_room', surface_id: 'floor', x: 0.53, y: 0.57, order: 0 },
      { item_id: 'framed_show_poster', room_id: 'living_room', surface_id: 'wall', x: 0.52, y: 0.5, order: 1 },
    ],
  };
  await seedSaveSlots(page, { current: JSON.stringify(save), backup: JSON.stringify(save) });
  await start(page, errors);
  await action(page, visual, isMobile, 'Continuar');
  const { roomFrame, shelf, poster, sofa, lamp } = placeholderColors;
  const valid = validCue;
  const rejected = rejectedCue;
  const landmarks = [...stageColors, shelf, poster, sofa];
  const { matches: expanded } = await visual.bounds('Observe seamless decoration and expanded tray', [...landmarks, lamp], {
    absent: [roomFrame], matchesFrame: matches => stageMatches(page, matches),
  });
  const geometry = expanded.slice(0, landmarks.length);
  const sameGeometry = matches => stageMatches(page, matches)
    && geometry.slice(stageColors.length).every((box, index) => {
      const actual = matches[stageColors.length + index];
      return ['left', 'top', 'width', 'height'].every(key => box[key] === actual[key]);
    });
  // The controls are anchored in the HUD. Each input is checked against the rendered state.
  const inventoryButton = overlayPoint(page, 210, 33);
  await tapOrClick(page, isMobile, inventoryButton);
  await visual.bounds('Collapsed tray keeps the wall, shelf and furniture stationary', landmarks, {
    absent: [roomFrame, lamp], matchesFrame: sameGeometry,
  });
  await tapOrClick(page, isMobile, inventoryButton);
  await visual.bounds('Reopened tray keeps the stage fixed', [...landmarks, lamp], { matchesFrame: sameGeometry });

  // The right end of Room View covers the anchor in edit mode and clears the feedback panel.
  const target = overlayPoint(page, 323, 33);
  const placement = logicalRoom(page);
  const savedAnchor = at(placement, 0.52, 0.5 * 115 / 180);
  const grab = at(geometry[stageColors.length + 1], 0.52, 0.77);
  const release = { x: target.x + grab.x - savedAnchor.x, y: target.y + grab.y - savedAnchor.y + fingerOffset(page, isMobile) };
  expect(release.y).toBeGreaterThan(62);
  await drag(page, visual, isMobile, grab, release, {
    beforeRelease: () => visual.bounds('Exposed pointer previews a rejected anchor beneath the HUD', [rejected], {
      absent: [valid],
    }),
  });
  expect(await readState(page)).toEqual(save);

  await tapOrClick(page, isMobile, target);
  await visual.bounds('Room view hides the tray while keeping the same geometry', landmarks, {
    absent: [roomFrame, lamp], matchesFrame: sameGeometry,
  });
  await drag(page, visual, isMobile, grab, release, {
    beforeRelease: () => visual.bounds('The same offset anchor is valid with the HUD hidden', [valid], { absent: [rejected] }),
  });
  let moved;
  await expect.poll(async () => (moved = await readState(page)).revision).toBe(save.revision + 1);
  const posted = moved.placements.find(entry => entry.item_id === 'framed_show_poster');
  expect(posted.surface_id).toBe('wall');
  expect(posted.x).toBeCloseTo((target.x - placement.left) / placement.width, 2);
  expect(posted.y).toBeCloseTo((target.y - placement.top) / (placement.height * 115 / 180), 2);
  expect(moved.placements.find(entry => entry.item_id === 'sofa')).toEqual(save.placements[0]);

  await tapOrClick(page, isMobile, overlayPoint(page, 35, 33, true));
  await visual.bounds('Leaving room view restores the expanded tray', [lamp]);
  expect(errors).toEqual([]);
});

test('decoration cancels active drags on orientation and visibility changes', async ({ page, visual, isMobile }) => {
  test.skip(!roomFirst, 'Room-first runtime lands separately from its tests');
  await page.setViewportSize({ width: 390, height: 844 });
  const errors = [];
  await start(page, errors);
  const before = await newGame(page, visual, isMobile);
  const { sofa, plant } = placeholderColors;
  const valid = validCue;
  const rejected = rejectedCue;
  const stageAndGrip = async () => {
    const { matches } = await visual.bounds('Locate inventory sofa and the continuous environment', [...stageColors, sofa], {
      matchesFrame: matches => stageMatches(page, matches),
    });
    return at(matches.at(-1), 0.5, 0.5);
  };
  let source = await stageAndGrip();
  let destination = at(logicalRoom(page), 0.49, 0.84);
  if (!isMobile) {
    const inventoryButton = overlayPoint(page, 210, 33);
    await tapOrClick(page, false, inventoryButton);
    await visual.bounds('Inventory button hides the tray before the drag', stageColors, { absent: [sofa, plant] });
    await tapOrClick(page, false, inventoryButton);
    source = await stageAndGrip();
    await drag(page, visual, false, source, destination, {
      beforeRelease: async () => {
        await visual.bounds('Placement preview is active before the focused inventory toggle', [valid]);
        await page.keyboard.press('Space');
        await visual.bounds('The inventory toggle clears both the tray and active preview', stageColors, {
          absent: [valid, rejected, sofa, plant], matchesFrame: matches => stageMatches(page, matches),
        });
      },
    });
    expect(await readState(page)).toEqual(before);
    await tapOrClick(page, false, inventoryButton);
    source = await stageAndGrip();
  }
  await drag(page, visual, isMobile, source, destination, {
    beforeRelease: async () => {
      await visual.bounds('Placement preview is active before the resize', [valid]);
      await page.setViewportSize({ width: 844, height: 390 });
      await visual.bounds('The new layout rendered and the drag was canceled before release', [...stageColors, sofa], {
        absent: [valid, rejected], matchesFrame: matches => stageMatches(page, matches)
          && matches.at(-1).left > page.viewportSize().width / 2,
      });
    },
  });
  expect(await readState(page)).toEqual(before);

  source = await stageAndGrip();
  destination = at(logicalRoom(page), 0.49, 0.84);
  await drag(page, visual, isMobile, source, destination);
  await expect.poll(async () => (await readState(page)).revision).toBe(before.revision + 1);
  expect(errors).toEqual([]);
});

function roomPoint(page, x, y) {
  return at(logicalRoom(page), x / 180, y / 180);
}

async function resumeFixture(page, visual, isMobile, save, errors) {
  const serialized = JSON.stringify(save);
  await seedSaveSlots(page, { current: serialized, backup: serialized });
  await start(page, errors);
  await action(page, visual, isMobile, 'Continuar');
}

function recordPlacement(item_id, surface_id, x, y, order) {
  return { item_id, room_id: 'living_room', surface_id, x, y, order };
}

function recordFrame(info, name, png) {
  return info.attach(name, { body: png, contentType: 'image/png' });
}

test('placement assistance previews the saved snap, offsets only touch, and rejects a distant drop',
  async ({ page, visual, isMobile }, info) => {
    test.skip(!placementAssistance, 'CH-03B resolver and gesture feedback land in the runtime PR');
    await page.setViewportSize(isMobile ? { width: 390, height: 844 } : { width: 1366, height: 768 });
    const errors = [];
    const original = recordPlacement('sofa', 'floor', 0.43, 0.48, 0);
    const save = { schema_version: 1, revision: 7, owned_item_ids: starterItems, completed_activity_ids: [],
      placements: [original] };
    await resumeFixture(page, visual, isMobile, save, errors);

    const { sofa } = placeholderColors;
    const { matches: [source] } = await visual.bounds('Locate the confirmed sofa', [sofa]);
    const initialAnchor = roomPoint(page, original.x * 180, 115 + original.y * 65);
    const grab = at(source, 0.60, 0.54);
    const dragOffset = { x: grab.x - initialAnchor.x, y: grab.y - initialAnchor.y + fingerOffset(page, isMobile) };
    function releaseAt(x, y) {
      const intended = roomPoint(page, x, y);
      return { x: intended.x + dragOffset.x, y: intended.y + dragOffset.y };
    }

    const near = releaseAt(22, 146);
    const snapped = roomPoint(page, 26, 146);
    await drag(page, visual, isMobile, grab, near, {
      beforeRelease: async () => {
        const { png, matches: [item] } = await visual.bounds('Match the furniture to the active snapped anchor',
          [sofa, snapCue], { absent: [rejectedCue] });
        expect(item.left).toBeLessThan(snapped.x);
        expect(item.left + item.width).toBeLessThan(initialAnchor.x);
        expect(item.top + item.height).toBeCloseTo(snapped.y - logicalRoom(page).height * 3 / 180, -1);
        if (isMobile) expect(near.y - item.top).toBeGreaterThan(item.height);
        expect(await readState(page)).toEqual(save);
        await recordFrame(info, 'active-snap-and-faint-source', png);
      },
    });
    let moved;
    await expect.poll(async () => (moved = await readState(page)).revision).toBe(save.revision + 1);
    expect(moved.placements).toHaveLength(1);
    expect(moved.placements[0]).toMatchObject({ item_id: 'sofa', surface_id: 'floor', order: 1 });
    expect(moved.placements[0].x).toBeCloseTo(26 / 180, 4);
    expect(moved.placements[0].y).toBeCloseTo((146 - 115) / 65, 2);

    const { matches: [confirmed] } = await visual.bounds('Locate the confirmed snapped sofa', [sofa], {
      absent: [snapCue],
    });
    const newAnchor = roomPoint(page, 26, 146);
    const grip = at(confirmed, 0.5, 0.5);
    const destination = (x, y) => {
      const intended = roomPoint(page, x, y);
      return { x: intended.x + grip.x - newAnchor.x, y: intended.y + grip.y - newAnchor.y + fingerOffset(page, isMobile) };
    };
    await drag(page, visual, isMobile, grip, destination(68, 90), {
      beforeRelease: async () => {
        const { png } = await visual.bounds('A far drop has an invalid visual cue', [rejectedCue], {
          absent: [validCue, snapCue, sofa],
        });
        await recordFrame(info, 'active-invalid-drop', png);
      },
    });
    const { matches: [restored] } = await visual.bounds('An invalid release restores the confirmed sofa', [sofa], {
      absent: [rejectedCue],
    });
    expect(restored).toEqual(confirmed);
    expect(await readState(page)).toEqual(moved);

    const direct = roomPoint(page, 85, 147);
    await drag(page, visual, isMobile, grip, destination(85, 147), {
      beforeRelease: async () => {
        const { png, matches: [item] } = await visual.bounds('A valid unsnapped preview follows the requested anchor',
          [sofa, validCue], { absent: [rejectedCue, snapCue] });
        expect(Math.abs(item.left + item.width / 2 - direct.x)).toBeLessThan(3);
        expect(await readState(page)).toEqual(moved);
        await recordFrame(info, 'active-direct-drop', png);
      },
    });
    let final;
    await expect.poll(async () => (final = await readState(page)).revision).toBe(save.revision + 2);
    expect(final.placements[0].x).toBeCloseTo(85 / 180, 2);
    expect(final.placements[0].y).toBeCloseTo((147 - 115) / 65, 2);
    expect(errors).toEqual([]);
  });

async function compactEmptyTray(page, visual, info, name) {
  const { width, height } = page.viewportSize();
  const landscape = width > height;
  const clipHeight = landscape ? 194 : 100;
  const clipWidth = landscape ? 230 : width;
  const clip = { x: width - clipWidth, y: height - clipHeight, width: clipWidth, height: clipHeight };
  await canvasLabels(page, ['Todos os objetos', 'na sala'], [], 'por', { clip, capture: visual.capture });
  const png = await visual.capture();
  const pixels = PNG.sync.read(png);
  const rows = [];
  for (let y = 0; y < height; y++) {
    const offset = (y * width + width - 20) * 4;
    if (pixels.data[offset] === 255 && pixels.data[offset + 1] === 241 && pixels.data[offset + 2] === 210) {
      rows.push(y);
    }
  }
  expect(rows.length).toBeGreaterThan(50);
  expect(rows[0]).toBeGreaterThan(height - clipHeight);
  expect(rows.at(-1) - rows[0] + 1).toBeLessThan(clipHeight);
  await recordFrame(info, name, png);
}

test('placing the last object keeps the empty tray compact through reload and rotation',
  async ({ page, visual, isMobile }, info) => {
    test.skip(!roomFirst, 'The compact inventory tray requires CH-03A');
    await page.setViewportSize({ width: 390, height: 844 });
    const errors = [];
    const figure = '8ba19a';
    const save = {
      schema_version: 1, revision: 7,
      owned_item_ids: [...starterItems, 'framed_show_poster', 'vintage_figure'],
      completed_activity_ids: ['davi_show_poster', 'nataliana_lake_creature'],
      placements: [
        recordPlacement('sofa', 'floor', 0.45, 0.62, 0),
        recordPlacement('plant', 'floor', 0.78, 0.62, 1),
        recordPlacement('floor_lamp', 'floor', 0.24, 0.70, 2),
        recordPlacement('framed_show_poster', 'wall', 0.55, 0.32, 3),
      ],
    };
    await resumeFixture(page, visual, isMobile, save, errors);
    const { matches: [grip] } = await visual.bounds('Find the final inventory grip', [figure]);
    const shelf = roomPoint(page, 141, 84);
    await drag(page, visual, isMobile, at(grip, 0.5, 0.5), { x: shelf.x, y: shelf.y + fingerOffset(page, isMobile) });
    let placed;
    await expect.poll(async () => (placed = await readState(page)).revision).toBe(save.revision + 1);
    expect(placed.placements).toHaveLength(5);
    expect(placed.placements.at(-1)).toMatchObject({ item_id: 'vintage_figure', surface_id: 'shelf' });
    await compactEmptyTray(page, visual, info, 'empty-tray-portrait');

    await page.reload();
    await action(page, visual, isMobile, 'Continuar');
    await compactEmptyTray(page, visual, info, 'empty-tray-restored');
    expect(await readState(page)).toEqual(placed);
    await page.setViewportSize({ width: 844, height: 390 });
    await compactEmptyTray(page, visual, info, 'empty-tray-landscape');
    expect(await readState(page)).toEqual(placed);
    expect(errors).toEqual([]);
  });

test('a small placed reward can be selected and returned to the inventory exactly once',
  async ({ page, visual, isMobile }, info) => {
    test.skip(!placementAssistance, 'The contextual inventory-return action lands with CH-03B');
    await page.setViewportSize({ width: 844, height: 390 });
    const errors = [];
    const save = {
      schema_version: 1, revision: 2,
      owned_item_ids: [...starterItems, 'vintage_figure'],
      completed_activity_ids: ['nataliana_lake_creature'],
      placements: [
        recordPlacement('sofa', 'floor', 0.45, 0.62, 0),
        recordPlacement('plant', 'floor', 0.73, 0.64, 1),
        recordPlacement('floor_lamp', 'floor', 0.24, 0.70, 2),
        recordPlacement('vintage_figure', 'shelf', 0.5, 0.5, 3),
      ],
    };
    await resumeFixture(page, visual, isMobile, save, errors);
    const { png } = await visual.bounds('Start with an empty open tray and the figurine in the room', ['8ba19a']);
    await recordFrame(info, 'placed-reward-before-selection', png);
    await tapOrClick(page, isMobile, roomPoint(page, 148.5, 75));
    const contextual = { x: 10, y: 75, width: 177, height: 34 };
    const find = await canvasLabels(page, ['Guardar no inventário'], isMobile ? [] : ['Guardar no inventário'], 'por', {
      clip: contextual, capture: visual.capture,
    });
    await recordFrame(info, 'tolerant-selection-and-return-action', await visual.capture());
    expect(await readState(page)).toEqual(save);
    await tapOrClick(page, isMobile, find('Guardar no inventário'));
    let returned;
    await expect.poll(async () => (returned = await readState(page)).revision).toBe(save.revision + 1);
    expect(returned).toEqual({ ...save, revision: save.revision + 1, placements: save.placements.slice(0, -1) });
    const { png: tray } = await visual.bounds('Only the returned figurine remains visible in the side tray', ['8ba19a'], {
      matchesFrame: ([item]) => item.left > page.viewportSize().width - 198,
    });
    const inventoryName = await canvasLabels(page, ['Estatueta'], [], 'por', {
      clip: { x: 692, y: 206, width: 136, height: 67 }, capture: visual.capture,
    });
    expect(inventoryName('Estatueta').x).toBeGreaterThan(692);
    await recordFrame(info, 'reward-back-in-inventory', tray);
    await page.reload();
    await action(page, visual, isMobile, 'Continuar');
    const { matches: [item] } = await visual.bounds('Returned reward is still in the tray after reload', ['8ba19a']);
    expect(item.left).toBeGreaterThan(page.viewportSize().width - 198);
    expect(await readState(page)).toEqual(returned);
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
