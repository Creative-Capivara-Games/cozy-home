import { expect } from '@playwright/test';
import { PNG } from 'playwright-core/lib/utilsBundle';
import { test } from './canvas-frames.mjs';
import { drag, homeClip, homeLabelOptions, primaryMenuClip, tapOrClick } from './canvas-input.mjs';
import { readSaveSlot, seedSaveSlots, starterSave } from './ch02-storage.mjs';
import { melHome, playfield, resumePortrait } from './portrait-fixture.mjs';

test.skip(!melHome || Boolean(process.env.HOSTING_URL), 'Mel decoration needs the matching local runtime');

// Independent reference points in the approved 360-wide composition. Use the
// visible playfield, including desktop gutters, after every viewport change.
function controls(page, visual, mobile) {
  function point(x, y, edge = 'room') {
    const area = playfield(page);
    const scale = Math.min(area.width / 360, area.height / 640);
    const origin = edge === 'tray' ? area.height : edge === 'top' ? 0 : area.height / 2 - 77 * scale;
    return { x: area.x + area.width / 2 + scale * x, y: area.y + origin + scale * y };
  }
  const tray = (x, y) => point(x, -y, 'tray');
  const tap = async p => {
    await tapOrClick(page, mobile, p);
    await visual.paint();
  };
  const read = async () => JSON.parse(await readSaveSlot(page));
  const slots = async () => [await readSaveSlot(page), await readSaveSlot(page, 'backup')];
  const label = (word, ...box) => visual.labels([word], [], 'por', { clip: homeClip(page, ...box) });
  const expectHome = async () => {
    const words = ['Ver sala', 'Guardados', 'Vila'];
    await visual.labels(words, [], 'por', homeLabelOptions(page, words));
  };
  const open = async (state = null) => {
    if (state) {
      const raw = JSON.stringify(state);
      await seedSaveSlots(page, { current: raw, backup: raw });
    }
    await page.goto('/');
    await page.waitForURL('**/versions/*/index.html');
    const word = state ? 'Continuar' : 'Novo jogo';
    const menu = await visual.labels([word], [word], 'por', { clip: primaryMenuClip(page) });
    await tap(menu(word));
    await expectHome();
    expect(await read()).toEqual(state ?? starterSave);
  };
  const reload = async () => {
    const before = await slots();
    await page.reload();
    const menu = await visual.labels(['Continuar'], ['Continuar'], 'por', { clip: primaryMenuClip(page) });
    await tap(menu('Continuar'));
    await expectHome();
    expect(await slots()).toEqual(before);
  };
  // Compare only the indicated artwork, never a changing label or pointer.
  const pixels = async (x = -170, y = -170, w = 340, h = 340) => {
    const p = point(x, y);
    const end = point(x + w, y + h);
    const png = await visual.capture({ x: Math.round(p.x), y: Math.round(p.y),
      width: Math.round(end.x - p.x), height: Math.round(end.y - p.y) });
    return PNG.sync.read(png).data;
  };
  const move = async (from, to, options) => {
    await drag(page, visual, mobile, from, to, options);
    await visual.paint();
  };
  return { open, expectHome, reload, read, slots, label, tap, tray, point, pixels, move,
    room: (x, y) => tap(point(x, y)), press: (x, y) => tap(tray(x, y)),
    undo: () => tap(point(88, 32, 'top')),
  };
}

const decorate = test.extend({
  home: async ({ page, visual, isMobile }, use) => {
    const errors = [];
    page.on('pageerror', e => errors.push(e.message));
    page.on('console', message => { if (message.type() === 'error') errors.push(message.text()); });
    await use(controls(page, visual, isMobile));
    expect(errors).toEqual([]);
  },
});

