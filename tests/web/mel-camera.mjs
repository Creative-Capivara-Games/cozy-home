import { expect } from '@playwright/test';
import { test } from './canvas-frames.mjs';
import { homeClip, homeLabelOptions, tapOrClick } from './canvas-input.mjs';
import { readSaveSlot, seedSaveSlots, starterSave } from './ch02-storage.mjs';
import { resumePortrait } from './portrait-fixture.mjs';
import { cropScreenshot } from './screenshot-bounds.mjs';

const phone = { width: 390, height: 844 };
const landmarks = ['baa6d8', '87bde0'];
const labels = ['Ver sala', 'Guardados', 'Vila'];

// Opaque paint masks on opposite walls allow independent measurements of
// screen position and magnification through the real rendered Web canvas.
function framed(page, visual, name, { zoom = 1, pan = 0, overview = false } = {}) {
  const { width, height } = page.viewportSize();
  const unit = Math.min(width / 360, height / 640);
  const top = Math.round(unit * 66);
  const bottom = Math.round(height - unit * (overview ? 64 : 220));
  const clip = { x: 0, y: top, width, height: bottom - top };
  const side = Math.min(width, clip.height) * zoom;
  const cx = width / 2 + pan, cy = clip.height / 2;
  // Reference silhouette extents in the 1200 px Mel kit, measured from
  // the room centre. Fractional downsampling affects the outermost pixels.
  const near = (value, expected) => Math.abs(value - expected) < 6;
  return visual.bounds(name, landmarks, { clip, matchesFrame: ([sofa, shelf]) =>
    near(sofa.left + sofa.width, cx - 9 * side / 1200)
      && near(sofa.top, cy - 136 * side / 1200)
      && near(sofa.height, 272 * side / 1200)
      && near(shelf.left + shelf.width, cx + 208 * side / 1200)
      && near(shelf.top, cy - 314 * side / 1200)
      && near(shelf.height, 126 * side / 1200) });
}

function zoomButton(page, isMobile, plus) {
  const { width, height } = page.viewportSize();
  const unit = Math.min(width / 360, height / 640);
  return tapOrClick(page, isMobile, { x: plus ? width - 32 * unit : 32 * unit, y: height - 194 * unit });
}

