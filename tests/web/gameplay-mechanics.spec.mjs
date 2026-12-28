import { homeDock, hasLocalPaint, portrait, resumePortrait, playfield } from './portrait-fixture.mjs';
import { getArtifactResource } from './artifact-probe.mjs';
import { existsSync, readFileSync } from 'node:fs';
import { expect } from '@playwright/test';
import { PNG } from 'playwright-core/lib/utilsBundle';
import { packedEntryScene } from '../../tools/hosting/entry-scene.mjs';
import { primaryMenuClip, contextualClip, decorationHudClip, homeClip, returnLabel, storageLabel, tapOrClick, toggleTray, villageLabel } from './canvas-input.mjs';
import { readSaveSlot, seedSaveSlots, starterItems } from './ch02-storage.mjs';
import { test } from './canvas-frames.mjs';
import { checkPackedMechanicsArt, hasAzulejo, hasMechanicsArt, mechanicsSpriteBounds, withMechanicsArt } from './mechanics-art-probes.mjs';
import { advanceSetup, dialogueActionClip, speechPanelClip, hasDialogue, hasPackedDialogue } from './dialogue-fixture.mjs';
import { hasPaint, afterSuccessfulMutation, hasNarrative, hasPackedNarrative } from './narrative-fixture.mjs';
import { cropScreenshot, screenshotColorBounds } from './screenshot-bounds.mjs';
import { hasSurfaceGrid, gridFloorAnchor, hasRoomCamera, hasPackedRoomCamera, hasHomePresentation, hasPackedHomePresentation, roomSize, floorTop, floorHeight, sofaEdge, shelfCenter, items as cameraItems,
  logicalRoom as cameraRoom, logicalX, logicalY as cameraY, roomPoint as exactRoomPoint, resetExpectedCamera, pointerForAnchor } from './room-geometry-fixture.mjs';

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

const mechanicsTest = test.extend({
  visual: async ({ visual }, use) => use(withMechanicsArt(visual)),
});

const renderedColors = hasMechanicsArt ? {
  ...placeholderColors, sofa: '@sofa', lamp: '@lamp', plant: '@plant', shelf: '@shelf', poster: '@poster',
} : placeholderColors;
const figureProbe = hasMechanicsArt ? '@figure' : '8ba19a';
const searchPoints = hasMechanicsArt
  ? [[0.21, 0.60], [0.82, 0.82], [0.49, 0.65]]
  : [[0.18, 0.48], [0.75, 0.65], [0.48, 0.77]];

const runtime = path => existsSync(new URL('../../' + path, import.meta.url));
const hasCabinet = runtime('assets/art/v02/cabinet.svg');
const roomFirst = runtime('scenes/home/decoration_inventory.gd');
const traySide = (page, grip) => portrait ? grip.top > logicalRoom(page).top + logicalRoom(page).height
  : hasHomePresentation ? grip.left + grip.width < logicalRoom(page).left
  : grip.left > page.viewportSize().width - 198;
const placementAssistance = runtime('scripts/domain/placement_resolver.gd');
const adaptiveTouch = placementAssistance && readFileSync(
  new URL('../../scenes/home/decoration_home.gd', import.meta.url), 'utf8').includes('static func _adaptive_touch_lift(');
const validCue = hasSurfaceGrid ? '086559' : placementAssistance ? '3c6448' : placeholderColors.valid;
const rejectedCue = placementAssistance ? '9c3a40' : placeholderColors.rejected;
const snapCue = '725019';
const readState = async page => JSON.parse(await readSaveSlot(page));

test.skip(Boolean(process.env.HOSTING_URL), 'Mechanics checks run against the local CI artifact');

async function action(page, visual, isMobile, label, clip) {
  await visual.step('Activate ' + label, async () => {
    // The menu moves its enabled primary action to the first row. Read
    // that button directly so the illustration does not trigger repeated
    // full-screen OCR passes during save/reload scenarios.
    if (hasSurfaceGrid && !clip && ['Novo jogo', 'Continuar'].includes(label)) {
      clip = primaryMenuClip(page);
    }
    const find = await visual.labels([label], [label], 'por', { clip });
    await tapOrClick(page, isMobile, find(label));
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
    const state = JSON.parse(serialized);
    expect(state.schema_version).toBe(hasPaint ? 3 : hasNarrative ? 2 : 1);
    if (hasPaint) expect(state.personalization).toEqual({});
    if (hasNarrative) expect(state.completed_dialogue_episode_ids).toEqual([]);
    return state;
  });
}

async function start(page, errors) {
  page.on('pageerror', error => errors.push(error.message));
  page.on('console', message => {
    if (message.type() === 'error') errors.push(message.text());
  });
  const info = await (await getArtifactResource(page, '/build-info.json')).json();
  const pack = await getArtifactResource(page, '/' + info.entrypoint.replace(/\.html$/, '.pck'));
  const body = await pack.body();
  expect(packedEntryScene(body)).toBe('shell');
  expect(hasPackedDialogue(body), 'Packed presenter must match the checked-out runtime').toBe(hasDialogue);
  expect(hasPackedNarrative(body), 'Packed narrative must match the checked-out runtime').toBe(hasNarrative);
  expect(hasPackedRoomCamera(body), 'Packed camera must match the checked-out runtime').toBe(hasRoomCamera);
  expect(hasPackedHomePresentation(body), 'Packed Home presentation must match the checked-out runtime')
    .toBe(hasHomePresentation);
  checkPackedMechanicsArt(body);
  resetExpectedCamera(page);
  await page.goto('/');
  await page.waitForURL('**/' + info.entrypoint);
}

function at(rect, x, y) {
  return { x: Math.round(rect.left + x * rect.width), y: Math.round(rect.top + y * rect.height) };
}

function logicalRoom(page) {
  return cameraRoom(page);
}

// These targets lie in the interior of the portrait playfield with bottom anchors
// or a center grab. The reference displacement is independently known there.
function referenceLift(page, isMobile) {
  const { width, height } = page.viewportSize();
  return placementAssistance && isMobile ? Math.min(width, height) * 48 / 360 : 0;
}

function overlayPoint(page, x, y, fromBottom = false) {
  const { width, height } = page.viewportSize();
  const scale = Math.min(width, height) / 360;
  return { x: Math.round(x * scale), y: fromBottom ? height - Math.round(y * scale) : Math.round(y * scale) };
}

function stageMatches(page, [wall, floor, horizon]) {
  const room = logicalRoom(page);
  if (hasMechanicsArt) {
    return ['left', 'top', 'width', 'height'].every(key => Math.abs(wall[key] - room[key]) <= 1);
  }
  const acrossViewport = area => area.left === 0 && area.width === page.viewportSize().width;
  return [wall, floor, horizon].every(acrossViewport) && wall.top === 0
    && floor.top + floor.height === page.viewportSize().height
    && Math.abs(horizon.top + (horizon.height - 1) / 2 - at(room, 0, floorTop / roomSize.height).y) <= 2;
}

const stageColors = hasMechanicsArt ? ['@stage'] : [placeholderColors.wall, placeholderColors.floor, placeholderColors.horizon];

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

// Controls share the same bottom action row for a selected piece and its palette.
const selectionClip = page => homeClip(page, 10, -63, 340, 46);
const returnClip = page => hasLocalPaint ? selectionClip(page) : contextualClip(page);

async function selectionAction(page, visual, isMobile, label) {
  // Like the tray's other controls, a touch-only tap has no mouse hover.
  // Require a unique visible label, and verify each action by its outcome.
  const clip = ['Cancelar', 'Guardar'].includes(label) ? homeClip(page, 40, -57, 123, 34) : selectionClip(page);
  const find = await visual.labels([label], isMobile ? [] : [label], 'por', { clip });
  await tapOrClick(page, isMobile, find(label));
}

test('paint previews a wall swatch before committing and restoring it on reload', async ({ page, visual, isMobile }, info) => {
  test.skip(!hasPaint, 'The palette requires the v3 runtime');
  const errors = [];
  await start(page, errors);
  const initial = await newGame(page, visual, isMobile);
  if (homeDock) {
    await toggleTray(page, visual, isMobile, true);
    if (hasLocalPaint) {
      await visual.labels(['Guardados'], [], 'por', { clip: homeClip(page, 12, -139, 170, 33) });
      await tapOrClick(page, isMobile, roomPoint(page, 120, 80));
      await selectionAction(page, visual, isMobile, 'Personalizar');
    } else await action(page, visual, isMobile, 'Cores', homeClip(page, 85, -145, 115, 44));
  } else await action(page, visual, isMobile, 'Personalizar');
  const field = playfield(page);
  const depth = Math.ceil((hasLocalPaint ? 265 : 186) * Math.min(field.width / 360, field.height / 640));
  const panel = { ...field, y: field.height - depth, height: depth };
  const room = { ...field, height: field.height - depth };
  const { matches: [chip] } = await visual.bounds('Find the sage swatch', ['97be8c'], { clip: panel });
  const point = at(chip, .5, .5);
  await tapOrClick(page, isMobile, { x: panel.x + point.x, y: panel.y + point.y });
  const checkWall = () => visual.bounds('Sage paint covers the wall', ['97be8c'], {
    clip: room, matchesFrame: ([wall]) => wall.count > field.width * 40,
  });
  await checkWall();
  expect(await readState(page)).toEqual(initial);
  await info.attach('wall-preview', { body: await visual.capture(), contentType: 'image/png' });
  if (hasLocalPaint) await selectionAction(page, visual, isMobile, 'Aplicar');
  else await action(page, visual, isMobile, 'Aplicar', panel);
  const expected = { ...initial, revision: initial.revision + 1, personalization: { living_room: { wall: 'sage' } } };
  await expect.poll(() => readState(page)).toEqual(expected);
  await page.reload();
  await action(page, visual, isMobile, 'Continuar');
  await checkWall();
  expect(await readState(page)).toEqual(expected);
  expect(errors).toEqual([]);
});

