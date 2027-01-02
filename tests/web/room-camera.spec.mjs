import { afterSuccessfulMutation } from './narrative-fixture.mjs';
import { checkPackedMechanicsArt } from './mechanics-art-probes.mjs';
import { registerMelCamera } from './mel-camera.mjs';
import { homeDock, melHome, hasPackedMelHome, portrait, resumePortrait } from './portrait-fixture.mjs';
import { cropScreenshot } from './screenshot-bounds.mjs';
import { expect } from '@playwright/test';
import { test } from './canvas-frames.mjs';
import { getArtifactResource } from './artifact-probe.mjs';
import { packedEntryScene } from '../../tools/hosting/entry-scene.mjs';
import { contextualClip, decorationHudClip, returnLabel, storageLabel, tapOrClick, toggleTray, villageLabel } from './canvas-input.mjs';
import { seedSaveSlots, readSaveSlot, starterItems } from './ch02-storage.mjs';
import { gridFrame, hasSurfaceGrid, hasRoomCamera, hasPackedRoomCamera, hasHomePresentation, hasPackedHomePresentation } from './room-geometry-fixture.mjs';
import { hasCameraArt, assertPackedCameraArt, cameraArtFullFit, expectCameraBounds } from './camera-art-probes.mjs';

const windowColor = hasCameraArt ? 'window' : 'b6ccc1';
const horizonColor = hasCameraArt ? 'horizon' : '96674d';
const shelfColor = hasCameraArt ? 'shelf' : '9b6447';
const sofaColor = hasCameraArt ? 'sofa' : 'b66664';

function gridHorizon(page, zoom = 1) {
  const frame = gridFrame(page.viewportSize(), zoom);
  return frame.top + 126 * frame.width / 240;
}

async function choose(page, visual, isMobile, label, clip) {
  const locate = await visual.labels([label], isMobile ? [] : [label], 'por', { clip });
  await tapOrClick(page, isMobile, locate(label));
}

async function open(page, visual, isMobile, save) {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  page.on('console', message => { if (message.type() === 'error') errors.push(message.text()); });
  const raw = JSON.stringify(save);
  await seedSaveSlots(page, { current: raw, backup: raw });
  const info = await (await getArtifactResource(page, '/build-info.json')).json();
  const pack = await getArtifactResource(page, '/' + info.entrypoint.replace(/\.html$/, '.pck'));
  const data = await pack.body();
  expect(packedEntryScene(data)).toBe('shell');
  if (melHome) {
    expect(hasPackedMelHome(data)).toBe(true);
    checkPackedMechanicsArt(data);
  } else {
    expect(hasPackedRoomCamera(data)).toBe(true);
    expect(hasPackedHomePresentation(data)).toBe(hasHomePresentation);
    assertPackedCameraArt(data);
  }
  await page.goto('/');
  await page.waitForURL('**/' + info.entrypoint);
  await choose(page, visual, isMobile, 'Continuar');
  return { errors, raw };
}

async function expectUntouched(page, raw) {
  expect(await readSaveSlot(page)).toBe(raw);
  expect(await readSaveSlot(page, 'backup')).toBe(raw);
}

const fresh = { schema_version: 2, revision: 5, owned_item_ids: starterItems, completed_activity_ids: [],
  completed_dialogue_episode_ids: [], placements: [] };

async function dragEmpty(page, visual, isMobile, from, to) {
  if (isMobile) {
    const client = await visual.session();
    await client.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ ...from, id: 0 }] });
    await client.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [{ ...to, id: 0 }] });
    await client.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
  } else {
    await page.mouse.move(from.x, from.y);
    await page.mouse.down();
    await page.mouse.move(to.x, to.y, { steps: 4 });
    await page.mouse.up();
  }
}

test.skip((!hasRoomCamera && !melHome) || Boolean(process.env.HOSTING_URL), 'Camera validation needs the local matching artifact');