// Count visible changes beyond interpolation noise. An identical view must
// reproduce the same rendered pixels before and after a round trip.
function changed(a, b) {
  expect(a.length).toBe(b.length);
  let n = 0;
  for (let i = 0; i < a.length; i += 4) {
    if (Math.abs(a[i] - b[i]) > 12 || Math.abs(a[i + 1] - b[i + 1]) > 12
      || Math.abs(a[i + 2] - b[i + 2]) > 12) n++;
  }
  return n;
}

decorate('Mel previews separate walls and flooring, cancels and restores their finishes', async ({ home }) => {
  const { open, press, pixels, read, slots, reload, undo } = home;
  await open();
  const before = await slots();
  const initial = await pixels();
  const left = () => pixels(-148, -90, 104, 90);
  const right = () => pixels(61, -67, 80, 66);
  const floor = () => pixels(-112, 65, 225, 92);
  const l = await left(), r = await right(), f = await floor();
  await press(0, 194);
  await press(-29, 54);
  expect(changed(l, await left())).toBeGreaterThan(350);
  expect(changed(r, await right())).toBe(0);
  expect(await slots()).toEqual(before);
  await press(-118, 194);
  expect(changed(initial, await pixels())).toBe(0);
  await press(0, 194);
  await press(-29, 54);
  await press(0, 126);
  await press(86, 54);
  await press(115, 126);
  await press(86, 54);
  expect(changed(r, await right())).toBeGreaterThan(1000);
  expect(changed(f, await floor())).toBeGreaterThan(500);
  const preview = await pixels();
  expect(await slots()).toEqual(before);
  await press(118, 194);
  expect((await read()).mel.finishes).toEqual({ left: 'sage', back: 'sky', floor: 'walnut' });
  expect(changed(preview, await pixels())).toBe(0);
  await reload();
  expect(changed(preview, await pixels())).toBe(0);
  await press(0, 194);
  for (const x of [-115, 0, 115]) {
    await press(x, 126);
    await press(-143, 54);
  }
  await press(118, 194);
  expect((await read()).mel.finishes).toEqual({});
  expect(changed(initial, await pixels())).toBe(0);
  await undo();
  expect(changed(preview, await pixels())).toBe(0);
});

decorate('Mel keeps the painted sofa through storage, replacement and four turns', async ({ home }) => {
  const { open, press, room, pixels, read, reload, undo, tray, point, move } = home;
  await open();
  const initial = await pixels();
  await room(-70, 9);
  await press(110, 48);
  await press(129, 34);
  await press(118, 194);
  const lilac = await pixels();
  expect(changed(initial, lilac)).toBeGreaterThan(1500);
  await room(-70, 9);
  await press(-110, 48);
  expect((await read()).mel.positions.sofa).toBeUndefined();
  await move(tray(129, 58), point(-54, 37));
  const placed = await read();
  expect(placed.mel.positions.sofa).toEqual({ on: 'floor', mm: [600, 1600, 0] });
  expect(placed.mel.finishes).toEqual({ sofa: 'lilac' });
  expect(placed.owned_item_ids.filter(id => id === 'sofa')).toHaveLength(1);
  const replaced = await pixels();
  await room(-70, 9);
  for (const turn of [3, 2, 1, 0]) {
    const previous = await pixels();
    await press(0, 48);
    expect((await read()).mel.turns.sofa).toBe(turn);
    expect(changed(previous, await pixels())).toBeGreaterThan(800);
  }
  for (let i = 0; i < 4; i++) await undo();
  expect(changed(replaced, await pixels())).toBe(0);
  await reload();
  expect(changed(replaced, await pixels())).toBe(0);
  await room(-70, 9);
  await press(110, 48);
  await press(118, 136);
  await press(118, 194);
  expect((await read()).mel.finishes).toEqual({});
  expect(changed(replaced, await pixels())).toBeGreaterThan(1500);
});