test('local sofa finish survives storage, replacement and reload without a duplicate',
  async ({ page, visual, isMobile }, info) => {
    test.skip(!hasLocalPaint, 'Contextual editing lands with the per-piece masks');
    await page.setViewportSize({ width: 390, height: 844 });
    const errors = [];
    const seed = {
      schema_version: 3, revision: 4, owned_item_ids: starterItems, completed_activity_ids: [],
      completed_dialogue_episode_ids: [], personalization: {},
      placements: [recordPlacement('sofa', 'floor', 0.5, 0.75, 0)],
    };
    await resumeFixture(page, visual, isMobile, seed, errors);
    const lilac = 'baa6d8';
    const chip = homeClip(page, 266, -164, 84, 48);
    const select = async label => selectionAction(page, visual, isMobile, label);
    const preview = async () => {
      await select('Personalizar');
      const { matches: [swatch] } = await visual.bounds('The lilac swatch is available', [lilac], { clip: chip });
      const point = at(swatch, .5, .5);
      await tapOrClick(page, isMobile, { x: chip.x + point.x, y: chip.y + point.y });
      await visual.bounds('Lilac is restricted to the upholstery above the editor', [lilac], {
        clip: { x: 0, y: 0, width: 390, height: 556 },
        matchesFrame: ([seat]) => seat.width > 97 && seat.width < 113 && seat.height < 57 && seat.count > 950,
      });
      expect(await readState(page)).toEqual(seed);
    };
    await visual.bounds('A furnished room opens with no local color override', ['ed806d'], {
      absent: [lilac], matchesFrame: ([paint]) => paint.count > 1200,
    });
    await tapOrClick(page, isMobile, roomPoint(page, 120, 150));
    await preview();
    await select('Cancelar');
    await visual.bounds('Cancel restores the upholstery and closes the palette', ['ed806d'], {
      absent: [lilac], matchesFrame: ([paint]) => paint.count > 1200,
    });
    expect(await readSaveSlot(page)).toBe(JSON.stringify(seed));
    await preview();
    await recordFrame(info, 'local-sofa-preview', await visual.capture());
    await select('Aplicar');
    const painted = { ...seed, revision: 5, personalization: { living_room: { sofa: 'lilac' } } };
    await expect.poll(() => readState(page)).toEqual(painted);
    await select('Guardar');
    const stored = { ...painted, revision: 6, placements: [] };
    await expect.poll(() => readState(page)).toEqual(stored);
    // The full-frame bounds distinguish one colored tile from either a
    // second tile or a stale copy of the same finish left in the room.
    const { matches: [tile], png } = await visual.bounds('Only the first stored tile shows the lilac finish', [lilac], {
      matchesFrame: ([box]) => box.top > 740 && box.left < 40 && box.width > 40 && box.width < 59,
    });
    await recordFrame(info, 'stored-sofa-finish', png);
    await tapOrClick(page, isMobile, at(tile, .5, .5));
    const target = gridFloorAnchor(14, 40, 'sofa');
    await tapOrClick(page, isMobile, roomPoint(page, target.x, target.y));
    const replaced = { ...stored, revision: 7, schema_version: 5, furniture: {},
      grid: { sofa: { surface_id: 'floor', column: 14, row: 40 } } };
    await expect.poll(() => readState(page)).toEqual(replaced);
    const onFloor = () => visual.bounds('Exactly one colored sofa at the saved front-row location', [lilac], {
      matchesFrame: ([seat]) => {
        const spot = roomPoint(page, target.x, target.y);
        // The exact-color probe ends above the shaded apron and wooden legs.
        // Compare the solid upholstery with the projected 68 × 34 sprite.
        const scale = logicalRoom(page).width / 240 * target.scale;
        return Math.abs(seat.left + seat.width / 2 - spot.x) < 3
          && Math.abs(seat.width - 64 * scale) < 3 && seat.count > 1600
          && Math.abs(seat.top - (spot.y - 33 * scale)) < 3
          && Math.abs(seat.top + seat.height - (spot.y - 11 * scale)) < 3;
      },
    });
    await onFloor();
    await page.reload();
    resetExpectedCamera(page);
    await action(page, visual, isMobile, 'Continuar');
    await onFloor();
    expect(await readState(page)).toEqual(replaced);
    expect(errors).toEqual([]);
  });