if (melHome) registerMelCamera({ open, dragEmpty, expectUntouched });
else registerFrontalCamera();

function registerFrontalCamera() {

test('portrait room starts fully framed; manual zoom and pan preserve the HUD, overview and save',
  async ({ page, visual, isMobile }, info) => {
    await page.setViewportSize({ width: 390, height: 844 });
    const { errors, raw } = await open(page, visual, isMobile, fresh);
    const initialFit = ([w, h, shelf]) => hasCameraArt ? cameraArtFullFit(page, w, h, shelf)
      : Math.abs(w.left - 35.75) < 4 && Math.abs(w.width - 65) < 5
      && Math.abs(h.top - 480) < 5 && Math.abs(shelf.left - 265) < 5
      && Math.abs(shelf.width - 65) < 6;
    const { png, matches: [initial] } = await expectCameraBounds(page, visual, 'Initial portrait edit fits both landmarks',
      [windowColor, horizonColor, shelfColor], { matchesFrame: initialFit });
    const labels = [villageLabel, homeDock ? 'Decorar' : 'Inventário', 'Ver sala'];
    // This case fixes the viewport at 390 × 844. Isolate the three text
    // interiors so moving artwork between buttons cannot change OCR boxes.
    const interiors = homeDock ? [[40, 60], [145, 100], [275, 84]].map(([x, width]) =>
      ({ x, width, y: 796, height: 25 })) : [[25, 84], [215, 78], [318, 60]].map(([x, width]) =>
      ({ x, width, y: 18, height: 34 }));
    const readHud = async frame => {
      const positions = new Map();
      for (const [index, label] of labels.entries()) {
        const clip = portrait ? interiors[index] : decorationHudClip(page);
        const locate = await visual.labels([label], [], 'por', { clip, frame });
        positions.set(label, locate(label));
      }
      return label => positions.get(label);
    };
    const hudBefore = await readHud(png);
    await info.attach('camera-initial-full-fit', { body: png, contentType: 'image/png' });
    await dragEmpty(page, visual, isMobile, { x: 190, y: 390 }, { x: 275, y: 390 });
    await expectCameraBounds(page, visual, 'Dragging empty stage cannot pan the complete fit',
      [windowColor, horizonColor, shelfColor], { matchesFrame: initialFit });
    await expectUntouched(page, raw);
    // Deliberately magnify before testing pan: the default is not cropped.
    if (isMobile) {
      const client = await visual.session();
      const a = { x: 145, y: 422, id: 0 }, b = { x: 245, y: 422, id: 1 };
      await client.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [a] });
      await client.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [a, b] });
      await client.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [
        { ...a, x: 120 }, { ...b, x: 270 },
      ] });
      await client.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
    } else {
      await page.mouse.move(195, 422);
      await page.mouse.wheel(0, -60);
    }
    const zoomed = await expectCameraBounds(page, visual, 'Manual zoom enlarges the room from its full fit',
      [windowColor, horizonColor], { matchesFrame: ([w, h]) =>
        w.height > initial.height * 1.12
        && (hasSurfaceGrid ? Math.abs(h.top - gridHorizon(page, isMobile ? 1.5 : 1.15)) < 3 : h.top > 485) });
    await info.attach('camera-before-pan', { body: zoomed.png, contentType: 'image/png' });
    await dragEmpty(page, visual, isMobile, { x: 190, y: 390 }, { x: 275, y: 390 });
    // At mobile pinch zoom the left curtain starts offscreen. Its visible
    // left edge cannot track travel. The right edge stays in frame throughout.
    const pan = await expectCameraBounds(page, visual, 'Panning right exposes the complete window at unchanged magnification',
      [windowColor, horizonColor], { matchesFrame: ([w, h]) =>
        (portrait ? w.left + w.width > zoomed.matches[0].left + zoomed.matches[0].width + 10
          : w.left > zoomed.matches[0].left + 10) && w.left > 24
        && Math.abs(w.width - w.height * (portrait ? 54 / 44 : hasCameraArt ? 53 / 66 : 40 / 37)) < 4
        && w.height === zoomed.matches[0].height && h.top === zoomed.matches[1].top });
    const hudAfter = await readHud(pan.png);
    if (portrait) {
      for (const [index, clip] of interiors.entries()) {
        expect(cropScreenshot(pan.png, clip).equals(cropScreenshot(png, clip)),
          labels[index] + ' pixels stay fixed through zoom and pan').toBe(true);
      }
    }
    for (const label of labels) expect(hudAfter(label)).toEqual(hudBefore(label));
    await expectUntouched(page, raw);
    await info.attach('camera-after-pan', { body: pan.png, contentType: 'image/png' });

    await tapOrClick(page, isMobile, hudAfter('Ver sala'));
    const overview = await expectCameraBounds(page, visual, 'Overview fits the complete room and full window',
      [windowColor, horizonColor], { matchesFrame: ([w, h]) => hasCameraArt ? cameraArtFullFit(page, w, h)
        : Math.abs(w.left - 35.75) < 4 && Math.abs(w.width - 65) < 5 && Math.abs(h.top - 480) < 5 });
    await info.attach('camera-overview', { body: overview.png, contentType: 'image/png' });
    // Reuse the verified overview frame and isolate the return control.
    const edit = await visual.labels([returnLabel], isMobile ? [] : [returnLabel], 'por', {
      clip: homeDock ? contextualClip(page) : { x: 11, y: 783, width: 90, height: 48 }, frame: overview.png,
    });
    await tapOrClick(page, isMobile, edit(returnLabel));
    const restored = await expectCameraBounds(page, visual, 'Editing restores the panned camera exactly', [windowColor, horizonColor], {
      matchesFrame: ([w, h]) => Math.abs(w.left - pan.matches[0].left) < 2
        && Math.abs(w.width - pan.matches[0].width) < 2 && h.top === pan.matches[1].top,
    });
    await info.attach('camera-edit-restored', { body: restored.png, contentType: 'image/png' });
    await expectUntouched(page, raw);
    expect(errors).toEqual([]);
  });