decorate('Mel shows a valid cabinet preview before saving and rejects occupied floor', async ({ home, visual, page }) => {
  const { open, move, slots, pixels, read, tray, point, reload } = home;
  await open();
  const original = await pixels();
  const initial = await slots();
  const cabinet = tray(-131, 58);
  await move(cabinet, point(-54, 37), { beforeRelease: async () => {
    await visual.bounds('Red rejection marker at the sofa', ['983b32'], { clip: homeClip(page, 90, 66, 68, 450) });
  } });
  expect(await slots()).toEqual(initial);
  expect(changed(original, await pixels())).toBe(0);
  await home.label("Tente outro lugar", 61, -218, 238, 50);
  await home.press(127, 122);
  let preview;
  await move(cabinet, point(90, 57), { beforeRelease: async () => {
    await visual.paint();
    preview = await pixels(75, 9, 30, 30);
    expect(await slots()).toEqual(initial);
  } });
  const committed = await read();
  expect(committed.revision).toBe(2);
  expect(committed.mel.positions.cabinet).toEqual({ mm: [2600, 2800, 0], on: 'floor' });
  expect(changed(preview, await pixels(75, 9, 30, 30))).toBe(0);
  const rendered = await pixels();
  expect(changed(original, rendered)).toBeGreaterThan(1700);
  await reload();
  expect(changed(rendered, await pixels())).toBe(0);
});

decorate('Mel keeps the rug accessible under the sofa and cycles the inventory pages', async ({ home, visual, page }) => {
  const { open, room, press, slots, read, pixels, reload, undo } = home;
  await open();
  const original = await slots();
  await press(0, 132);
  const tray = () => visual.capture(homeClip(page, 5, -104, 350, 99));
  const first = await tray();
  await press(149, 65);
  expect((await tray()).equals(first)).toBe(false);
  await press(149, 65);
  expect((await tray()).equals(first)).toBe(true);
  expect(await slots()).toEqual(original);
  await press(12, 58);
  await room(-70, 40);
  const moved = await read();
  expect(moved.mel.positions.rug.mm[0]).toBe(780);
  expect(moved.mel.positions.sofa).toEqual(starterSave.mel.positions.sofa);
  const covered = await pixels();
  await reload();
  expect(changed(covered, await pixels())).toBe(0);
  await press(0, 132);
  await press(12, 58);
  await home.label('Tapete', 85, -145, 171, 45);
  await press(-90, 48);
  expect((await read()).mel.positions.rug).toBeUndefined();
  expect(changed(covered, await pixels())).toBeGreaterThan(900);
  await undo();
  expect((await read()).mel).toEqual(moved.mel);
  expect(changed(covered, await pixels())).toBe(0);
});

const cabinet = { mm: [2600, 2800, 0], on: 'floor' };
const onShelf = { mm: [1420, 3055, 1710], on: 'fixed_shelf' };
const furnished = (positions, finishes = {}) => ({ ...starterSave, mel: {
  ...starterSave.mel, finishes, positions: { ...starterSave.mel.positions, ...positions },
} });

decorate('Mel moves the occupied shelf on the wall without losing local offsets', async ({ home }) => {
  const { open, press, room, read, pixels, reload, undo } = home;
  const initial = furnished({ plant: onShelf });
  await open(initial);
  const before = await pixels();
  await press(0, 132);
  // Plant, sofa, lamp, rug, shelf, books, clock.
  await press(149, 65);
  await press(-138, 58);
  await room(63, -56);
  const next = await read();
  expect(next.mel.positions.fixed_shelf).toEqual({ on: 'back', mm: [1600, 3200, 1500] });
  expect(next.mel.positions.plant).toEqual({ on: 'fixed_shelf', mm: [2000, 3055, 1500] });
  expect(next.mel.positions.books).toEqual({ on: 'fixed_shelf', mm: [1600, 3200, 1500] });
  const moved = await pixels();
  expect(changed(before, moved)).toBeGreaterThan(900);
  await reload();
  expect(changed(moved, await pixels())).toBe(0);
  await press(0, 132);
  await press(149, 65);
  await press(-138, 58);
  await press(-90, 48);
  const stored = (await read()).mel.positions;
  for (const key of ['fixed_shelf', 'plant', 'books']) expect(stored[key]).toBeUndefined();
  await undo();
  expect((await read()).mel).toEqual(next.mel);
});