mechanicsTest('room persists a valid mouse or touch drop across reload', async ({ page, visual, isMobile }, info) => {
  test.skip(!runtime('scenes/home/decoration_home.gd'), 'CH-03 runtime has not landed');
  const errors = [];
  await visual.step('Load the shell', () => start(page, errors));
  const current = await newGame(page, visual, isMobile);
  if (homeDock) await toggleTray(page, visual, isMobile, true);
  const drop = hasSurfaceGrid ? gridFloorAnchor(14, 40, 'sofa') : { x: 0.43 * roomSize.width, y: 153 };
  const roomAndSofa = async (name, restored = false) => {
    const probe = hasSurfaceGrid && restored ? '@sofa:room:' + drop.scale : renderedColors.sofa;
    if (!roomFirst) return visual.bounds(name, [placeholderColors.roomFrame, renderedColors.sofa]);
    const { matches } = await visual.bounds(name, [...stageColors, probe], {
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
      await drag(page, visual, true, at(grip, 0.5, 0.5), (hasRoomCamera ? pointerForAnchor(page, drop, { x: 0, y: 0 }, 'sofa', isMobile) : at(room, 0.43, 0.86)), { cancel: true });
      await visual.paint();
      expect(await readState(page)).toEqual(current);
    });
  }

  const committed = await visual.step('Place the sofa and verify the saved revision', async () => {
    await drag(page, visual, isMobile, at(grip, 0.5, 0.5), (hasRoomCamera ? pointerForAnchor(page, drop, { x: 0, y: 0 }, 'sofa', isMobile) : at(room, 0.43, 0.86)));
    let state;
    if (hasSurfaceGrid) {
      await expect.poll(async () => (state = await readState(page)).grid).toEqual({
        sofa: { surface_id: 'floor', column: 14, row: 40 },
      });
      expect(state).toEqual({ ...current, revision: current.revision + 1, schema_version: 5,
        grid: state.grid, furniture: {} });
    } else await expect.poll(async () => (state = await readState(page)).placements).toMatchObject([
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
    if (isMobile) {
      // Godot installs the rotation overlay when the game starts. Observe
      // the loader's completion before testing the overlay on a fresh page.
      await expect(page.locator('#status')).toHaveCount(0, { timeout: 20_000 });
      await resumePortrait(page);
    }
    resetExpectedCamera(page);
    await expect(page.locator('canvas')).toBeVisible();
  });
  await action(page, visual, isMobile, 'Continuar');
  ({ matches: [room, grip] } = await roomAndSofa('Locate the restored sofa', true));
  if (hasSurfaceGrid) {
    const anchor = exactRoomPoint(page, drop.x, drop.y);
    expect(Math.abs(grip.top + grip.height - anchor.y)).toBeLessThan(3);
    expect(Math.abs(grip.left + grip.width / 2 - anchor.x)).toBeLessThan(3);
  }
  expect(grip.top).toBeGreaterThan(room.top + room.height / 2);
  expect(grip.left + grip.width).toBeLessThan(room.left + room.width);
  expect(await readState(page)).toEqual(committed);
  expect(errors).toEqual([]);
});

mechanicsTest('room scrolls on touch outside the drag grips', async ({ page, visual, isMobile }) => {
  test.skip(!isMobile || !runtime('scenes/home/decoration_home.gd'), 'CH-03 touch scroll needs a mobile runtime');
  const errors = [];
  if (!roomFirst) await page.setViewportSize({ width: 844, height: 390 });
  // Five starter thumbnails fit across the new tray. Add earned items to
  // exercise the same overflow gesture and require the save to stay intact.
  let original;
  if (homeDock) {
    original = {
      schema_version: 1, revision: 5, owned_item_ids: [...starterItems, 'framed_show_poster', 'vintage_figure'],
      completed_activity_ids: ['davi_show_poster', 'nataliana_lake_creature'], placements: [],
    };
    await resumeFixture(page, visual, true, original, errors);
    await toggleTray(page, visual, true, true);
  } else {
    await visual.step('Load the shell', () => start(page, errors));
    original = await newGame(page, visual, true);
  }
  const { sofa, lamp, plant } = renderedColors;
  const gripColors = roomFirst ? [sofa, plant] : [sofa];
  const { matches: [initialGrip, initialPlant] } = await visual.bounds('Locate inventory grips', gripColors);
  if (roomFirst) {
    const name = homeDock ? at(initialPlant, 0.5, 0.5) : at(initialGrip, 2.25, 0.5);
    await drag(page, visual, true, name, { x: name.x - (homeDock ? 52 : 135), y: name.y });
    await visual.bounds('Verify the portrait tray scrolled horizontally', [plant], {
      matchesFrame: ([grip]) => grip.left < initialPlant.left - 5,
    });
    await page.setViewportSize({ width: 844, height: 390 });
    if (portrait) {
      await resumePortrait(page);
      // The tray stays horizontal. Swipe it back to the first item after
      // resuming to prove the interrupted scroll did not capture new taps.
      const { matches: [afterTurn] } = await visual.bounds('Find second grip after rotation', [plant]);
      const from = at(afterTurn, homeDock ? 0.5 : 2.25, 0.5);
      await drag(page, visual, true, from, { x: from.x + 135, y: from.y });
      await visual.bounds('Recover the original tray order', [sofa, plant], {
        matchesFrame: ([a, b]) => traySide(page, a) && b.left > a.left + a.width
          && Math.abs(a.left - initialGrip.left) < 3,
      });
    } else {
    const { matches: [rotatedGrip, rotatedPlant] } = await visual.bounds('Locate the rotated tray', gripColors, {
      matchesFrame: ([grip, nextGrip]) => traySide(page, grip)
        && nextGrip.top > grip.top + grip.height,
    });
    const rotatedName = hasHomePresentation ? { x: at(rotatedGrip, 0.5, 0.5).x, y: 162 }
      : at(rotatedGrip, 2.25, 0.5);
    await drag(page, visual, true, rotatedName, { x: rotatedName.x, y: rotatedName.y - (hasHomePresentation ? 80 : 135) });
    await visual.bounds('Verify the landscape tray scrolled vertically', [plant], {
      matchesFrame: ([grip]) => grip.top < rotatedPlant.top - 3,
    });
    }
  } else {
    const grip = at(initialGrip, 0.5, 0.5);
    const name = { x: Math.round((grip.x + 810) / 2), y: grip.y };
    await drag(page, visual, true, name, { x: name.x, y: name.y - 135 });
    await visual.bounds('Verify the lamp scrolled into view', [renderedColors.lamp]);
  }
  expect(await readState(page)).toEqual(original);
  expect(errors).toEqual([]);
});

// Five normal zoom increments bring the room edges to the top and bottom
// of a 360x543 portrait display. At complete fit the controls no longer
// overlap any part of a legal wall or floor.
const edgeZoom = 1.15 ** 5;

// The floor grain can contain isolated pixels of plinth paint. Follow
// the horizontal band, including the parts beside the zoomed sofa, and
// require at least four full rows' worth of ink in that same band.
function plinthBottom(png) {
  const { data, width, height } = PNG.sync.read(png);
  let ink = 0, bottom = -1;
  for (let y = 0; y < height; y++) {
    let row = 0;
    for (let x = 0; x < width; x++) {
      if (data.readUInt32BE(4 * (y * width + x)) >>> 8 === 0xb46a45) row++;
    }
    ink = row >= width / 3 ? ink + row : 0;
    if (ink >= width * 4) bottom = y + 1;
  }
  return bottom;
}

async function magnifyPortrait(page, visual, isMobile, furniture) {
  // At maximum zoom a legal wall cell projects beneath ZoomIn. The
  // lower-floor test keeps five increments to frame the near edge.
  const steps = hasSurfaceGrid && !furniture ? 7 : 5;
  for (let i = 0; i < steps; ++i) {
    await tapOrClick(page, isMobile, homeDock ? { x: 329, y: 31 } : { x: 274, y: 438 });
    await visual.paint();
  }
  resetExpectedCamera(page, Math.min(2.5, 1.15 ** steps));
  const seam = roomPoint(page, 120, floorTop);
  // The shelf and anti-aliased wood grain can also contain this brown.
  // Check the whole strip unless a furnishing actually crosses the plinth.
  // In the lower-floor case the sofa and lamp shade cover two spans. Check
  // both clear intervals, derived from their independently known bounds.
  const field = playfield(page);
  let intervals = [[field.x, field.x + field.width]];
  if (furniture) {
    const edge = (item, halfWidth) => roomPoint(page, item.x * roomSize.width + halfWidth, floorTop).x;
    const halfSofa = cameraItems.sofa.width / 2;
    intervals = [[field.x, edge(furniture.sofa, -halfSofa)],
      [edge(furniture.sofa, halfSofa), edge(furniture.lamp, -cameraItems.lamp.width / 2)]];
  }
  for (const [x, end] of intervals) {
    const band = { x, y: seam.y - 20, width: end - x, height: 40 };
    await visual.bounds('The magnified plinth reaches its projected Y', ['b46a45'], {
      clip: band,
      matchesFrame: ([board]) => board.width === band.width && board.count >= band.width * 4
        && Math.abs(band.y + (hasSurfaceGrid ? plinthBottom(visual.lastFrame())
          : board.top + board.height) - seam.y) < 4,
    });
  }
}

mechanicsTest('seamless room stays fixed and blocks a covered effective anchor', async ({ page, visual, isMobile }) => {
  test.skip(!roomFirst, 'Room-first runtime lands separately from its tests');
  await page.setViewportSize(portrait ? { width: 360, height: 543 } : { width: 844, height: 390 });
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
  if (homeDock) await toggleTray(page, visual, isMobile, true);
  const { roomFrame, shelf, poster, sofa, lamp } = renderedColors;
  const valid = validCue;
  const rejected = rejectedCue;
  const landmarks = [...stageColors, ...[shelf, poster, sofa].map(id => homeDock ? id + ':room' : id)];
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
  const controls = ['Inventário', 'Ver sala'];
  const inventoryButton = homeDock ? null : portrait
    ? (await visual.labels(controls, controls, 'por', { clip: decorationHudClip(page) }))('Inventário')
    : hasHomePresentation ? { x: 707, y: 36 } : overlayPoint(page, 210, 33);
  if (homeDock) await toggleTray(page, visual, isMobile, false);
  else await tapOrClick(page, isMobile, inventoryButton);
  await visual.bounds('Collapsed tray keeps the wall, shelf and furniture stationary', landmarks, {
    absent: [roomFrame, lamp], matchesFrame: sameGeometry,
  });
  if (homeDock) await toggleTray(page, visual, isMobile, true);
  else await tapOrClick(page, isMobile, inventoryButton);
  await visual.bounds('Reopened tray keeps the stage fixed', [...landmarks, lamp], { matchesFrame: sameGeometry });

  // This legal wall point is covered by the header in edit mode and exposed in overview.
  const wallX = hasSurfaceGrid ? 158 : homeDock ? 164 : 96;
  const wallY = hasSurfaceGrid ? 84.7 : 13;
  const target = portrait ? roomPoint(page, wallX, wallY) : hasHomePresentation ? { x: 547, y: 36 } : overlayPoint(page, 323, 33);
  const placement = logicalRoom(page);
  const savedAnchor = at(placement, 0.52, 0.5 * floorTop / roomSize.height);
  const grab = at(geometry[stageColors.length + 1], 0.52, 0.77);
  // The top ramp reduces displacement at this landscape HUD target. Keep the
  // same anchor assertion in Room View after the recorded in-viewport release.
  const lift = adaptiveTouch && isMobile ? 47 : referenceLift(page, isMobile);
  const release = hasRoomCamera ? pointerForAnchor(page, { x: logicalX(page, target.x), y: cameraY(page, target.y) },
    { x: grab.x - savedAnchor.x, y: grab.y - savedAnchor.y }, 'poster', isMobile)
    : { x: target.x + grab.x - savedAnchor.x, y: target.y + grab.y - savedAnchor.y + lift };
  expect(release.y).toBeGreaterThan(62);
  let coveredGrab = grab, coveredRelease = release;
  if (portrait) {
    await magnifyPortrait(page, visual, isMobile);
    const origin = exactRoomPoint(page, 0.52 * roomSize.width, floorTop * 0.5);
    const offset = { x: 0, y: hasSurfaceGrid ? 105 : 55 };
    coveredGrab = { x: origin.x, y: origin.y + offset.y };
    coveredRelease = pointerForAnchor(page, { x: wallX, y: wallY }, offset, 'poster', isMobile);
  }
  await drag(page, visual, isMobile, coveredGrab, coveredRelease, {
    beforeRelease: () => visual.bounds('Exposed pointer previews a rejected anchor beneath the HUD', [rejected], {
      absent: [valid],
    }),
  });
  expect(await readState(page)).toEqual(save);

  if (portrait) {
    // A native touch drag has no hover target. Require a unique rendered
    // label and verify each tap through the resulting tray and room state.
    if (homeDock) await toggleTray(page, visual, isMobile, false);
    const overview = await visual.labels(['Ver sala'], isMobile ? [] : ['Ver sala'], 'por', {
      clip: decorationHudClip(page),
    });
    await tapOrClick(page, isMobile, overview('Ver sala'));
    resetExpectedCamera(page);
  } else await tapOrClick(page, isMobile, hasHomePresentation ? { x: 794, y: 36 } : target);
  const overviewLandmarks = hasSurfaceGrid ? ['@stage:overview', ...landmarks.slice(1)] : landmarks;
  await visual.bounds('Room view hides the tray while keeping the same geometry', overviewLandmarks, {
    absent: [roomFrame, lamp], matchesFrame: sameGeometry,
  });
  await drag(page, visual, isMobile, grab, release, {
    beforeRelease: () => visual.bounds('The same offset anchor is valid with the HUD hidden', [valid], { absent: [rejected] }),
  });
  let moved;
  await expect.poll(async () => (moved = await readState(page)).revision).toBe(save.revision + 1);
  if (hasSurfaceGrid) {
    expect(moved.grid).toEqual({ framed_show_poster: { surface_id: 'wall', column: 36, row: 14 } });
    expect(moved.placements).toEqual([save.placements[0]]);
  } else {
    const posted = moved.placements.find(entry => entry.item_id === 'framed_show_poster');
    expect(posted.surface_id).toBe('wall');
    expect(posted.x).toBeCloseTo((target.x - placement.left) / placement.width, 2);
    expect(posted.y).toBeCloseTo((target.y - placement.top) / (placement.height * floorTop / roomSize.height), 2);
  }
  expect(moved.placements.find(entry => entry.item_id === 'sofa')).toEqual(save.placements[0]);

  if (portrait) {
    const edit = await visual.labels([returnLabel], isMobile ? [] : [returnLabel], 'por', {
      clip: homeDock ? contextualClip(page) : { x: 10, y: 500, width: 66, height: 27 },
    });
    await tapOrClick(page, isMobile, edit(returnLabel));
  } else await tapOrClick(page, isMobile, overlayPoint(page, 35, 33, true));
  if (homeDock) await toggleTray(page, visual, isMobile, true);
  await visual.bounds('Leaving room view restores the expanded tray', [lamp]);
  expect(errors).toEqual([]);
});

mechanicsTest('decoration cancels active drags on orientation and visibility changes', async ({ page, visual, isMobile }) => {
  test.skip(!roomFirst, 'Room-first runtime lands separately from its tests');
  await page.setViewportSize({ width: 390, height: 844 });
  const errors = [];
  await start(page, errors);
  const before = await newGame(page, visual, isMobile);
  const { sofa, plant } = renderedColors;
  const valid = validCue;
  const rejected = rejectedCue;
  if (homeDock) await toggleTray(page, visual, isMobile, true);
  const stageAndGrip = async () => {
    const { matches } = await visual.bounds('Locate inventory sofa and the continuous environment', [...stageColors, sofa], {
      matchesFrame: matches => stageMatches(page, matches),
    });
    return at(matches.at(-1), 0.5, 0.5);
  };
  let source = await stageAndGrip();
  let destination = (hasRoomCamera ? pointerForAnchor(page, { x: roomSize.width * 0.49, y: hasSurfaceGrid ? 155 : 142 }, { x: 0, y: 0 }, 'sofa', isMobile) : at(logicalRoom(page), 0.49, 0.84));
  if (!isMobile) {
    const setOpen = open => homeDock ? toggleTray(page, visual, false, open)
      : tapOrClick(page, false, overlayPoint(page, 210, 33));
    await setOpen(false);
    await visual.bounds('Inventory button hides the tray before the drag', stageColors, { absent: [sofa, plant] });
    await setOpen(true);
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
    await setOpen(true);
    source = await stageAndGrip();
  }
  await drag(page, visual, isMobile, source, destination, {
    beforeRelease: async () => {
      await visual.bounds('Placement preview is active before the resize', [valid]);
      await page.setViewportSize({ width: 844, height: 390 });
      if (isMobile) await resumePortrait(page, { width: 360, height: 640 });
      else if (portrait) await page.setViewportSize({ width: 1024, height: 640 });
      await visual.bounds('The new layout rendered and the drag was canceled before release', [...stageColors, sofa], {
        absent: [valid, rejected], matchesFrame: matches => stageMatches(page, matches)
          && traySide(page, matches.at(-1)),
      });
    },
  });
  expect(await readState(page)).toEqual(before);

  source = await stageAndGrip();
  destination = (hasRoomCamera ? pointerForAnchor(page, { x: roomSize.width * 0.49, y: hasSurfaceGrid ? 155 : 142 }, { x: 0, y: 0 }, 'sofa', isMobile) : at(logicalRoom(page), 0.49, 0.84));
  await drag(page, visual, isMobile, source, destination);
  await expect.poll(async () => (await readState(page)).revision).toBe(before.revision + 1);
  expect(errors).toEqual([]);
});

function roomPoint(page, x, y) {
  return at(logicalRoom(page), x / roomSize.width, y / roomSize.height);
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

mechanicsTest('placement assistance previews the saved snap, offsets only touch, and rejects a distant drop',
  async ({ page, visual, isMobile }, info) => {
    test.skip(!placementAssistance, 'CH-03B resolver and gesture feedback land in the runtime PR');
    await page.setViewportSize(isMobile ? { width: 390, height: 844 } : { width: 1366, height: 768 });
    const errors = [];
    const original = recordPlacement('sofa', 'floor', 0.43, 0.48, 0);
    const save = { schema_version: 1, revision: 7, owned_item_ids: starterItems, completed_activity_ids: [],
      placements: [original] };
    await resumeFixture(page, visual, isMobile, save, errors);

    const { sofa } = renderedColors;
    const { matches: [source] } = await visual.bounds('Locate the confirmed sofa', [sofa]);
    // Do not quantize the saved anchor to an integer CSS pixel before computing
    // the grab offset: at full fit that introduces a false normalized Y error.
    const initialAnchor = (hasRoomCamera ? exactRoomPoint : roomPoint)(page, original.x * roomSize.width, floorTop + original.y * floorHeight);
    const grab = at(source, 0.60, 0.54);
    const dragOffset = { x: grab.x - initialAnchor.x, y: grab.y - initialAnchor.y + referenceLift(page, isMobile) };
    function releaseAt(x, y) {
      if (hasRoomCamera) return pointerForAnchor(page, {x, y},
        { x: grab.x - initialAnchor.x, y: grab.y - initialAnchor.y }, 'sofa', isMobile);
      const intended = roomPoint(page, x, y);
      return { x: intended.x + dragOffset.x, y: intended.y + dragOffset.y };
    }

    const edge = hasSurfaceGrid ? gridFloorAnchor(0, 0, 'sofa') : { x: sofaEdge, y: 146, scale: 1 };
    const near = releaseAt(edge.x - 4, edge.y);
    const snapped = roomPoint(page, edge.x, edge.y);
    const preview = hasSurfaceGrid ? '@sofa:preview:' + edge.scale : sofa;
    const placed = hasSurfaceGrid ? '@sofa:room:' + edge.scale : sofa;
    await drag(page, visual, isMobile, grab, near, {
      beforeRelease: async () => {
        const { png, matches: [item] } = await visual.bounds('Match the furniture to the active snapped anchor',
          [preview, hasSurfaceGrid ? validCue : snapCue], { absent: [rejectedCue] });
        expect(item.left).toBeLessThan(snapped.x);
        if (hasRoomCamera) {
          // The authored sofa fits at the portrait default. Its fill edges
          // must match the prospective sprite around the approved pivot.
          const right = roomPoint(page, edge.x + (cameraItems.sofa.width - cameraItems.sofa.pivotX) * edge.scale - (hasMechanicsArt ? 0 : 2), 146).x;
          expect(Math.abs(item.left + item.width - right)).toBeLessThan(4);
          expect(Math.abs(item.left - roomPoint(page, edge.x - cameraItems.sofa.pivotX * edge.scale + (hasMechanicsArt ? 0 : 2), 146).x)).toBeLessThan(4);
        } else expect(item.left + item.width).toBeLessThan(initialAnchor.x);
        expect(item.top + item.height).toBeCloseTo(snapped.y - logicalRoom(page).height * (hasMechanicsArt ? 0 : 3) / roomSize.height, -1);
        if (isMobile) expect(near.y - item.top).toBeGreaterThan(item.height);
        expect(await readState(page)).toEqual(save);
        await recordFrame(info, 'active-snap-and-faint-source', png);
      },
    });
    let moved;
    await expect.poll(async () => (moved = await readState(page)).revision).toBe(save.revision + 1);
    if (hasSurfaceGrid) {
      expect(moved.grid).toEqual({ sofa: { surface_id: 'floor', column: 0, row: 0 } });
      expect(moved.placements).toEqual([]);
      expect(moved.schema_version).toBe(5);
      expect(await readSaveSlot(page, 'backup')).toBe(JSON.stringify(save));
    } else {
      expect(moved.placements).toHaveLength(1);
      expect(moved.placements[0]).toMatchObject({ item_id: 'sofa', surface_id: 'floor', order: 1 });
      expect(moved.placements[0].x).toBeCloseTo(sofaEdge / roomSize.width, 4);
      expect(moved.placements[0].y).toBeCloseTo((146 - floorTop) / floorHeight, 2);
    }

    const { matches: [confirmed] } = await visual.bounds('Locate the confirmed snapped sofa', [placed], {
      absent: [validCue, snapCue],
    });
    const newAnchor = hasSurfaceGrid ? exactRoomPoint(page, edge.x, edge.y) : hasRoomCamera
      ? exactRoomPoint(page, moved.placements[0].x * roomSize.width, floorTop + moved.placements[0].y * floorHeight)
      : roomPoint(page, sofaEdge, 146);
    const grip = at(confirmed, 0.5, 0.5);
    const destination = (x, y) => {
      if (hasRoomCamera) return pointerForAnchor(page, {x, y},
        { x: grip.x - newAnchor.x, y: grip.y - newAnchor.y }, 'sofa', isMobile);
      const intended = roomPoint(page, x, y);
      return { x: intended.x + grip.x - newAnchor.x, y: intended.y + grip.y - newAnchor.y + referenceLift(page, isMobile) };
    };
    await drag(page, visual, isMobile, grip, destination(hasRoomCamera ? 112 : 68, 90), {
      beforeRelease: async () => {
        const { png } = await visual.bounds('A far drop has an invalid visual cue', [rejectedCue], {
          absent: [validCue, snapCue, placed],
        });
        await recordFrame(info, 'active-invalid-drop', png);
      },
    });
    const { matches: [restored] } = await visual.bounds('An invalid release restores the confirmed sofa', [placed], {
      absent: [rejectedCue],
    });
    expect(restored).toEqual(confirmed);
    expect(await readState(page)).toEqual(moved);

    expect(errors).toEqual([]);
  });

mechanicsTest('placement assistance preserves an exact unsnapped destination from a confirmed placement',
  async ({ page, visual, isMobile }, info) => {
    test.skip(!placementAssistance, 'CH-03B resolver and gesture feedback land in the runtime PR');
    await page.setViewportSize(isMobile ? { width: 390, height: 844 } : { width: 1366, height: 768 });
    const errors = [];
    // The exact post-snap snapshot from the preceding contract, isolated so the
    // slowest matrix of gestures has its own scenario budget.
    const save = { schema_version: 1, revision: 8, owned_item_ids: starterItems, completed_activity_ids: [],
      placements: [recordPlacement('sofa', 'floor', sofaEdge / roomSize.width, (146 - floorTop) / floorHeight, 1)] };
    await resumeFixture(page, visual, isMobile, save, errors);
    const { sofa } = renderedColors;
    const { matches: [confirmed] } = await visual.bounds('Locate the confirmed snapped sofa', [sofa], {
      absent: [snapCue],
    });
    const grip = at(confirmed, 0.5, 0.5);
    const exact = hasSurfaceGrid ? gridFloorAnchor(20, 20, 'sofa') : { x: hasRoomCamera ? 121 : 85, y: 147 };
    const direct = roomPoint(page, exact.x, exact.y);
    const room = logicalRoom(page);
    // Translate the logical delta once. Rounding both absolute anchors first
    // introduces up to a CSS pixel of error in this deliberately short Y move.
    const initialAnchor = (hasRoomCamera ? exactRoomPoint : roomPoint)(page, sofaEdge, 146);
    const destination = hasRoomCamera ? pointerForAnchor(page, exact,
      { x: grip.x - initialAnchor.x, y: grip.y - initialAnchor.y }, 'sofa', isMobile) : {
      x: grip.x + (85 - 26) * room.width / 180,
      y: grip.y + (147 - 146) * room.height / 180 + referenceLift(page, isMobile),
    };
    // Chromium truncates fractional mouse coordinates. The 432 px field
    // needs 1.8 CSS px for a single room unit, so send its nearest pixel.
    if (portrait && !isMobile) {
      destination.x = Math.round(destination.x);
      destination.y = Math.round(destination.y);
    }
    await drag(page, visual, isMobile, grip, destination, {
      beforeRelease: async () => {
        const { png, matches: [item] } = await visual.bounds('A valid unsnapped preview follows the requested anchor',
          [hasSurfaceGrid ? '@sofa:preview:' + exact.scale : sofa, validCue], { absent: [rejectedCue, snapCue] });
        expect(Math.abs(item.left + item.width / 2 - direct.x)).toBeLessThan(3);
        expect(await readState(page)).toEqual(save);
        await recordFrame(info, 'active-direct-drop', png);
      },
    });
    let final;
    await expect.poll(async () => (final = await readState(page)).revision).toBe(save.revision + 1);
    if (hasSurfaceGrid) {
      expect(final.grid).toEqual({ sofa: { surface_id: 'floor', column: 20, row: 20 } });
      expect(final.placements).toEqual([]);
    } else {
      expect(final.placements[0].x).toBeCloseTo(exact.x / roomSize.width, 2);
      expect(final.placements[0].y).toBeCloseTo((147 - floorTop) / floorHeight, 2);
    }
    expect(errors).toEqual([]);
  });

function footprintFromFill(frame, color, clip, depth = 1) {
  if (hasMechanicsArt) {
    const box = mechanicsSpriteBounds(frame, color.slice(1), clip,
      (portrait && clip.height === 268 ? edgeZoom : 1) * depth, hasSurfaceGrid);
    expect(box, 'Find the opaque fitted sprite inside the playfield').not.toBeNull();
    return box;
  }
  const [box] = screenshotColorBounds(cropScreenshot(frame, clip), [color]);
  expect(box.count).toBeGreaterThan(20);
  return { ...box, left: box.left + clip.x, top: box.top + clip.y };
}

function logicalY(page, canvasY) {
  return cameraY(page, canvasY);
}

mechanicsTest('touch reaches the lower floor and a top grab clears the tall lamp', async ({ page, visual, isMobile }, info) => {
  test.skip(!adaptiveTouch || !isMobile, 'CH-03B review requires the adaptive touch runtime and a touch project');
  await page.setViewportSize(portrait ? { width: 360, height: 543 } : { width: 844, height: 390 });
  const errors = [];
  const lampBefore = recordPlacement('floor_lamp', 'floor', 0.71, 0.66, 0);
  const save = { schema_version: 1, revision: 2, owned_item_ids: starterItems, completed_activity_ids: [],
    placements: portrait ? [lampBefore, recordPlacement('sofa', 'floor', 0.44, 0.48, 1)] : [lampBefore] };
  await resumeFixture(page, visual, true, save, errors);
  const { sofa, lamp } = renderedColors;
  const { matches: [grip] } = await visual.bounds('Find the sofa before approaching the floor edge', [sofa]);
  let source = at(grip, 0.5, 0.5);
  if (portrait) {
    if (homeDock) await toggleTray(page, visual, true, true);
    else await action(page, visual, true, 'Inventário', decorationHudClip(page));
    await magnifyPortrait(page, visual, true, { sofa: save.placements[1], lamp: lampBefore });
    if (homeDock) await toggleTray(page, visual, true, false);
    const bottom = exactRoomPoint(page, 0.44 * roomSize.width, floorTop + 0.48 * floorHeight);
    source = { x: bottom.x, y: bottom.y - 4 };
  }
  const client = await visual.session();
  const samples = [];
  await client.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [source] });
  for (const y of portrait ? [460, 501, 531] : hasRoomCamera ? [330, 360, 386] : [314, 350, 386]) {
    const point = { x: hasSurfaceGrid ? roomPoint(page, 124, 127).x : portrait ? 180 : 422, y };
    await client.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [point] });
    const previousAnchor = samples.at(-1)?.previewLogical[1];
    const { png, matches: [outline] } = await visual.bounds('Render the sofa at the exposed floor near pointer Y ' + y, [validCue], {
      absent: [rejectedCue, snapCue],
      matchesFrame: ([outline]) => previousAnchor === undefined
        || logicalY(page, outline.top + outline.height) > previousAnchor + 10,
    });
    const expected = hasSurfaceGrid && gridFloorAnchor(20, [26, 34, 40][samples.length], 'sofa');
    const depth = hasSurfaceGrid ? expected.scale : 1;
    const box = footprintFromFill(png, sofa, portrait ? { x: 0, y: 275, width: 360, height: 268 } : { x: 270, y: 210, width: 315, height: 180 }, depth);
    const anchor = box.top + box.height + (hasMechanicsArt ? 0 : 2) * logicalRoom(page).height / roomSize.height;
    // The grid paints a one-unit stroke across the front contact row.
    // Measure finger clearance from its center. Independently verify the
    // fitted sprite and the saved anchor, even when the stroke hides the feet.
    let contact = anchor;
    if (hasSurfaceGrid) {
      const density = logicalRoom(page).height / roomSize.height;
      contact = outline.top + outline.height - density / 2;
      expect(Math.abs(contact - anchor)).toBeLessThan(density);
      expect(Math.abs(logicalY(page, contact) - expected.y)).toBeLessThan(1);
      expect(Math.abs(logicalY(page, anchor) - expected.y)).toBeLessThan(1);
    }
    samples.push({ pointer: point, previewLogical: [hasSurfaceGrid ? logicalX(page, box.left + box.width / 2) : roomSize.width / 2, logicalY(page, anchor)], clearance: y - contact });
    await recordFrame(info, 'floor-approach-' + y, png);
  }
  expect(samples[0].clearance).toBeGreaterThan(30);
  expect(samples[1].clearance).toBeLessThan(samples[0].clearance);
  expect(samples[2].clearance).toBeLessThan(3);
  expect(samples[2].previewLogical[1]).toBeGreaterThan(hasSurfaceGrid ? 246 : 175);
  expect(await readState(page)).toEqual(save);
  await client.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
  let moved;
  await expect.poll(async () => (moved = await readState(page)).revision).toBe(save.revision + 1);
  const sofaAfter = hasSurfaceGrid ? moved.grid.sofa : moved.placements.find(entry => entry.item_id === 'sofa');
  expect(sofaAfter.surface_id).toBe('floor');
  if (hasSurfaceGrid) {
    expect(sofaAfter).toEqual({ surface_id: 'floor', column: 20, row: 40 });
    expect(moved.placements).toEqual([lampBefore]);
  } else expect(sofaAfter.x).toBeCloseTo(0.5, 3);
  const { x: sofaSavedX, y: sofaSavedY } = hasSurfaceGrid
    ? gridFloorAnchor(sofaAfter.column, sofaAfter.row, 'sofa')
    : { x: sofaAfter.x * roomSize.width, y: floorTop + sofaAfter.y * floorHeight };
  expect(Math.abs(sofaSavedX - samples.at(-1).previewLogical[0])).toBeLessThan(1);
  expect(sofaSavedY).toBeGreaterThan(175); // The fixed lift could only reach approximately 156.
  expect(Math.abs(sofaSavedY - samples.at(-1).previewLogical[1])).toBeLessThan(1);
  expect(moved.placements[0]).toEqual(lampBefore);

  await page.setViewportSize({ width: 390, height: 844 });
  if (portrait) {
    await page.reload();
    resetExpectedCamera(page);
    await action(page, visual, true, 'Continuar');
  }
  const lampAnchor = [lampBefore.x * roomSize.width, floorTop + lampBefore.y * floorHeight];
  const beforeLamp = await visual.bounds('Wait for the tall lamp to render in the portrait room', [lamp], {
    matchesFrame: ([item]) => hasRoomCamera
      ? Math.abs(item.top - roomPoint(page, lampAnchor[0], lampAnchor[1] - cameraItems.lamp.height).y) < 8
        && Math.abs(item.left + item.width / 2 - roomPoint(page, lampAnchor[0], lampAnchor[1]).x) < 4
      : item.top > 410 && item.left > 240 && item.left < 290,
  });
  const topGrab = roomPoint(page, lampAnchor[0], lampAnchor[1] - (cameraItems.lamp.height - 3));
  const lampTarget = hasSurfaceGrid && gridFloorAnchor(20, 20, 'floor_lamp');
  const oldAnchor = exactRoomPoint(page, ...lampAnchor);
  const target = hasSurfaceGrid ? pointerForAnchor(page, lampTarget,
    { x: topGrab.x - oldAnchor.x, y: topGrab.y - oldAnchor.y }, 'lamp', true) : { x: 166, y: 535 };
  let lampPreview;
  await drag(page, visual, true, topGrab, target, {
    beforeRelease: async () => {
      const { png, matches: [shade, outline] } = await visual.bounds('Render one opaque preview and the faint source',
        [hasSurfaceGrid ? '@lamp:preview:' + lampTarget.scale : lamp, validCue], { absent: [rejectedCue, snapCue] });
      expect(shade.left + shade.width).toBeLessThan(topGrab.x - 35);
      const frame = PNG.sync.read(png);
      const oldShade = (topGrab.y * frame.width + topGrab.x) * 4;
      const background = oldShade + 27 * 4;
      const oldPixel = [...frame.data.subarray(oldShade, oldShade + 3)];
      if (hasMechanicsArt) {
        const original = PNG.sync.read(beforeLamp.png);
        // Compare the source shade at the same pixels before and during the
        // drag, where the solid lamp is known to have rendered in the baseline.
        const patch = (image, x, y) => Array.from(image.data.subarray((y * image.width + x) * 4, (y * image.width + x) * 4 + 3));
        expect(oldPixel).not.toEqual(patch(original, topGrab.x, topGrab.y));
      } else {
        expect(oldPixel).not.toEqual([230, 184, 102]);
        expect(oldPixel).not.toEqual([...frame.data.subarray(background, background + 3)]);
      }
      const bottom = hasSurfaceGrid ? shade.top + shade.height
        : outline.top + outline.height - logicalRoom(page).height / roomSize.height;
      if (hasSurfaceGrid) expect(Math.abs(outline.top + outline.height - bottom)).toBeLessThan(4);
      expect(target.y - bottom).toBeGreaterThan(7);
      lampPreview = {
        pointer: target, previewLogical: [logicalX(page, shade.left + shade.width / 2), logicalY(page, bottom)],
      };
      expect(await readState(page)).toEqual(moved);
      await recordFrame(info, 'portrait-top-grab-lamp-and-faint-source', png);
    },
  });
  let final;
  await expect.poll(async () => (final = await readState(page)).revision).toBe(save.revision + 2);
  const lampAfter = hasSurfaceGrid ? final.grid.floor_lamp : final.placements.find(entry => entry.item_id === 'floor_lamp');
  expect(lampAfter.surface_id).toBe('floor');
  if (hasSurfaceGrid) {
    expect(lampAfter).toEqual({ surface_id: 'floor', column: 20, row: 20 });
    expect(final.placements).toEqual([]);
  }
  const lampSaved = hasSurfaceGrid ? [lampTarget.x, lampTarget.y]
    : [lampAfter.x * roomSize.width, floorTop + lampAfter.y * floorHeight];
  expect(Math.abs(lampSaved[1] - lampPreview.previewLogical[1])).toBeLessThan(1);
  expect(Math.abs(lampSaved[0] - lampPreview.previewLogical[0])).toBeLessThan(1);
  expect(hasSurfaceGrid ? final.grid.sofa : final.placements[0]).toEqual(sofaAfter);
  expect(errors).toEqual([]);
  await info.attach('boundary-and-lamp-coordinates', {
    body: JSON.stringify({ samples, sofaSaved: [sofaSavedX, sofaSavedY], lampPreview, lampSaved }, null, 2),
    contentType: 'application/json',
  });
});