test('camera zoom uses the native wheel or two touches and a display transition cancels the gesture',
  async ({ page, visual, isMobile }, info) => {
    await page.setViewportSize(portrait ? { width: 360, height: 640 } : { width: 844, height: 390 });
    const { errors, raw } = await open(page, visual, isMobile, fresh);
    const initial = await expectCameraBounds(page, visual, 'Edit starts at the full-room fit', [windowColor, horizonColor], {
      matchesFrame: ([w, h]) => hasCameraArt ? cameraArtFullFit(page, w, h)
        : w.left > 180 && w.height > 70 && w.height < 90,
    });
    if (isMobile) {
      const client = await visual.session();
      // Keep the entire authored green window frame visible at the test
      // zoom. The historical fixture sampled taller placeholder glass.
      const points = portrait ? [{ x: 43, y: 240, id: 0 }, { x: 143, y: 240, id: 1 }] : hasCameraArt
        ? [{ x: 285, y: 90, id: 0 }, { x: 405, y: 90, id: 1 }]
        : [{ x: 360, y: 210, id: 0 }, { x: 470, y: 210, id: 1 }];
      const target = portrait ? [24, 162] : hasCameraArt ? [260, 430] : [310, 500];
      await client.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [points[0]] });
      await client.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: points });
      await client.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [
        { ...points[0], x: target[0] }, { ...points[1], x: target[1] },
      ] });
    } else {
      // Zoom at a visible landmark rather than clipping it out of the viewport
      // at maximum magnification with a large wheel delta.
      const w = initial.matches[0];
      await page.mouse.move(w.left + w.width / 2, w.top + w.height - 10);
      await page.mouse.wheel(0, -60);
    }
    const beforeResize = hasSurfaceGrid && gridFrame(page.viewportSize());
    const zoomed = await expectCameraBounds(page, visual, 'Gesture enlarges the rendered landmark at the edit camera focus',
      hasSurfaceGrid ? [windowColor, horizonColor] : [windowColor], {
        matchesFrame: ([w]) => w.width > initial.matches[0].width * 1.12,
      });
    await info.attach(portrait ? 'camera-zoomed-portrait' : 'camera-zoomed-landscape', { body: zoomed.png, contentType: 'image/png' });
    await expectUntouched(page, raw);
    if (portrait && isMobile) {
      await page.setViewportSize({ width: 844, height: 390 });
      await resumePortrait(page);
    } else await page.setViewportSize({ width: 390, height: 844 });
    // These gestures leave the plinth visible and the focus inside the
    // new pan limits. Its offset from the edit center must survive a
    // resize, scaled by the change in fit, regardless of wheel granularity.
    let expectedHorizon;
    if (hasSurfaceGrid) {
      const after = gridFrame(page.viewportSize());
      const offset = zoomed.matches[1].top - (beforeResize.top + beforeResize.height / 2);
      expectedHorizon = after.top + after.height / 2 + offset * after.width / beforeResize.width;
    }
    const rotated = await expectCameraBounds(page, visual, 'Rotated camera renders the new portrait horizon', [horizonColor], {
      matchesFrame: ([h]) => h.width === 390 && (hasSurfaceGrid
        ? Math.abs(h.top - expectedHorizon) < 4
        : h.top > 450 && h.top < 600),
    });
    if (isMobile) {
      const client = await visual.session();
      await client.send('Input.dispatchTouchEvent', { type: 'touchMove',
        touchPoints: [{ x: 140, y: 400, id: 0 }, { x: 250, y: 410, id: 1 }] });
      await client.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
      await expectCameraBounds(page, visual, 'Stale pinch release cannot move the rotated camera again', [horizonColor], {
        matchesFrame: ([h]) => h.top === rotated.matches[0].top && h.width === rotated.matches[0].width,
      });
    }
    await info.attach('camera-rotated', { body: rotated.png, contentType: 'image/png' });
    await expectUntouched(page, raw);
    expect(errors).toEqual([]);
  });