decorate('Mel transfers a plant to the cabinet and turns both pieces together', async ({ home }) => {
  const { open, room, press, read, pixels, reload } = home;
  await open(furnished({ plant: onShelf, cabinet }, { plant: 'lilac', cabinet: 'sage' }));
  const before = await pixels();
  await room(48, -90);
  await room(81, 3);
  const mounted = (await read()).mel.positions.plant;
  expect(mounted).toEqual({ on: 'cabinet', mm: [2400, 2800, 950] });
  expect(changed(before, await pixels())).toBeGreaterThan(350);
  await press(0, 132);
  await press(-138, 58);
  await press(0, 48);
  const rotated = await read();
  expect(rotated.mel.turns.cabinet).toBe(1);
  expect(rotated.mel.positions.plant).toEqual({ mm: [2600, 2340, 950], on: 'cabinet' });
  expect(rotated.mel.finishes).toEqual({ plant: 'lilac', cabinet: 'sage' });
  await press(127, 122);
  const carried = await pixels();
  await reload();
  expect(changed(carried, await pixels())).toBe(0);
});

decorate('Mel returns a small earned souvenir once and places it on the shelf again', async ({ home }) => {
  const { open, room, press, read, pixels, reload } = home;
  const earned = furnished({ vintage_figure: { on: 'fixed_shelf', mm: [1320, 3055, 1710] } });
  earned.owned_item_ids = [...starterSave.owned_item_ids, 'vintage_figure'];
  earned.completed_activity_ids = ['nataliana_lake_creature'];
  await open(earned);
  const souvenir = () => pixels(24, -100, 40, 42);
  const visible = await souvenir();
  await room(44, -82);
  await press(0, 48);
  expect((await read()).mel.positions.vintage_figure).toBeUndefined();
  expect(changed(visible, await souvenir())).toBeGreaterThan(150);
  await reload();
  await press(128, 58);
  await room(44, -71);
  expect(changed(visible, await souvenir())).toBe(0);
  expect(await read()).toEqual({ ...earned, revision: 3 });
});

decorate('Mel cancels an active cabinet on resize and accepts the next gesture', async ({ home, page, isMobile, visual }) => {
  const { open, slots, move, read, tray, point, pixels } = home;
  await page.setViewportSize({ width: 390, height: 844 });
  await open();
  const before = await slots();
  const original = await pixels();
  const preview = async () => {
    await visual.paint();
    expect(changed(original, await pixels())).toBeGreaterThan(1700);
    expect(await slots()).toEqual(before);
  };
  if (isMobile) {
    await move(tray(-131, 58), point(90, 57), { beforeRelease: preview, cancel: true });
    expect(changed(original, await pixels())).toBe(0);
    expect(await slots()).toEqual(before);
  }
  await move(tray(-131, 58), point(90, 57), { beforeRelease: async () => {
    await preview();
    await page.setViewportSize({ width: 844, height: 390 });
    if (isMobile) await resumePortrait(page);
    else await page.setViewportSize({ width: 390, height: 844 });
    await home.expectHome();
  } });
  expect(changed(original, await pixels())).toBe(0);
  expect(await slots()).toEqual(before);
  await move(tray(-131, 58), point(90, 57));
  expect((await read()).mel.positions.cabinet).toEqual(cabinet);
});

decorate('Mel preserves the lamp grip and reaches the lower floor without moving the rug', async ({ home }) => {
  const { open, move, point, pixels, read, reload } = home;
  await open(furnished({}, { floor_lamp: 'sky' }));
  const before = await pixels();
  // Start on the shade, well above its floor pivot. The projected offset
  // corresponds to moving from (.48, .34) to (2.9, .4) metres.
  await move(point(-116, 3), point(-5, 64));
  const placed = await read();
  expect(placed.mel.positions.floor_lamp).toEqual({ mm: [2900, 400, 0], on: 'floor' });
  expect(placed.mel.positions.rug).toEqual(starterSave.mel.positions.rug);
  const after = await pixels();
  expect(changed(before, after)).toBeGreaterThan(600);
  await reload();
  expect(changed(after, await pixels())).toBe(0);
});