mechanicsTest('touch keeps the full top-anchored poster clear of the finger', async ({ page, visual, isMobile }, info) => {
  test.skip(!adaptiveTouch || !isMobile, 'CH-03B review requires the adaptive touch runtime and a touch project');
  await page.setViewportSize({ width: 390, height: 844 });
  const errors = [];
  const save = {
    schema_version: 1, revision: 3, owned_item_ids: [...starterItems, 'framed_show_poster'],
    completed_activity_ids: ['davi_show_poster'],
    placements: [
      recordPlacement('sofa', 'floor', 0.4, 0.55, 0),
      recordPlacement('plant', 'floor', 0.8, 0.55, 1),
      recordPlacement('floor_lamp', 'floor', 0.2, 0.55, 2),
    ],
  };
  await resumeFixture(page, visual, true, save, errors);
  if (homeDock) await toggleTray(page, visual, true, true);
  const { poster } = renderedColors;
  const { matches: [grip] } = await visual.bounds('Find the poster inventory grip', [poster]);
  const pointer = hasSurfaceGrid ? pointerForAnchor(page, { x: 120, y: 69.5 },
    { x: 0, y: 0 }, 'poster', true) : { x: 205, y: 449 };
  let prospective;
  await drag(page, visual, true, at(grip, 0.5, 0.5), pointer, {
    beforeRelease: async () => {
      const { png } = await visual.bounds('Render the complete poster above the touch', [validCue], {
        absent: [rejectedCue, snapCue],
      });
      const density = logicalRoom(page).height / roomSize.height;
      const print = footprintFromFill(png, poster, { x: 130, y: 280, width: 145, height: 195 });
      const topInset = hasMechanicsArt ? 0 : 2;
      const authoredBottom = hasMechanicsArt
        ? print.top + cameraItems.poster.height * density
        : print.top + print.height + 2 * density;
      expect(pointer.y - authoredBottom).toBeGreaterThan(8);
      prospective = [logicalX(page, hasSurfaceGrid ? print.left + print.width / 2 : pointer.x), logicalY(page, print.top - topInset * density)];
      expect(await readState(page)).toEqual(save);
      await recordFrame(info, 'portrait-poster-inventory-finger-clearance', png);
    },
  });
  let state;
  await expect.poll(async () => (state = await readState(page)).revision).toBe(save.revision + 1);
  const placed = hasSurfaceGrid ? state.grid.framed_show_poster : state.placements.at(-1);
  if (hasSurfaceGrid) {
    expect(placed).toEqual({ surface_id: 'wall', column: 26, row: 10 });
    expect(state.placements).toEqual(save.placements);
  } else expect(placed).toMatchObject({ item_id: 'framed_show_poster', surface_id: 'wall' });
  const saved = hasSurfaceGrid ? [120, 69.5] : [placed.x * roomSize.width, placed.y * floorTop];
  expect(Math.abs(saved[0] - prospective[0])).toBeLessThan(hasSurfaceGrid ? 1 : 0.1);
  expect(Math.abs(saved[1] - prospective[1])).toBeLessThan(1);
  expect(errors).toEqual([]);
  await info.attach('poster-coordinates', {
    body: JSON.stringify({ pointer, previewLogical: prospective, saved }, null, 2),
    contentType: 'application/json',
  });
});