test('compact tray and zoom controls preserve the landmarks and save',
  async ({ page, visual, isMobile }, info) => {
    test.skip(!hasHomePresentation, 'The new Home presentation lands separately from its tests');
    await page.setViewportSize(portrait ? { width: 320, height: 568 } : { width: 568, height: 320 });
    const { raw, errors } = await open(page, visual, isMobile, fresh);
    const landmarks = [windowColor, horizonColor, shelfColor];
    if (homeDock) await toggleTray(page, visual, isMobile, true);
    const openTray = await expectCameraBounds(page, visual, 'Initial tray is clear of the room with full window and shelf',
      [...landmarks, sofaColor], { matchesFrame: ([window, horizon, shelf, grip]) =>
        (hasCameraArt ? cameraArtFullFit(page, window, horizon, shelf)
          : Math.abs(window.left - 110) < 3 && Math.abs(window.width - 71) < 3
            && Math.abs(horizon.top - 223) < 3 && Math.abs(shelf.left - 360) < 3)
        && grip.left + grip.width < 70 });
    await info.attach(portrait ? 'compact-portrait-open-tray' : 'compact-landscape-open-tray', { body: openTray.png, contentType: 'image/png' });
    if (homeDock) await toggleTray(page, visual, isMobile, false);
    else await choose(page, visual, isMobile, 'Inventário', decorationHudClip(page));
    const fit = await expectCameraBounds(page, visual, 'Collapsing the tray leaves all landmarks in the same place', landmarks, {
      absent: [sofaColor],
    });
    expect(fit.matches.slice(0, landmarks.length)).toEqual(openTray.matches.slice(0, landmarks.length));

    if (homeDock) await toggleTray(page, visual, isMobile, true);
    await tapOrClick(page, isMobile, homeDock ? { x: 287, y: 33 } : portrait ? { x: 244, y: 434 } : { x: 538, y: 90 });
    await expectCameraBounds(page, visual, 'Plus magnifies the rendered room', [windowColor, horizonColor], {
      matchesFrame: ([window, horizon]) => window.height >= fit.matches[0].height * 1.12
        && (hasSurfaceGrid ? Math.abs(horizon.top - gridHorizon(page, 1.15)) < 3
          : horizon.top > fit.matches[1].top + 6),
    });
    await tapOrClick(page, isMobile, homeDock ? { x: 240, y: 33 } : portrait ? { x: 292, y: 434 } : { x: 538, y: 140 });
    await expectCameraBounds(page, visual, 'Minus returns the room to the identical complete fit', landmarks, {
      matchesFrame: matches => matches.every((match, index) =>
        ['left', 'top', 'width', 'height'].every(key => match[key] === fit.matches[index][key])),
    });
    await expectUntouched(page, raw);
    expect(errors).toEqual([]);
  });