export function registerMelCamera({ open, dragEmpty, expectUntouched }) {
  const start = async (page, visual, isMobile, size) => {
    await page.setViewportSize(size);
    return open(page, visual, isMobile, {
      ...starterSave, mel: { ...starterSave.mel, finishes: { sofa: 'lilac', fixed_shelf: 'sky' } },
    });
  };

  test('Mel frames both walls, clamps pan, keeps the HUD fixed and refits on overview',
    async ({ page, visual, isMobile }, info) => {
      const { errors, raw } = await start(page, visual, isMobile, phone);
      const initial = await framed(page, visual, 'Both painted landmarks fit');
      const hud = () => visual.labels(labels, [], 'por', { ...homeLabelOptions(page, labels), fullFrame: true });
      const before = await hud();
      const initialFrame = visual.lastFrame();
      await info.attach('camera-initial-full-fit', { body: initialFrame, contentType: 'image/png' });
      const pan = (x, to) => dragEmpty(page, visual, isMobile, { x, y: 98 }, { x: to, y: 108 });
      await pan(70, 270);
      expect((await framed(page, visual, 'No pan at full fit')).matches).toEqual(initial.matches);
      await zoomButton(page, isMobile, true);
      await framed(page, visual, 'Plus magnifies both landmarks', { zoom: 1.25 });
      for (const sign of [1, -1]) {
        await pan(195 - sign * 95, 195 + sign * 95);
        await framed(page, visual, 'Pan clamps at the room edge', { zoom: 1.25, pan: sign * phone.width / 8 });
      }
      const after = await hud();
      for (const label of labels) expect(after(label)).toEqual(before(label));
      for (const clip of [{ x: 0, y: 0, width: 390, height: 66 }, { x: 0, y: 680, width: 390, height: 155 }]) {
        expect(cropScreenshot(visual.lastFrame(), clip).equals(cropScreenshot(initialFrame, clip))).toBe(true);
      }
      await info.attach('camera-after-pan', { body: visual.lastFrame(), contentType: 'image/png' });
      await expectUntouched(page, raw);
      await tapOrClick(page, isMobile, after('Ver sala'));
      await framed(page, visual, 'Overview centres the complete diorama', { overview: true });
      const edit = await visual.labels(['Decorar'], [], 'por', { clip: homeClip(page, 100, -55, 160, 35) });
      await tapOrClick(page, isMobile, edit('Decorar'));
      expect((await framed(page, visual, 'Editing returns at full fit')).matches).toEqual(initial.matches);
      await expectUntouched(page, raw);
      expect(errors).toEqual([]);
    });

  test('Mel wheel or touch zoom survives a cancelled gesture until the display refits',
    async ({ page, visual, isMobile }, info) => {
      const { errors, raw } = await start(page, visual, isMobile, { width: 360, height: 640 });
      await framed(page, visual, 'Initial phone fit');
      const client = await visual.session();
      const touch = (type, ...touchPoints) => client.send('Input.dispatchTouchEvent', { type, touchPoints });
      if (isMobile) await zoomButton(page, true, true);
      else {
        await page.mouse.move(180, 243);
        await page.mouse.wheel(0, -60);
      }
      const zoomed = await framed(page, visual, 'Zoomed landmarks', { zoom: 1.25 });
      await info.attach('camera-zoomed-portrait', { body: zoomed.png, contentType: 'image/png' });
      if (isMobile) {
        const first = { x: 80, y: 95, id: 0 }, second = { x: 220, y: 95, id: 1 };
        await touch('touchStart', first);
        await touch('touchStart', first, second);
        await touch('touchMove', { ...first, x: 45 }, { ...second, x: 275 });
        expect((await framed(page, visual, 'Second contact cancels pan', { zoom: 1.25 })).matches).toEqual(zoomed.matches);
        await touch('touchEnd');
        await touch('touchStart', first);
        await touch('touchMove', { ...first, x: 160 });
      } else {
        await page.mouse.move(80, 95);
        await page.mouse.down();
        await page.mouse.move(160, 95, { steps: 4 });
      }
      await framed(page, visual, 'Pan is active before resize', { zoom: 1.25, pan: (354 * 1.25 - 360) / 2 });
      if (isMobile) {
        await page.setViewportSize({ width: 844, height: 390 });
        await resumePortrait(page, phone);
      } else await page.setViewportSize(phone);
      const rotated = await framed(page, visual, 'Display transition resets zoom and pan');
      if (isMobile) {
        await touch('touchMove', { x: 300, y: 104, id: 0 });
        await touch('touchEnd');
      } else {
        await page.mouse.move(300, 104);
        await page.mouse.up();
      }
      expect((await framed(page, visual, 'Stale release cannot change the fit')).matches).toEqual(rotated.matches);
      await expectUntouched(page, raw);
      expect(errors).toEqual([]);
    });

  test('Mel compact tray switches tabs and zoom without changing the room or save',
    async ({ page, visual, isMobile }, info) => {
      const { errors, raw } = await start(page, visual, isMobile, { width: 320, height: 568 });
      const fit = await framed(page, visual, 'Compact stage fits sofa and shelf');
      const clip = homeClip(page, 8, -105, 280, 90);
      const tab = x => tapOrClick(page, isMobile, { x, y: 451 });
      await tab(160);
      const cards = await visual.bounds('Na sala shows both painted thumbnails', landmarks, { clip });
      await info.attach('compact-inventory', { body: cards.png, contentType: 'image/png' });
      expect((await framed(page, visual, 'Inventory leaves the room fixed')).matches).toEqual(fit.matches);
      await tab(55);
      await visual.bounds('Guardados excludes the placed items', ['fff9ea'], { clip, absent: landmarks });
      await zoomButton(page, isMobile, true);
      await framed(page, visual, 'Compact zoom in', { zoom: 1.25 });
      await zoomButton(page, isMobile, false);
      expect((await framed(page, visual, 'Compact zoom out')).matches).toEqual(fit.matches);
      await expectUntouched(page, raw);
      expect(errors).toEqual([]);
    });

  test('Mel isolates the frontal save and preserves both legacy slots through a new game',
    async ({ page, visual, isMobile }) => {
      await page.setViewportSize(phone);
      const errors = [];
      page.on('pageerror', error => errors.push(error.message));
      page.on('console', message => { if (message.type() === 'error') errors.push(message.text()); });
      const legacy = 'cozy-home-saves';
      const old = { schema_version: 2, revision: 5, owned_item_ids: ['sofa', 'fixed_shelf', 'plant', 'floor_lamp'],
        completed_activity_ids: [], completed_dialogue_episode_ids: [], placements: [] };
      const backup = JSON.stringify(old);
      const current = JSON.stringify({ ...old, revision: 6, placements: [
        { item_id: 'sofa', room_id: 'living_room', surface_id: 'floor', x: .5, y: 0, order: 3 },
      ] });
      await seedSaveSlots(page, { current, backup }, legacy);
      await page.goto('/');
      await page.waitForURL('**/versions/*/index.html');
      const menu = await visual.labels(['Novo jogo', 'Nenhum jogo salvo'], ['Novo jogo'], 'por', {
        clip: homeClip(page, 35, 330, 290, 140),
      });
      await tapOrClick(page, isMobile, menu('Novo jogo'));
      await visual.labels(labels, [], 'por', homeLabelOptions(page, labels));
      expect(JSON.parse(await readSaveSlot(page))).toEqual(starterSave);
      expect(await readSaveSlot(page, 'current', legacy)).toBe(current);
      expect(await readSaveSlot(page, 'backup', legacy)).toBe(backup);
      expect(errors).toEqual([]);
    });
}