// The original illustrated dock uses teal plus badges to mark stored items.
// The stored-only drawer no longer needs them.
function firstStoredBadge(page, png) {
  const badge = cropScreenshot(png, homeClip(page, 55, -90, 18, 18));
  const [disc, plus] = screenshotColorBounds(badge, ['23656e', 'fff5d9']);
  return disc.count > 65 && plus.count > 2;
}

async function compactEmptyTray(page, visual, info, name) {
  if (hasLocalPaint) {
    const { png } = await visual.bounds('The figure stays on display and no placed item is repeated below',
      ['@figure:room', '@sofa:room', '@plant:room'], {
        absent: ['@figure:tray', '@sofa:tray', '@plant:tray', '@lamp:tray', '@shelf:tray', '@poster:tray'],
        matchesFrame: items => items.every(item => !traySide(page, item)),
      });
    const title = await visual.labels(['Tudo na sala'], [], 'por', {
      clip: homeClip(page, 10, -72, 180, 32), frame: png,
    });
    await visual.labels(['Pronto'], [], 'por', {
      clip: homeClip(page, -118, -62, 110, 44), frame: png,
    });
    expect(title('Tudo na sala').y).toBeGreaterThan(homeClip(page, 0, -80, 1, 1).y);
    await recordFrame(info, name, png);
    return;
  }
  if (homeDock) {
    const { png } = await visual.bounds('The last item is on the shelf, and the tray shows placed items',
      ['@figure:room', '@sofa:tray', '@plant:tray'], {
        matchesFrame: ([figure, sofa, plant]) => !traySide(page, figure) && traySide(page, sofa)
          && traySide(page, plant) && Math.abs(sofa.top + sofa.height / 2 - plant.top - plant.height / 2) < 4,
      });
    expect(firstStoredBadge(page, png)).toBe(false);
    const row = await visual.labels(['Móveis', 'Cores', 'Pronto'], [], 'por', {
      clip: homeClip(page, 10, -146, 340, 46), frame: png,
    });
    const room = logicalRoom(page);
    expect(row('Móveis').y).toBeGreaterThan(room.top + room.height);
    await recordFrame(info, name, png);
    return;
  }

  const { width, height } = page.viewportSize();
  const landscape = width > height;
  const clipHeight = landscape ? 194 : 100;
  const clipWidth = landscape ? 230 : width;
  const sideTray = hasHomePresentation && landscape;
  const clip = sideTray ? { x: 13, y: 80, width: 67, height: 62 }
    : { x: width - clipWidth, y: height - clipHeight, width: clipWidth, height: clipHeight };
  const labels = sideTray ? ['Tudo na', 'sala'] : ['Todos os objetos', 'na sala'];
  await visual.labels(labels, [], 'por', { clip, fullFrame: true });
  const png = visual.lastFrame();
  const pixels = PNG.sync.read(png);
  const trayCream = portrait || hasAzulejo ? [255, 250, 238] : [255, 241, 210];
  // The portrait zoom and Settings share the cream tone at the right edge.
  const sampleX = sideTray ? 20 : portrait || hasAzulejo ? 30 : width - 20;
  const rows = [];
  for (let y = 0; y < height; y++) {
    const offset = (y * width + sampleX) * 4;
    if (trayCream.every((channel, index) => pixels.data[offset + index] === channel)) {
      rows.push(y);
    }
  }
  expect(rows.length).toBeGreaterThan(50);
  if (sideTray) {
    expect(rows[0]).toBeGreaterThanOrEqual(76);
    expect(rows.at(-1) - rows[0] + 1).toBeLessThan(70);
  } else {
    expect(rows[0]).toBeGreaterThan(height - clipHeight);
    expect(rows.at(-1) - rows[0] + 1).toBeLessThan(clipHeight);
  }
  await recordFrame(info, name, png);
}