test('incompatible legacy support stays byte-exact until its explicit inventory return',
  async ({ page, visual, isMobile }, info) => {
    await page.setViewportSize({ width: 390, height: 844 });
    const save = { ...fresh, placements: [{ item_id: 'sofa', room_id: 'living_room', surface_id: 'floor',
      x: 0.5, y: 0, order: 3 }] };
    const { errors, raw } = await open(page, visual, isMobile, save);
    if (homeDock) await toggleTray(page, visual, isMobile, true);
    const visible = await expectCameraBounds(page, visual, 'Old sofa is in inventory, not silently relocated into the room', [sofaColor], {
      absent: hasCameraArt ? ['sofaInRoom'] : [],
      matchesFrame: ([item]) => item.top > 740,
    });
    await info.attach('legacy-item-in-inventory', { body: visible.png, contentType: 'image/png' });
    await expectUntouched(page, raw);
    if (homeDock) {
      const [grip] = visible.matches;
      await tapOrClick(page, isMobile, { x: grip.left + grip.width / 2, y: grip.top + grip.height / 2 });
    } else if (hasCameraArt) {
      // Read the name button from the frame that already proved the sofa
      // is in this tray. Crop away the artwork and neighboring item's name.
      const sofa = await visual.labels(['Sofá'], isMobile ? [] : ['Sofá'], 'por', {
        clip: { x: 85, y: 774, width: 85, height: 30 }, frame: visible.png,
      });
      await tapOrClick(page, isMobile, sofa('Sofá'));
    } else {
      const clip = { x: 0, y: 730, width: 390, height: 114 };
      await choose(page, visual, isMobile, 'Sofá', clip);
    }
    await expectUntouched(page, raw);
    // Isolate the contextual action from the legacy warning and inventory names.
    const returned = await visual.labels([storageLabel], isMobile ? [] : [storageLabel], 'por', {
      clip: homeDock ? contextualClip(page) : portrait ? { x: 0, y: 665, width: 390, height: 96 }
        : hasHomePresentation ? { x: 11, y: 701, width: 176, height: 43 }
        : { x: 11, y: 70, width: 176, height: 43 }, fullFrame: true,
    });
    await info.attach('legacy-item-return-action', { body: visual.lastFrame(), contentType: 'image/png' });
    await tapOrClick(page, isMobile, returned(storageLabel));
    let current;
    await expect.poll(async () => (current = JSON.parse(await readSaveSlot(page))).revision).toBe(save.revision + 1);
    expect(current).toEqual(afterSuccessfulMutation({ ...save, revision: save.revision + 1, placements: [] }));
    expect(await readSaveSlot(page, 'backup')).toBe(raw);
    expect(errors).toEqual([]);
  });
}