decorate('Mel rejects the window and mounts the poster high on the other wall', async ({ home, visual }) => {
  const { open, move, point, press, tray, pixels, slots, read, reload } = home;
  const state = structuredClone(starterSave);
  state.owned_item_ids.push('framed_show_poster');
  state.completed_activity_ids.push('davi_show_poster');
  await open(state);
  const initial = await slots();
  const before = await pixels();
  await move(point(-134, -45), point(-80, -58), { beforeRelease: async () => {
    await visual.bounds('Window blocks the clock', ['983b32']);
  } });
  expect(await slots()).toEqual(initial);
  await press(127, 122);
  expect(changed(before, await pixels())).toBe(0);
  await move(tray(42, 58), point(90, -72));
  const next = await read();
  expect(next.mel.positions.framed_show_poster).toEqual({ on: 'back', mm: [2200, 3200, 2100] });
  expect(next.mel.positions.clock).toEqual(starterSave.mel.positions.clock);
  const after = await pixels();
  expect(changed(before, after)).toBeGreaterThan(800);
  await reload();
  expect(changed(after, await pixels())).toBe(0);
});

decorate('Mel keeps an empty tray usable after the last placement, reload and rotation', async ({ home, page, isMobile }) => {
  const { open, move, point, tray, press, pixels, label, read, slots, reload, undo } = home;
  const phone = { width: 390, height: 844 };
  await page.setViewportSize(phone);
  await open(furnished({ cabinet, radio: { on: 'cabinet', mm: [2300, 2800, 950] } }));
  const initial = await pixels();
  await move(tray(-131, 58), point(103, 16));
  const state = await read();
  expect(state.mel.positions.plant).toEqual({ on: 'cabinet', mm: [2900, 2800, 950] });
  expect(Object.keys(state.mel.positions).sort()).toEqual([...state.owned_item_ids].sort());
  const complete = () => label('Tudo na sala', 9, -99, 342, 90);
  await complete();
  const full = await pixels();
  expect(changed(initial, full)).toBeGreaterThan(350);
  await reload();
  const saved = await slots();
  await page.setViewportSize({ width: 844, height: 390 });
  if (isMobile) await resumePortrait(page, phone);
  else await page.setViewportSize(phone);
  await complete();
  expect(changed(full, await pixels())).toBe(0);
  expect(await slots()).toEqual(saved);
  await press(115, 132);
  expect((await read()).mel.positions).toEqual({});
  await undo();
  expect((await read()).mel).toEqual(state.mel);
  expect(changed(full, await pixels())).toBe(0);
});

decorate('Mel recovers a competing edit without overwriting the winning save or its backup',
  async ({ home, page, visual }) => {
    const { open, press, read, slots, pixels } = home;
    await open();
    const [original] = await slots();
    const before = await pixels();
    const winner = furnished({}, { sofa: 'lilac' });
    winner.revision = 2;
    const other = await page.context().newPage();
    await seedSaveSlots(other, { current: JSON.stringify(winner), backup: original });
    await other.close();
    await press(115, 132);
    await visual.labels(['O jogo salvo mudou'], [], 'por', { clip: homeClip(page, 14, 71, 332, 37) });
    expect(await slots()).toEqual([JSON.stringify(winner), original]);
    expect(changed(before, await pixels())).toBeGreaterThan(1500);
    await press(115, 132);
    expect(await read()).toEqual({ ...winner, revision: 3, mel: { ...winner.mel, positions: {} } });
    expect(await readSaveSlot(page, 'backup')).toEqual(JSON.stringify(winner));
  });