mechanicsTest('placing the last object keeps the empty tray compact through reload and rotation',
  async ({ page, visual, isMobile }, info) => {
    test.skip(!roomFirst, 'The compact inventory tray requires CH-03A');
    await page.setViewportSize({ width: 390, height: 844 });
    const errors = [];
    const figure = figureProbe;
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
    if (hasCabinet) {
      save.schema_version = 4;
      save.completed_dialogue_episode_ids = [];
      save.personalization = {};
      save.owned_item_ids.push('cabinet');
      save.placements[1].x = 0.69;
      // Match Godot's v4 JSON representation of the (209, 155) anchor.
      // The new save must retain both coordinates exactly.
      save.furniture = { cabinet: { surface_id: 'floor',
        x: Number((209 / 240).toFixed(15)), y: Number((28 / 53).toFixed(15)) } };
    }
    await resumeFixture(page, visual, isMobile, save, errors);
    if (homeDock) await toggleTray(page, visual, isMobile, true);
    const { matches: [grip] } = await visual.bounds('Find the final inventory grip', [figure]);
    if (homeDock) expect(firstStoredBadge(page, visual.lastFrame())).toBe(!hasLocalPaint);
    const shelf = roomPoint(page, shelfCenter.x, shelfCenter.y);
    await drag(page, visual, isMobile, at(grip, 0.5, 0.5), hasRoomCamera
      ? pointerForAnchor(page, shelfCenter, {x: 0, y: 0}, 'figure', isMobile)
      : { x: shelf.x, y: shelf.y + referenceLift(page, isMobile) });
    let placed;
    await expect.poll(async () => (placed = await readState(page)).revision).toBe(save.revision + 1);
    if (hasSurfaceGrid) {
      expect(await readSaveSlot(page, 'backup')).toBe(JSON.stringify(save));
      expect(placed).toEqual({ ...save, revision: 8, schema_version: 5,
        grid: { vintage_figure: { surface_id: 'shelf', column: 3, row: 0 } } });
    } else {
      expect(placed.placements).toHaveLength(5);
      expect(placed.placements.at(-1)).toMatchObject({ item_id: 'vintage_figure', surface_id: 'shelf' });
    }
    await compactEmptyTray(page, visual, info, 'empty-tray-portrait');

    await page.reload();
    resetExpectedCamera(page);
    await action(page, visual, isMobile, 'Continuar');
    if (homeDock) await toggleTray(page, visual, isMobile, true);
    await compactEmptyTray(page, visual, info, 'empty-tray-restored');
    expect(await readState(page)).toEqual(placed);
    await page.setViewportSize({ width: 844, height: 390 });
    if (portrait && isMobile) await resumePortrait(page, { width: 360, height: 640 });
    else if (portrait) await page.setViewportSize({ width: 360, height: 640 });
    await compactEmptyTray(page, visual, info, 'empty-tray-after-rotation');
    expect(await readState(page)).toEqual(placed);
    expect(errors).toEqual([]);
  });

mechanicsTest('a small placed reward can be selected and returned to the inventory exactly once',
  async ({ page, visual, isMobile }, info) => {
    test.skip(!placementAssistance, 'The contextual inventory-return action lands with CH-03B');
    await page.setViewportSize(portrait ? { width: 390, height: 844 } : { width: 844, height: 390 });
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
    const { png } = await visual.bounds('Start with the figurine on display and its inventory slot absent', [figureProbe]);
    await recordFrame(info, 'placed-reward-before-selection', png);
    if (adaptiveTouch) {
      await tapOrClick(page, isMobile, roomPoint(page, hasRoomCamera ? 0.45 * roomSize.width : 81, hasRoomCamera ? 140 : 143));
      await visual.bounds('Confirm the sofa is selected before the tolerant tap', [validCue], {
        matchesFrame: ([cue]) => cue.top > (hasRoomCamera ? 220 : 260),
      });
      expect(await readState(page)).toEqual(save);
    }
    await tapOrClick(page, isMobile, roomPoint(page, shelfCenter.x + (hasRoomCamera ? 11 : 7.5), shelfCenter.y - 9));
    if (adaptiveTouch) {
      await visual.bounds('The selected outline moves from the sofa to the figurine', [validCue], {
        matchesFrame: ([cue]) => {
          if (!hasRoomCamera) return cue.top > 140 && cue.top < 180 && cue.height < 43;
          const figure = cameraItems.figure;
          const top = roomPoint(page, shelfCenter.x, shelfCenter.y - figure.height - 1);
          const outlineHeight = (figure.height + 3) * logicalRoom(page).height / roomSize.height;
          return Math.abs(cue.left + cue.width / 2 - top.x) < 3
            && Math.abs(cue.top - top.y) < 3 && Math.abs(cue.height - outlineHeight) < 3;
        },
      });
    }
    const contextual = homeDock ? returnClip(page) : portrait ? { x: 0, y: 665, width: 390, height: 96 } : hasHomePresentation ? { x: 10, y: 338, width: 177, height: 34 }
      : { x: 10, y: 75, width: 177, height: 34 };
    const find = await visual.labels([storageLabel], isMobile ? [] : [storageLabel], 'por', {
      clip: contextual, fullFrame: true,
    });
    await recordFrame(info, 'tolerant-selection-and-return-action', visual.lastFrame());
    expect(await readState(page)).toEqual(save);
    await tapOrClick(page, isMobile, find(storageLabel));
    let returned;
    await expect.poll(async () => (returned = await readState(page)).revision).toBe(save.revision + 1);
    expect(returned).toEqual(afterSuccessfulMutation({ ...save, revision: save.revision + 1, placements: save.placements.slice(0, -1) }));
    if (homeDock && !hasLocalPaint) await toggleTray(page, visual, isMobile, true);
    const { png: tray, matches: [storedFigure] } = await visual.bounds('The returned figurine is visible in the inventory', [figureProbe], {
      matchesFrame: ([item]) => traySide(page, item),
    });
    if (homeDock) {
      expect(firstStoredBadge(page, tray)).toBe(!hasLocalPaint);
      if (hasLocalPaint) await visual.labels(['Guardados'], [], 'por', {
        clip: homeClip(page, 12, -139, 170, 33), frame: tray,
      });
      // Selecting the stored figurine identifies it and leaves the save unchanged.
      await tapOrClick(page, isMobile, at(storedFigure, .5, .5));
      await visual.labels(['Estatueta'], [], 'por', { clip: homeClip(page, 36, 71, 288, 22) });
      expect(await readState(page)).toEqual(returned);
    } else {
      const inventoryName = await visual.labels(['Estatueta'], [], 'por', {
        clip: portrait ? { x: 0, y: 745, width: 390, height: 99 } : hasHomePresentation ? { x: 14, y: 141, width: 64, height: 46 }
          : { x: 692, y: 206, width: 136, height: 67 }, frame: tray,
      });
      expect(traySide(page, { left: inventoryName('Estatueta').x, top: inventoryName('Estatueta').y, width: 1 })).toBe(true);
    }
    await recordFrame(info, 'reward-back-in-inventory', tray);
    await page.reload();
    resetExpectedCamera(page);
    await action(page, visual, isMobile, 'Continuar');
    if (homeDock) await toggleTray(page, visual, isMobile, true);
    const { matches: [item] } = await visual.bounds('Returned reward is still in the tray after reload', [figureProbe]);
    expect(traySide(page, item)).toBe(true);
    expect(await readState(page)).toEqual(returned);
    expect(errors).toEqual([]);
  });

async function enterActivity(page, visual, isMobile, encounter) {
  await newGame(page, visual, isMobile);
  await action(page, visual, isMobile, villageLabel, roomFirst ? decorationHudClip(page) : undefined);
  const { width, height } = page.viewportSize();
  const cards = portrait ? playfield(page) : isMobile ? { x: 0, y: 0, width, height: Math.ceil(height * 0.47) } : undefined;
  await action(page, visual, isMobile, encounter, cards);
  await advanceSetup(page, visual, isMobile);
  await action(page, visual, isMobile, 'Jogar', hasDialogue ? () => dialogueActionClip(page) : cards);
}

async function expectReward(page, id, reward) {
  await expect.poll(async () => (await readState(page)).completed_activity_ids).toEqual([id]);
  const state = await readState(page);
  expect(state.owned_item_ids.filter(item => item === reward)).toHaveLength(1);
  expect(state.revision).toBe(2);
  expect(state.schema_version).toBe(hasPaint ? 3 : hasNarrative ? 2 : 1);
  if (hasPaint) expect(state.personalization).toEqual({});
  if (hasNarrative) expect(state.completed_dialogue_episode_ids).toEqual([]);
}

mechanicsTest('poster puzzle completes by dragging its six pieces', async ({ page, visual, isMobile }, info) => {
  test.skip(!runtime('scenes/minigames/puzzle/puzzle.tscn'), 'CH-04 runtime has not landed');
  const errors = [];
  await visual.step('Load the shell', () => start(page, errors));
  await enterActivity(page, visual, isMobile, 'espetáculo');
  const boardColors = [placeholderColors.puzzleSolution, placeholderColors.puzzleTray];
  if (hasMechanicsArt) boardColors.push(portrait ? '27596a' : 'fbc331');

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
        await resumePortrait(page, { width: 360, height: 640 });
        board = await visual.bounds('Verify the rotated board and canceled drag before release', boardColors, {
          absent: [placeholderColors.puzzleSelection],
          matchesFrame: ([grid, pieces]) => portrait ? grid.top + grid.height <= pieces.top
            && grid.left < pieces.left + pieces.width && pieces.left < grid.left + grid.width
            : grid.left + grid.width <= pieces.left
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
      await visual.labels(['5 de 6'], [], 'por');
      expect(await readState(page)).toEqual(before);
    });
    await place(0);
  }
  await expectReward(page, 'davi_show_poster', 'framed_show_poster');
  if (hasDialogue) {
    const committed = await readState(page);
    const reward = await visual.labels(['Cartaz emoldurado', 'Continuar conversa'], ['Continuar conversa'], 'por');
    await tapOrClick(page, isMobile, reward('Continuar conversa'));
    const closing = await visual.labels(['Davi', 'anunciado', 'Concluir'], ['Concluir'], 'por', { clip: speechPanelClip(page) });
    await tapOrClick(page, isMobile, closing('Concluir'));
    await visual.labels(['Casa', 'do lago'], [], 'por');
    expect(await readState(page)).toEqual(committed);
  }
  expect(errors).toEqual([]);
});

mechanicsTest('search identifies three targets by mouse or touch', async ({ page, visual, isMobile }, info) => {
  test.skip(!runtime('scenes/minigames/search/hidden_objects.tscn'), 'CH-05 runtime has not landed');
  const errors = [];
  await visual.step('Load the shell', () => start(page, errors));
  await enterActivity(page, visual, isMobile, 'criatura');
  const searchFrame = name => visual.bounds(name, hasMechanicsArt
    ? [placeholderColors.searchFrame, portrait ? 'f9cb95' : '787c08', portrait ? 'bc7751' : 'a5643c'] : [placeholderColors.searchFrame]);

  let frame = await searchFrame('Locate the search image');
  let [image] = frame.matches;
  const before = await readState(page);
  await tapOrClick(page, isMobile, at(image, 0.03, 0.04));
  await tapOrClick(page, isMobile, at(image, ...searchPoints[0]));
  await tapOrClick(page, isMobile, at(image, ...searchPoints[0]));
  expect(await readState(page)).toEqual(before);
  if (isMobile) {
    await page.setViewportSize({ width: 844, height: 390 });
    await resumePortrait(page, { width: 360, height: 640 });
    frame = await searchFrame('Locate the rotated search image');
    [image] = frame.matches;
  }
  await info.attach('search', { body: frame.png, contentType: 'image/png' });
  await tapOrClick(page, isMobile, at(image, ...searchPoints[1]));
  await tapOrClick(page, isMobile, at(image, ...searchPoints[2]));
  await expectReward(page, 'nataliana_lake_creature', 'vintage_figure');
  if (hasDialogue) {
    const committed = await readState(page);
    const reward = await visual.labels(['Estatueta antiga', 'Continuar conversa'], ['Continuar conversa'], 'por');
    await tapOrClick(page, isMobile, reward('Continuar conversa'));
    const closing = await visual.labels(['Dona Natalina', 'sombra', 'Concluir', 'Voltar'], ['Voltar'], 'por');
    await tapOrClick(page, isMobile, closing('Voltar'));
    await visual.labels(['Casa', 'espetáculo'], [], 'por');
    expect(await readState(page)).toEqual(committed);
  }
  expect(errors).toEqual([]);
});

mechanicsTest('dialogue keeps the ordered introduction across rotation and Back without writing', async ({ page, visual, isMobile }, info) => {
  test.skip(!hasDialogue, 'CH-10 presenter has not landed');
  const errors = [];
  await start(page, errors);
  const initial = await newGame(page, visual, isMobile);
  const slots = [await readSaveSlot(page), await readSaveSlot(page, 'backup')];
  await action(page, visual, isMobile, villageLabel, decorationHudClip(page));
  await action(page, visual, isMobile, 'espetáculo');
  const firstWords = ['Davi', 'ajudar', 'Avançar'];
  const first = await visual.labels(firstWords, ['Avançar'], 'por', { clip: speechPanelClip(page) });
  const point = first('Avançar');
  // Hold a real input over the advance control. Resize before release; both
  // rendered checkpoints must still show the first line, not the Play line.
  if (isMobile) {
    const client = await visual.session();
    await client.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [point] });
    await client.send('Input.dispatchTouchEvent', { type: 'touchCancel', touchPoints: [] });
    const cancelled = await visual.labels(firstWords, ['Avançar'], 'por', { clip: speechPanelClip(page) });
    expect(await readState(page)).toEqual(initial);
    await client.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [cancelled('Avançar')] });
    await page.setViewportSize({ width: 844, height: 390 });
    await resumePortrait(page, { width: 360, height: 640 });
    const rotated = await visual.labels(firstWords, [], 'por', { clip: speechPanelClip(page) });
    await client.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [rotated('Avançar')] });
    await client.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
  } else {
    await page.mouse.move(point.x, point.y);
    await page.mouse.down();
    await page.setViewportSize({ width: 1040, height: 640 });
    const resized = await visual.labels(firstWords, [], 'por', { clip: speechPanelClip(page) });
    await page.mouse.move(resized('Avançar').x, resized('Avançar').y);
    await page.mouse.up();
  }
  const unchanged = await visual.labels(firstWords, ['Avançar'], 'por', { clip: speechPanelClip(page), fullFrame: true });
  await info.attach('dialogue-after-resize-and-release', { body: visual.lastFrame(), contentType: 'image/png' });
  expect(await readState(page)).toEqual(initial);
  await tapOrClick(page, isMobile, unchanged('Avançar'));
  const second = await visual.labels(['Davi', 'ninguém', 'Jogar', 'Voltar'], ['Jogar', 'Voltar'], 'por');
  await tapOrClick(page, isMobile, second('Voltar'));
  await visual.labels(['Casa', 'espetáculo', 'do lago'], [], 'por');
  expect([await readSaveSlot(page), await readSaveSlot(page, 'backup')]).toEqual(slots);
  await action(page, visual, isMobile, 'espetáculo');
  await visual.labels(firstWords, ['Avançar'], 'por', { clip: speechPanelClip(page) });
  expect(await readState(page)).toEqual(initial);
  expect(errors).toEqual([]);
});

mechanicsTest('a completed search can replay its resolution from a reloaded save without a duplicate reward', async ({ page, visual, isMobile }) => {
  test.skip(!hasDialogue, 'CH-10 presenter has not landed');
  const errors = [];
  const completed = { schema_version: 1, revision: 2, owned_item_ids: [...starterItems, 'vintage_figure'],
    completed_activity_ids: ['nataliana_lake_creature'], placements: [] };
  await resumeFixture(page, visual, isMobile, completed, errors);
  const slots = [await readSaveSlot(page), await readSaveSlot(page, 'backup')];
  await action(page, visual, isMobile, villageLabel, decorationHudClip(page));
  await action(page, visual, isMobile, 'criatura');
  // The localized line wraps between these two words at phone width.
  // Require both in the same observed frame without requiring one OCR line.
  const first = await visual.labels(['Dona Natalina', 'sombra', 'enorme', 'Avançar'], ['Avançar'], 'por', { clip: speechPanelClip(page) });
  await tapOrClick(page, isMobile, first('Avançar'));
  const second = await visual.labels(['Dona Natalina', 'lampião', 'Jogar'], ['Jogar'], 'por', { clip: speechPanelClip(page) });
  await tapOrClick(page, isMobile, second('Jogar'));
  const { matches: [image] } = await visual.bounds('Replay starts a new search', hasMechanicsArt
    ? [placeholderColors.searchFrame, portrait ? 'f9cb95' : '787c08', portrait ? 'bc7751' : 'a5643c'] : [placeholderColors.searchFrame]);
  await tapOrClick(page, isMobile, at(image, ...searchPoints[0]));
  await tapOrClick(page, isMobile, at(image, ...searchPoints[1]));
  await tapOrClick(page, isMobile, at(image, ...searchPoints[2]));
  const result = await visual.labels(['Você já ganhou', 'Continuar conversa'], ['Continuar conversa'], 'por');
  expect(await readState(page)).toEqual(completed);
  await tapOrClick(page, isMobile, result('Continuar conversa'));
  const closing = await visual.labels(['Dona Natalina', 'sombra', 'Concluir'], ['Concluir'], 'por', { clip: speechPanelClip(page) });
  await tapOrClick(page, isMobile, closing('Concluir'));
  await visual.labels(['Casa', 'espetáculo'], [], 'por');
  expect([await readSaveSlot(page), await readSaveSlot(page, 'backup')]).toEqual(slots);
  expect(errors).toEqual([]);
});

mechanicsTest('occupied shelf keeps its local plant position and upgrades only on movement',
  async ({ page, visual, isMobile }, info) => {
    await page.setViewportSize({ width: 390, height: 844 });
    const errors = [];
    const seed = {
      schema_version: 3, revision: 8, owned_item_ids: starterItems, completed_activity_ids: [],
      completed_dialogue_episode_ids: [], personalization: {},
      placements: [recordPlacement('plant', 'shelf', 0.25, 0.5, 0)],
    };
    await resumeFixture(page, visual, isMobile, seed, errors);
    const atShelf = (x, y) => ([shelf, plant]) => {
      const pivot = roomPoint(page, x, y);
      const pot = roomPoint(page, x - 11.5, y + 4);
      return Math.abs(shelf.left + shelf.width / 2 - pivot.x) < 3 &&
        Math.abs(shelf.top - pivot.y) < 3 &&
        Math.abs(plant.left + plant.width / 2 - pot.x) < 3 &&
        Math.abs(plant.top + plant.height - pot.y) < 3;
    };
    const probes = [renderedColors.shelf, renderedColors.plant];
    await visual.bounds('Original shelf and plant load together', probes, { matchesFrame: atShelf(184, 62) });
    expect(await readSaveSlot(page)).toBe(JSON.stringify(seed));
    const supports = readFileSync(new URL('../../content/ui/shell.pt_BR.po', import.meta.url), 'utf8')
      .includes('msgid "DECOR_STORE_ALL"');
    if (!supports) {
      await tapOrClick(page, isMobile, roomPoint(page, 199, 66));
      await visual.bounds('Baseline shelf is a fixed fixture', probes, { matchesFrame: atShelf(184, 62) });
      expect(await readState(page)).toEqual(seed);
    } else {
      await tapOrClick(page, isMobile, roomPoint(page, 199, 66));
      const clip = homeDock ? returnClip(page) : { x: 0, y: 665, width: 390, height: 96 };
      await visual.labels([storageLabel], [], 'por', { clip });
      expect(await readState(page)).toEqual(seed);
      const destination = hasSurfaceGrid ? [161.8, 85.8] : [160, 78];
      await tapOrClick(page, isMobile, roomPoint(page, ...destination));
      const { png } = await visual.bounds('Both shelf and plant moved', probes, { matchesFrame: atShelf(...destination) });
      await recordFrame(info, 'shelf-moved-with-plant', png);
      const moved = await readState(page);
      if (hasSurfaceGrid) {
        expect(moved).toEqual({ ...seed, schema_version: 5, revision: 9, furniture: {},
          grid: { fixed_shelf: { surface_id: 'wall', column: 34, row: 14 } } });
      } else expect(moved).toEqual({ ...seed, schema_version: 4, revision: 9, furniture: {
        fixed_shelf: { surface_id: 'wall', x: expect.closeTo(160 / 240, 2), y: expect.closeTo(78 / 127, 2) },
      } });
      expect(await readSaveSlot(page, 'backup')).toBe(JSON.stringify(seed));
      await page.reload();
      resetExpectedCamera(page);
      await action(page, visual, isMobile, 'Continuar');
      await visual.bounds('Reload preserves group registration', probes, { matchesFrame: atShelf(...destination) });
      expect(await readState(page)).toEqual(moved);
    }
    expect(errors).toEqual([]);
  });

mechanicsTest('a plant transfers from a shelf to a cabinet and stays mounted after reload',
  async ({ page, visual, isMobile }, info) => {
    await page.setViewportSize({ width: 390, height: 844 });
    const errors = [];
    const seed = {
      schema_version: 3, revision: 10, owned_item_ids: starterItems, completed_activity_ids: [],
      completed_dialogue_episode_ids: [], personalization: {},
      placements: [recordPlacement('plant', 'shelf', 0.25, 0.5, 0),
        recordPlacement('sofa', 'floor', 0.45, 0.62, 1),
        recordPlacement('floor_lamp', 'floor', 0.24, 0.70, 2)],
    };
    await resumeFixture(page, visual, isMobile, seed, errors);
    await visual.bounds('Furnished room loads the plant on the shelf', [renderedColors.plant], {
      matchesFrame: ([pot]) => Math.abs(pot.top + pot.height - roomPoint(page, 172.5, 66).y) < 3,
    });
    expect(await readSaveSlot(page)).toBe(JSON.stringify(seed));
    if (!hasCabinet) {
      await compactEmptyTray(page, visual, info, 'before-cabinet-starter');
      expect(await readState(page)).toEqual(seed);
    } else {
      if (homeDock) await toggleTray(page, visual, isMobile, true);
      const doors = '629e90';
      const { matches: [grip] } = await visual.bounds('Cabinet available in the inventory', [doors], {
        matchesFrame: ([item]) => traySide(page, item),
      });
      await tapOrClick(page, isMobile, at(grip, 0.5, 0.5));
      const cabinet = hasSurfaceGrid ? gridFloorAnchor(42, 4, 'cabinet') : { x: 192, y: 152, scale: 1 };
      await tapOrClick(page, isMobile, roomPoint(page, cabinet.x, cabinet.y));
      if (homeDock) await toggleTray(page, visual, isMobile, false, { empty: hasLocalPaint });
      const doorBase = roomPoint(page, cabinet.x, cabinet.y - 9 * cabinet.scale);
      const inRoom = ([item]) => Math.abs(item.left + item.width / 2 - doorBase.x) < 3
        && Math.abs(item.top + item.height - doorBase.y) < 3;
      await visual.bounds('Cabinet doors appear at the selected floor position', [doors], { matchesFrame: inRoom });
      await expect.poll(async () => (await readState(page)).revision).toBe(11);
      const mounted = await readState(page);
      expect(mounted.owned_item_ids).toEqual([...starterItems, 'cabinet']);
      expect(mounted.schema_version).toBe(hasSurfaceGrid ? 5 : 4);
      expect(mounted.placements).toEqual(seed.placements);
      if (hasSurfaceGrid) {
        expect(mounted.grid).toEqual({ cabinet: { surface_id: 'floor', column: 42, row: 4 } });
        expect(mounted.furniture).toEqual({});
      } else {
        expect(mounted.furniture.cabinet.surface_id).toBe('floor');
        expect(mounted.furniture.cabinet.x).toBeCloseTo(192 / 240, 2);
        expect(mounted.furniture.cabinet.y).toBeCloseTo(25 / 53, 1);
      }
      await tapOrClick(page, isMobile, roomPoint(page, 172, 50));
      await visual.labels([storageLabel], [], 'por', { clip: homeDock ? returnClip(page) : { x: 0, y: 665, width: 390, height: 96 } });
      const slot = hasSurfaceGrid
        ? roomPoint(page, cabinet.x - 9.5 * cabinet.scale, cabinet.y - 34 * cabinet.scale)
        : roomPoint(page, 182, 118);
      await tapOrClick(page, isMobile, slot);
      const transferred = ([item, pot]) => inRoom([item])
        && Math.abs(pot.left + pot.width / 2 - slot.x) < 3
        && Math.abs(pot.top + pot.height - slot.y) < 3;
      const probes = [doors, hasSurfaceGrid ? '@plant:room:' + cabinet.scale : renderedColors.plant];
      const { png } = await visual.bounds('Plant stands on the cabinet', probes, { matchesFrame: transferred });
      await recordFrame(info, 'plant-on-cabinet', png);
      await expect.poll(async () => (await readState(page)).revision).toBe(12);
      const moved = await readState(page);
      if (hasSurfaceGrid) {
        expect(moved.placements).toEqual(seed.placements.slice(1));
        expect(moved.grid).toEqual({ ...mounted.grid, plant: { surface_id: 'cabinet_top', column: 0, row: 0 } });
      } else {
        expect(moved.placements).toHaveLength(3);
        expect(moved.placements.at(-1)).toMatchObject({ item_id: 'plant', surface_id: 'cabinet_top' });
      }
      expect(moved.furniture).toEqual(mounted.furniture);
      await page.reload();
      resetExpectedCamera(page);
      await action(page, visual, isMobile, 'Continuar');
      await visual.bounds('Plant and cabinet reload together', probes, { matchesFrame: transferred });
      expect(await readState(page)).toEqual(moved);
    }
    expect(errors).toEqual([]);
  });
