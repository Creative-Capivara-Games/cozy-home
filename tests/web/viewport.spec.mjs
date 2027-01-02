import { expectRotationPrompt, gameArea, homeDock, melHome, playfield, portrait, resumePortrait } from './portrait-fixture.mjs';
import { getArtifactResource } from './artifact-probe.mjs';
import { existsSync } from 'node:fs';
import { expect } from '@playwright/test';
import { PNG } from 'playwright-core/lib/utilsBundle';
import { primaryMenuClip, decorationHudClip, dockClip, homeClip, homeLabelOptions, settingsPanelClip, tapOrClick, toggleTray, villageLabel } from './canvas-input.mjs';
import { test } from './canvas-frames.mjs';
import { advanceSetup, dialogueActionClip, hasDialogue } from './dialogue-fixture.mjs';
import { hasAzulejo, withMechanicsArt } from './mechanics-art-probes.mjs';
import { readSaveSlot, seedSaveSlots, starterItems, starterSave } from './ch02-storage.mjs';
import { hasNarrative } from './narrative-fixture.mjs';
import { hasHomePresentation, hasSurfaceGrid } from './room-geometry-fixture.mjs';
import { cropScreenshot, screenshotColorBounds } from './screenshot-bounds.mjs';

const available = existsSync(new URL('../../scripts/services/web_viewport.js', import.meta.url));
const sizes = [[320, 568], [390, 844], [844, 390], [768, 1024], [1366, 768], [740, 320]];
// Settings and Home showed insufficient scenario margin at large high-DPR sizes.
// Keep the other matrices together to avoid repeating their expensive setup.
const matrix = portrait ? 'in portrait across six viewport changes' : 'at all six viewports';
const groups = [
  { name: 'four phone viewports', sizes: [sizes[0], sizes[1], sizes[2], sizes[5]], navigate: true },
  { name: 'tablet and desktop viewports', sizes: sizes.slice(3, 5), navigate: false },
];
// A lilac sofa gives Mel a unique visual marker in both the card and the diorama.
const startingSave = melHome ? {
  ...starterSave, revision: 3, mel: { ...starterSave.mel, finishes: { sofa: 'lilac' } },
} : { schema_version: 1, revision: 3, owned_item_ids: starterItems,
  completed_activity_ids: [], placements: [] };

const hasRoomArt = existsSync(new URL('../../assets/art/ch06/room/living_room.png', import.meta.url));
const hasSofaArt = existsSync(new URL('../../assets/art/ch06/visual_fits/sofa.png', import.meta.url));
const hasPuzzleArt = existsSync(new URL('../../assets/art/ch06/minigames/davi_poster.png', import.meta.url));
const hasSearchArt = existsSync(new URL('../../assets/art/ch06/minigames/nataliana_room.png', import.meta.url));
const hasAudioSettings = existsSync(new URL('../../scripts/audio/audio_preferences.gd', import.meta.url));
// Hand-picked opaque pixels in the authored room and sofa. The sofa swatch
// also appears on the plant, so observe the first inventory slot for pickup.
const stageColor = portrait ? 'ffedcb' : hasRoomArt ? 'fda95b' : '96674d';
const sofaColor = melHome ? 'baa6d8' : portrait ? 'ed806d' : hasSofaArt ? 'a6933d' : 'b66664';
const puzzleBoardColors = ['70515e', '765246'];
const puzzleColors = hasPuzzleArt ? [...puzzleBoardColors, portrait ? '27596a' : 'fbc331'] : puzzleBoardColors;
const searchColors = hasSearchArt ? ['69483c', portrait ? 'f9cb95' : '787c08'] : ['69483c'];

test.skip(!available || Boolean(process.env.HOSTING_URL),
  'CH-01A display tests require the local Web export with the viewport bridge');

function scan(visual, labels, clip, options = {}) {
  return visual.labels(labels, [], 'por', { clip, ...options });
}

async function press(page, isMobile, visual, label, clip) {
  const labelAt = (await scan(visual, [label], clip))(label);
  await tapOrClick(page, isMobile, labelAt);
}

async function menuControls(page, visual, labels, options) {
  if (hasSurfaceGrid && labels.length === 1 && labels[0] === 'Continuar') {
    return scan(visual, labels, primaryMenuClip(page), options);
  }
  const clip = await settingsPanelClip(page);
  const { width, height } = playfield(page);
  const scale = Math.min(width, height) / 360;
  const menuHeight = Math.min(height, Math.ceil(340 * scale));
  const panel = { ...clip, y: Math.floor((height - menuHeight) / 2), height: menuHeight };
  // All matrix cases seed a save. Read the three actions from their
  // respective rows, leaving out the arrow and sliders on either side.
  if (hasSurfaceGrid) {
    const row = (offset, center = 0) => ({
      x: Math.round(panel.width / 2 + (center - 85) * scale),
      y: Math.round(panel.height / 2 + (offset - 15) * scale),
      width: Math.round(170 * scale), height: Math.round(30 * scale),
    });
    return scan(visual, labels, panel, { ...options, textLines: {
      Continuar: row(-29, -13), 'Novo jogo': row(29), Configurações: row(112, 13),
    } });
  }
  return scan(visual, labels, panel, options);
}

async function continueSavedGame(page, visual) {
  const menu = await menuControls(page, visual, ['Continuar']);
  await tapOrClick(page, true, menu('Continuar'));
}

function neighborhoodClip(page, area = playfield(page)) {
  if (melHome) return homeClip(page, 38, 15, 51, 36, area);
  if (homeDock) return homeClip(page, 29, -45, 70, 25);
  // On the smallest phone the map pin and first letter form one OCR token.
  // Keep the entire word inside the first button, excluding the icon.
  const field = playfield(page);
  if (portrait && field.width === 320) return { x: field.x + 22, y: 15, width: 66, height: 27 };
  return decorationHudClip(page);
}

function stageHeaderClip(page, depth) {
  const { width, height } = playfield(page);
  const scale = Math.min(width, height) / 360;
  const stageWidth = Math.min(width, Math.ceil(660 * scale));
  const y = Math.max(0, Math.floor((height - 736 * scale) / 2));
  return { x: playfield(page).x + Math.floor((width - stageWidth) / 2), y,
    width: stageWidth, height: Math.min(height - y, Math.ceil(depth * scale)) };
}

// The CH-11 cards introduce more borders inside the unchanged header clip.
// If sparse OCR misses the root labels, inspect the interior of that same
// rendered observation. The complete labels and six viewports remain required.
function scanHub(page, visual, labels, area = playfield(page)) {
  const clip = stageHeaderClip(page, 320);
  if (portrait && hasSurfaceGrid) {
    // At all six portrait fits the two unlocked roots keep their signs
    // at these logical positions. Omit the house and arrow icons.
    const field = area;
    // The 736-unit stage is centered with a minimum 10-unit margin.
    // Taller phones shift the entire map down relative to the canvas.
    const scale = field.width / 360;
    const inset = Math.max(0, (field.height - (736 + 20) * scale) / 2);
    const line = (x, y, width, height) => homeClip(page, x, y, width, height,
      { ...field, x: 0, y: Math.round(inset) });
    return scan(visual, labels, field, { textLines: {
      Casa: line(49, 19, 55, 31),
      espetáculo: line(187, 180, 129, 24),
      'do lago': line(52, 362, 139, 28),
      criatura: line(65, 362, 71, 28),
    } });
  }
  if (portrait) return scan(visual, labels, area);
  if (!hasNarrative) return scan(visual, labels, clip);
  const { width, height } = playfield(page);
  const scale = Math.min(width, height) / 360;
  const x = Math.floor(25 * scale), y = Math.floor(38 * scale);
  return scan(visual, labels, clip, { inset: { x, y,
    width: clip.width - 2 * x, height: clip.height - y } });
}

// Both roots are fully visible after returning from the final 740×320
// observation, but borders and the focused button can obscure OCR in the
// whole header (CI #175). Keep the original Casa and encounter assertions;
// isolate the selected root from the very same confirmed hub frame.
async function scanReturnedHub(page, visual, encounter) {
  if (portrait || !hasNarrative) return scanHub(page, visual, ['Casa', encounter]);
  const stage = stageHeaderClip(page, 320);
  const { width, height } = playfield(page);
  const scale = Math.min(width, height) / 360;
  if (width / scale < 580) return scanHub(page, visual, ['Casa', encounter]);
  await scan(visual, ['Casa'], stageHeaderClip(page, 90), { fullFrame: true });
  const right = encounter === 'do lago';
  const inset = Math.floor(10 * scale);
  const left = stage.x + (right ? Math.floor(stage.width / 2) : 0) + inset;
  const top = stage.y + Math.floor((right ? 108 : 138) * scale);
  const clip = { x: left, y: top,
    width: Math.floor(stage.width / 2) - 2 * inset,
    height: Math.ceil(80 * scale) };
  await visual.labels([encounter], [], 'por', { clip, frame: visual.lastFrame() });
}

function activityBackClip(page) {
  const { width, height } = playfield(page);
  const scale = Math.min(width, height) / 360;
  const stage = stageHeaderClip(page, 90);
  return { x: stage.x + Math.round(20 * scale), y: stage.y + Math.round(19 * scale),
    width: Math.ceil(70 * scale), height: Math.ceil(34 * scale) };
}

function resetDialogClip(page) {
  const { width, height } = playfield(page);
  const scale = Math.min(width, height) / 360;
  const scanWidth = Math.min(width, Math.ceil(350 * scale));
  return { x: playfield(page).x + Math.floor((width - scanWidth) / 2), y: Math.floor(height / 2 + 22 * scale),
    width: scanWidth, height: Math.ceil(38 * scale) };
}

async function load(page, state) {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  page.on('console', message => {
    if (message.type() === 'error') errors.push(message.text());
  });
  if (state) {
    const body = JSON.stringify(state);
    await seedSaveSlots(page, { current: body, backup: body });
  }
  const info = await (await getArtifactResource(page, '/build-info.json')).json();
  await page.goto('/');
  await page.waitForURL('**/' + info.entrypoint);
  // The menu matrix can resize before any OCR read. Godot installs the
  // viewport bridge during startup, before the loader overlay disappears.
  await expect(page.locator('#status')).toHaveCount(0, { timeout: 20_000 });
  return errors;
}

const fullscreen = page => page.evaluate(() => document.fullscreenElement === document.documentElement);

async function openSavedHome(page, isMobile, visual) {
  const errors = await load(page, startingSave);
  const menu = await menuControls(page, visual, ['Continuar']);
  await tapOrClick(page, isMobile, menu('Continuar'));
  return errors;
}

// The icon-only action has three ink lines inside the settings button. Check its
// rendered interior at every size and activate that observed target.
async function settingsIcon(page, visual) {
  const canvas = await gameCanvasClip(page);
  if (melHome) {
    const clip = homeClip(page, -47, 20, 25, 25, canvas);
    // Downsampling blends the dark strokes with the peach fill. Require the
    // three distinct horizontal bars, including gaps, at the authored spacing.
    await visual.step('Find all three Mel settings sliders', async () => {
      await expect.poll(async () => {
        await visual.paint();
        const { data, width, height } = PNG.sync.read(await visual.capture(clip));
        const bars = [];
        let previous = -2;
        for (let y = 0; y < height; y++) {
          let ink = 0;
          for (let x = 0; x < width; x++) {
            const offset = (y * width + x) * 4;
            if (data[offset] < 150 && data[offset + 1] < 130 && data[offset + 2] < 130) ink++;
          }
          if (ink < width * .4) continue;
          if (y > previous + 1) bars.push(y);
          previous = y;
        }
        return bars.map(y => Math.round(y * 4 / height));
      }).toEqual([1, 2, 3]);
    });
    return { x: clip.x + clip.width / 2, y: clip.y + clip.height / 2 };
  }
  const clip = homeClip(page, -52, 22, 30, 30, canvas);
  const { matches: [ink] } = await visual.bounds('Find Home settings sliders', ['593c38'], {
    clip, matchesFrame: ([box]) => box.width > clip.width * .4 && box.height > clip.height * .4,
  });
  return { x: clip.x + ink.left + ink.width / 2, y: clip.y + ink.top + ink.height / 2 };
}

async function openHomeSettings(page, isMobile, visual) {
  if (melHome || homeDock) return tapOrClick(page, isMobile, await settingsIcon(page, visual));
  const hud = await scan(visual, ['Ajustes'], decorationHudClip(page));
  await tapOrClick(page, isMobile, hud('Ajustes'));
}

async function fullscreenSettings(page, visual, labels, onMatch) {
  const options = { exact: true, onMatch };
  if (hasAudioSettings) {
    // Desktop OCR can group the two action labels into a single line beside
    // the audio controls. Scan each button separately in the same frame.
    const { width, height } = await settingsPanelClip(page);
    if (hasSurfaceGrid) {
      // Fullscreen changes the length of the left action. Measure each
      // line inside the live panel and retain exact label matching.
      const line = (x, w) => ({ x: Math.floor(width * x), y: Math.floor(height * 0.81),
        width: Math.floor(width * w), height: Math.ceil(height * 0.13) });
      options.textLines = {
        'Tela cheia': line(0.02, 0.44), 'Sair da tela cheia': line(0.01, 0.51),
        Fechar: line(0.60, 0.38),
      };
    }
    const top = Math.floor(height * 0.71);
    const bottom = Math.ceil(height * 0.9);
    const middle = Math.floor(width / 2);
    const margin = Math.floor(width * 0.02);
    options.inset = [
      { x: margin, y: top, width: middle - 2 * margin, height: bottom - top },
      { x: middle + margin, y: top, width: width - middle - 2 * margin, height: bottom - top },
    ];
  }
  return scan(visual, labels, () => settingsPanelClip(page), options);
}

async function gameCanvasClip(page) {
  // Headless Chromium can change the effective viewport when entering fullscreen.
  const { x, y, width, height } = await page.locator('canvas').boundingBox();
  return { x: Math.round(x), y: Math.round(y), width: Math.round(width), height: Math.round(height) };
}

async function sofaGripClip(page) {
  const canvas = await gameCanvasClip(page);
  if (melHome || homeDock) return homeClip(page, 10, -92, 65, 72, canvas);
  if (!hasSofaArt) return canvas;
  const { x, y, width, height } = canvas;
  const scale = Math.min(width, height) / 360;
  const extent = Math.ceil(80 * scale);
  if (width > height) {
    return { x, y: y + Math.floor(58 * scale), width: extent, height: extent };
  }
  // The tray is centered and capped at 382 logical pixels in portrait.
  return { x: x + Math.max(0, Math.floor((width - 382 * scale) / 2)),
    y: y + height - Math.ceil(88 * scale), width: extent, height: Math.ceil(88 * scale) };
}

async function chooseOpenInventory(page, isMobile, visual) {
  if (melHome) {
    // Toggle the overview with the placed tab active. Check only the card
    // region for disappearance, since the room sofa is visible in both modes.
    const card = () => sofaGripClip(page);
    const tab = homeClip(page, 127, -151, 102, 39);
    const { matches: [placed] } = await visual.bounds('Find the inactive Na sala tab', ['185654'], {
      clip: tab, matchesFrame: ([box]) => box.width >= tab.width * .9 && box.height >= tab.height * .9,
    });
    await tapOrClick(page, isMobile, {
      x: tab.x + placed.left + placed.width / 2, y: tab.y + placed.top + placed.height / 2,
    });
    await visual.bounds('Na sala shows the placed sofa', [sofaColor], { clip: card });
    await press(page, isMobile, visual, 'Ver sala', homeClip(page, 102, 13, 128, 38));
    await visual.bounds('Overview hides the card', ['faeacb'], { clip: card, absent: [sofaColor] });
    await press(page, isMobile, visual, 'Decorar', homeClip(page, 102, -56, 156, 36));
    await visual.bounds('Editing restores Na sala', [sofaColor], { clip: card });
    return;
  }
  if (!hasHomePresentation) return;
  // With the tray closed, OCR on the entire header can join the text
  // and the adjacent eye icon. Read only the inventory button interior.
  const field = playfield(page);
  const scale = field.width / 390;
  const hud = portrait ? {
    x: field.x + Math.round(215 * scale), y: Math.round(18 * scale),
    width: Math.round(78 * scale), height: Math.round(34 * scale),
  } : decorationHudClip(page);
  if (homeDock) {
    await toggleTray(page, visual, isMobile, true);
    await visual.bounds('The opened tray shows the sofa', [sofaColor], { clip: () => sofaGripClip(page) });
    await toggleTray(page, visual, isMobile, false);
  } else await press(page, isMobile, visual, 'Inventário', hud);
  // The house seen through the window has a coral roof. Check for the
  // actual sofa at both scales, including the inventory, in the same frame.
  const view = portrait ? withMechanicsArt(visual) : visual;
  const collapsed = await view.bounds('The player collapses the eligible tray', [stageColor], {
    absent: [portrait ? '@sofa' : sofaColor],
  });
  if (homeDock) await toggleTray(page, visual, isMobile, true);
  else {
    const reopen = await scan(visual, ['Inventário'], hud, { frame: collapsed.png });
    await tapOrClick(page, isMobile, reopen('Inventário'));
  }
  await visual.bounds('The player opens the tray before changing display mode', [sofaColor],
    hasSofaArt ? { clip: () => sofaGripClip(page) } : {});
}

// Only native fullscreen takes dimensions from the host window. Keep the
// ordinary device emulation independent of the fullscreen surface.
const fullscreenTest = test.extend({
  launchOptions: async ({ launchOptions }, use, workerInfo) => {
    const { isMobile, viewport } = workerInfo.project.use;
    if (!portrait || !isMobile) return use(launchOptions);
    await use({
      ...launchOptions,
      args: [...launchOptions.args, `--window-size=${viewport.width},${viewport.height}`],
    });
  },
});

fullscreenTest('Settings toggles browser fullscreen and reflects both states', async ({ page, visual, isMobile }, info) => {
  const errors = await openSavedHome(page, isMobile, visual);
  await chooseOpenInventory(page, isMobile, visual);
  if (homeDock && !melHome) await toggleTray(page, visual, isMobile, false);
  await openHomeSettings(page, isMobile, visual);
  const entry = await fullscreenSettings(page, visual, ['Tela cheia']);
  await tapOrClick(page, isMobile, entry('Tela cheia'));
  await expect.poll(() => fullscreen(page)).toBe(true);

  const exit = await fullscreenSettings(page, visual, ['Sair da tela cheia', 'Fechar'],
    png => info.attach('settings-fullscreen', { body: png, contentType: 'image/png' }));
  await tapOrClick(page, isMobile, exit('Sair da tela cheia'));
  await expect.poll(() => fullscreen(page)).toBe(false);
  const windowed = await fullscreenSettings(page, visual, ['Tela cheia', 'Fechar']);

  // Verify the same Settings control supports reentry and can close while fullscreen.
  await tapOrClick(page, isMobile, windowed('Tela cheia'));
  await expect.poll(() => fullscreen(page)).toBe(true);
  const reopened = await fullscreenSettings(page, visual, ['Fechar']);
  await tapOrClick(page, isMobile, reopened('Fechar'));
  if (homeDock && !melHome) await press(page, isMobile, visual, 'Decorar', dockClip(page, await gameCanvasClip(page)));
  await visual.bounds('Find the inventory sofa after closing Settings in fullscreen', [sofaColor], {
    clip: () => sofaGripClip(page),
  });
  expect(await fullscreen(page)).toBe(true);
  expect(JSON.parse(await readSaveSlot(page))).toEqual(startingSave);
  expect(errors).toEqual([]);
});

fullscreenTest('Browser exits fullscreen during a drag and cancels placement', async ({ page, visual, isMobile }, info) => {
  const errors = await openSavedHome(page, isMobile, visual);
  await chooseOpenInventory(page, isMobile, visual);
  const client = await visual.session();
  // Establish browser fullscreen directly. The Settings scenario verifies the user-facing controls.
  const result = await client.send('Runtime.evaluate', {
    expression: 'document.documentElement.requestFullscreen()', awaitPromise: true, userGesture: true,
  });
  expect(result.exceptionDetails).toBeUndefined();
  await expect.poll(() => fullscreen(page)).toBe(true);

  const { matches: [sofa], clip } = await visual.bounds('Find the sofa grip in fullscreen', [sofaColor], {
    clip: () => sofaGripClip(page),
  });
  const from = { x: Math.round(clip.x + sofa.left + sofa.width / 2),
    y: Math.round(clip.y + sofa.top + sofa.height / 2) };
  const canvas = hasSofaArt ? await gameCanvasClip(page) : clip;
  const side = Math.min(canvas.width, canvas.height);
  // Drag the Mel card onto the free floor at the right edge of the rug.
  const to = melHome ? {
    x: Math.round(canvas.x + canvas.width * .60), y: Math.round(canvas.y + canvas.height / 2),
  } : { x: Math.round(canvas.x + canvas.width / 2),
    y: Math.round(canvas.y + (canvas.height - side) / 2 + side * 0.86) };
  if (isMobile) {
    await client.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [from] });
    await client.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [to] });
  } else {
    await page.mouse.move(from.x, from.y);
    await page.mouse.down();
    await page.mouse.move(to.x, to.y, { steps: 3 });
  }
  const validCue = hasSurfaceGrid ? '086559' : '3c6448';
  // Mel moves the actual sofa while the pointer is down. Its tray thumbnail
  // cannot satisfy the check for upholstery to the right of the room centre.
  const active = melHome
    ? await visual.bounds('Sofa preview reaches the right floor', [sofaColor], {
      clip: canvas, matchesFrame: ([sofa]) => sofa.left + sofa.width > canvas.width * .65,
    })
    : await visual.bounds('Confirm the valid placement preview while holding the pointer', [validCue], {
      clip: () => gameCanvasClip(page),
    });
  await info.attach('fullscreen-active-drag', { body: active.png, contentType: 'image/png' });

  await page.evaluate(() => document.exitFullscreen());
  await expect.poll(() => fullscreen(page)).toBe(false);
  const windowed = playfield(page);
  const cancelled = await visual.bounds('Find the inventory sofa with no placement preview after exit', [sofaColor],
    melHome ? {
      matchesFrame: ([sofa]) => sofa.left + sofa.width < windowed.x + windowed.width / 2
        && sofa.top < windowed.y + windowed.height / 2,
    } : { absent: [validCue] });
  if (hasSofaArt) {
    // Keep preview absence over the entire frame and localize the sofa in that
    // same observation. The plant shares its swatch in the authored palette.
    const inventory = cropScreenshot(cancelled.png, await sofaGripClip(page));
    expect(screenshotColorBounds(inventory, [sofaColor])[0].count).toBeGreaterThan(20);
  }
  await info.attach('fullscreen-cancelled-drag', { body: cancelled.png, contentType: 'image/png' });
  if (isMobile) await client.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
  else await page.mouse.up();

  if (homeDock && !melHome) await toggleTray(page, visual, isMobile, false);
  await openHomeSettings(page, isMobile, visual);
  await fullscreenSettings(page, visual, ['Tela cheia', 'Fechar']);
  expect(JSON.parse(await readSaveSlot(page))).toEqual(startingSave);
  expect(errors).toEqual([]);
});

test('unsupported and rejected fullscreen leave Settings and Continue usable', async ({ page, visual, isMobile }, info) => {
  await page.addInitScript(() => {
    if (sessionStorage.getItem('cozy-test-unsupported')) {
      Object.defineProperty(document, 'fullscreenEnabled', { value: false });
      return;
    }
    Element.prototype.requestFullscreen = function () {
      window.activationAtRequest = navigator.userActivation.isActive;
      return Promise.reject(new DOMException('Simulated denial', 'NotAllowedError'));
    };
  });
  const errors = await load(page, startingSave);
  const openSettings = async () => {
    if (isMobile) {
      await continueSavedGame(page, visual);
      await openHomeSettings(page, true, visual);
    } else {
      await press(page, false, visual, 'Configurações');
    }
  };
  // Both display actions and the feedback sit below the two audio rows.
  // Exclude the unrelated sliders, while retaining the full evidence frame.
  const displayControls = async () => {
    const panel = await settingsPanelClip(page);
    if (hasAudioSettings && isMobile) {
      const skip = Math.floor(panel.height * 0.65);
      panel.y += skip;
      panel.height -= skip;
    }
    return panel;
  };
  const closeWithFeedback = async (message, evidence) => {
    const clip = await displayControls();
    if (hasAudioSettings) {
      // The mobile card now includes two audio rows, placing wrapped display
      // feedback below the previous observation.
      const canvas = await gameCanvasClip(page);
      const extra = Math.ceil(0.2 * 256 * Math.min(canvas.width, canvas.height) / 360);
      clip.height = Math.min(canvas.y + canvas.height - clip.y, clip.height + extra);
    }
    const controls = await scan(visual, [message, 'Fechar'], clip,
      { fullFrame: true, onMatch: png => info.attach(evidence, { body: png, contentType: 'image/png' }) });
    await tapOrClick(page, isMobile, controls('Fechar'));
  };
  const playFromHome = async () => {
    await press(page, true, visual, villageLabel, neighborhoodClip(page));
    await press(page, true, visual, 'Casa', stageHeaderClip(page, 90));
    await scan(visual, [villageLabel], neighborhoodClip(page));
  };
  await openSettings();
  await press(page, isMobile, visual, 'Tela cheia', await displayControls());
  await closeWithFeedback('não permitiu', 'fullscreen-rejected');
  expect(await page.evaluate(() => window.activationAtRequest)).toBe(true);
  expect(await fullscreen(page)).toBe(false);
  if (isMobile) await playFromHome();
  else await scan(visual, ['Continuar']);

  await page.evaluate(() => sessionStorage.setItem('cozy-test-unsupported', '1'));
  if (isMobile) await page.setViewportSize({ width: 740, height: 320 });
  await page.reload();
  if (isMobile) {
    await expect(page.locator('#status')).toHaveCount(0, { timeout: 20_000 });
    await resumePortrait(page, { width: 320, height: 740 });
  }
  await openSettings();
  await closeWithFeedback('indisponível', 'fullscreen-unsupported');
  expect(await fullscreen(page)).toBe(false);
  if (isMobile) await playFromHome();
  else {
    await press(page, false, visual, 'Continuar');
    await scan(visual, [villageLabel], neighborhoodClip(page));
  }
  expect(JSON.parse(await readSaveSlot(page))).toEqual(startingSave);
  expect(errors).toEqual([]);
});

async function expectCanvas(page, expected) {
  const [left, top, w, h] = expected;
  const box = gameArea({ width: w, height: h });
  expected = [left + box.x, top, box.width, box.height];
  await expect.poll(() => page.locator('canvas').evaluate(canvas => {
    const r = canvas.getBoundingClientRect();
    return [r.x, r.y, r.width, r.height, canvas.width, canvas.height];
  })).toEqual(await page.evaluate(([x, y, width, height]) => [
    x, y, width, height, Math.floor(width * devicePixelRatio), Math.floor(height * devicePixelRatio),
  ], expected));
}

async function atEachViewport(page, visual, check, orderedSizes) {
  for (const [width, height] of orderedSizes) {
    const presentation = !portrait ? '' : width > height
      ? ' (block landscape input, resume in portrait)' : ' (portrait)';
    await visual.step(width + ' × ' + height + presentation, async () => {
      await page.setViewportSize({ width, height });
      await expectCanvas(page, [0, 0, width, height]);
      if (portrait && width > height) {
        await resumePortrait(page, { width: height, height: width });
        await expectCanvas(page, [0, 0, height, width]);
      }
      await check();
    });
  }
}

async function expectMatrixState(page, errors) {
  expect(JSON.parse(await readSaveSlot(page))).toEqual(startingSave);
  expect(errors).toEqual([]);
}

async function openNeighborhood(page, visual) {
  const errors = await openSavedHome(page, true, visual);
  await press(page, true, visual, villageLabel, neighborhoodClip(page));
  return errors;
}

async function openIntroduction(page, visual, encounter) {
  const errors = await openNeighborhood(page, visual);
  const root = await scanHub(page, visual, [encounter]);
  await tapOrClick(page, true, root(encounter));
  return errors;
}

function activityPlayClip(page) {
  if (hasDialogue) return () => dialogueActionClip(page);
  const clip = stageHeaderClip(page, 260);
  // Read the centered action without OCR interference from the heading and body.
  return {
    x: clip.x + Math.floor(clip.width * 0.18), y: clip.y + Math.floor(clip.height * 0.35),
    width: Math.floor(clip.width * 0.64), height: Math.ceil(clip.height * 0.65),
  };
}

test('main menu exposes its essential controls ' + matrix, async ({ page, visual, isMobile }) => {
  test.skip(!isMobile, 'The responsive matrix uses the touch project for all six CSS sizes');
  const errors = await load(page, startingSave);
  const menuLabels = ['Novo jogo', 'Continuar', 'Configurações'];
  let menu;
  await atEachViewport(page, visual, async () => {
    menu = await menuControls(page, visual, menuLabels);
  }, sizes);
  await tapOrClick(page, true, menu('Configurações'));
  await scan(visual, ['Tela cheia', 'Fechar'], await settingsPanelClip(page));
  await expectMatrixState(page, errors);
});

for (const group of groups) {
  test('Settings exposes its essential controls at ' + group.name, async ({ page, visual, isMobile }) => {
    test.skip(!isMobile, 'The responsive matrix uses the touch project for all six CSS sizes');
    const errors = await load(page, startingSave);
    const menu = await menuControls(page, visual, ['Configurações']);
    await tapOrClick(page, true, menu('Configurações'));

    let settings;
    await atEachViewport(page, visual, async () => {
      settings = await scan(visual, ['Tela cheia', 'Fechar'], await settingsPanelClip(page));
    }, group.sizes);
    if (group.navigate) {
      await tapOrClick(page, true, settings('Fechar'));
      await continueSavedGame(page, visual);
      await scan(visual, [villageLabel], neighborhoodClip(page));
    }
    await expectMatrixState(page, errors);
  });

  test('Home exposes its essential controls at ' + group.name, async ({ page, visual, isMobile }) => {
    test.skip(!isMobile, 'The responsive matrix uses the touch project for all six CSS sizes');
    const errors = await openSavedHome(page, true, visual);
    const labels = melHome ? ['Ver sala', 'Guardados', villageLabel] : homeDock ? ['Ver sala', 'Decorar', villageLabel] : ['Ver sala', 'Inventário', villageLabel, 'Ajustes'];
    let hud;
    await atEachViewport(page, visual, async () => {
      hud = await visual.labels(labels, [], 'por', homeLabelOptions(page, labels));
      if (melHome || homeDock) await settingsIcon(page, visual);
    }, group.sizes);
    if (group.navigate) {
      await tapOrClick(page, true, hud(villageLabel));
      await scanHub(page, visual, ['Casa', 'espetáculo', 'do lago']);
    }
    await expectMatrixState(page, errors);
  });
}

test('Neighborhood exposes its essential controls ' + matrix, async ({ page, visual, isMobile }) => {
  test.skip(!isMobile, 'The responsive matrix uses the touch project for all six CSS sizes');
  const errors = await openNeighborhood(page, visual);
  let neighborhood;
  await atEachViewport(page, visual, async () => {
    neighborhood = await scanHub(page, visual, ['Casa', 'espetáculo', 'do lago']);
  }, sizes);
  await tapOrClick(page, true, neighborhood('Casa'));
  await scan(visual, [villageLabel], neighborhoodClip(page));
  await expectMatrixState(page, errors);
});

for (const { name, encounter, colors } of [
  { name: 'poster puzzle', encounter: 'espetáculo', colors: hasPuzzleArt ? puzzleColors : [puzzleBoardColors[0]] },
  { name: 'hidden-object search', encounter: 'do lago', colors: searchColors },
]) {
  test(name + ' introduction exposes Play ' + matrix, async ({ page, visual, isMobile }) => {
    test.skip(!isMobile, 'The responsive matrix uses the touch project for all six CSS sizes');
    const errors = await openIntroduction(page, visual, encounter);
    // The final setup line exposes the existing Play action at every viewport.
    await advanceSetup(page, visual, true);
    let introduction;
    await atEachViewport(page, visual, async () => {
      introduction = await scan(visual, ['Jogar'], activityPlayClip(page));
    }, sizes);
    await tapOrClick(page, true, introduction('Jogar'));
    await visual.bounds('Confirm the activity board is visible', colors);
    await expectMatrixState(page, errors);
  });

  test(name + ' gameplay exposes Back ' + matrix, async ({ page, visual, isMobile }) => {
    test.skip(!isMobile, 'The responsive matrix uses the touch project for all six CSS sizes');
    const errors = await openIntroduction(page, visual, encounter);
    await advanceSetup(page, visual, true);
    await press(page, true, visual, 'Jogar', activityPlayClip(page));
    await visual.bounds('Confirm the activity board is visible', colors);

    let back;
    await atEachViewport(page, visual, async () => {
      back = await scan(visual, ['Voltar'], activityBackClip(page));
    }, sizes);
    await tapOrClick(page, true, back('Voltar'));
    await scanReturnedHub(page, visual, encounter);
    await expectMatrixState(page, errors);
  });
}

test('reset dialog exposes its essential controls ' + matrix, async ({ page, visual, isMobile }) => {
  test.skip(!isMobile, 'The responsive matrix uses the touch project for all six CSS sizes');
  await page.setViewportSize({ width: 390, height: 844 });
  const errors = await load(page, startingSave);
  await press(page, true, visual, 'Novo jogo');
  // Begin with a real resize. A CSS-pixel CDP capture can leave Chromium
  // reporting DPR 1 until device emulation applies the next viewport.
  await atEachViewport(page, visual, () => scan(visual, ['Cancelar', 'Começar novo jogo'], resetDialogClip(page)),
    portrait ? sizes : [sizes[1], sizes[0], ...sizes.slice(2)]);
  await expectMatrixState(page, errors);
});

test('canvas follows browser chrome and safe insets through dialog and activities', async ({
  page, visual, isMobile,
}, info) => {
  test.skip(!isMobile, 'The mobile project emulates viewport change and display insets');
  await page.addInitScript(() => {
    const native = window.visualViewport;
    const override = new EventTarget();
    for (const field of ['offsetLeft', 'offsetTop', 'width', 'height']) {
      Object.defineProperty(override, field, { get: () => window.cozyTestVisible?.[field] ?? native[field] });
    }
    native.addEventListener('resize', () => override.dispatchEvent(new Event('resize')));
    Object.defineProperty(window, 'visualViewport', { get: () => override });
  });
  await page.setViewportSize({ width: 390, height: 844 });
  const errors = await load(page, startingSave);
  const menuRow = (area, primary) => {
    const clip = primaryMenuClip(page, area);
    if (!primary) clip.y += Math.round(58 * Math.min(area.width / 360, area.height / 640));
    return clip;
  };
  await press(page, true, visual, 'Novo jogo', hasSurfaceGrid ? menuRow(playfield(page), false) : undefined);
  await scan(visual, ['Cancelar', 'Começar novo jogo'], resetDialogClip(page));
  await page.setViewportSize({ width: 844, height: 390 });
  await page.evaluate(() => {
    const style = document.documentElement.style;
    style.setProperty('--cozy-safe-left', '44px');
    style.setProperty('--cozy-safe-right', '36px');
    style.setProperty('--cozy-safe-top', '14px');
    style.setProperty('--cozy-safe-bottom', '22px');
    window.cozyTestVisible = { offsetLeft: 10, offsetTop: 5, width: 787, height: 326 };
    window.visualViewport.dispatchEvent(new Event('resize'));
  });
  await expectCanvas(page, [44, 14, 753, 317]);
  if (portrait) {
    // While landscape is blocked, preserve the dialog and all inset edges.
    await expectRotationPrompt(page);
    await page.evaluate(() => {
      window.cozyTestVisible = { offsetLeft: 10, offsetTop: 5, width: 397, height: 680 };
      window.visualViewport.dispatchEvent(new Event('resize'));
    });
    await page.setViewportSize({ width: 436, height: 740 });
    await expect(page.locator("#cozy-rotate")).toBeHidden();
    await expectCanvas(page, [44, 14, 356, 671]);
  }
  const safe = portrait ? { x: 44, y: 14, width: 356, height: 671 } : { x: 44, y: 14, width: 753, height: 317 };
  const controls = await scan(visual, ['Cancelar', 'Começar novo jogo'],
    safe, {
      fullFrame: true, onMatch: png => info.attach(portrait ? 'portrait-safe-area-dialog' : 'landscape-safe-area-dialog', { body: png, contentType: 'image/png' }),
    });
  await tapOrClick(page, true, controls('Cancelar'));
  // Use the actual inset canvas, preserving both button assertions on
  // one frame before continuing the saved game.
  const menu = hasSurfaceGrid
    ? await scan(visual, ['Novo jogo', 'Continuar'], safe, { textLines: {
      'Novo jogo': menuRow({ ...safe, x: 0, y: 0 }, false),
      Continuar: menuRow({ ...safe, x: 0, y: 0 }, true),
    } })
    : await menuControls(page, visual, ['Novo jogo', 'Continuar']);
  await tapOrClick(page, true, menu('Continuar'));

  // Read the text just inside the first button without its location pin.
  // Coordinates are relative to the already verified safe area.
  const safeHud = melHome ? neighborhoodClip(page, safe) : homeDock ? dockClip(page, safe) : portrait ? { x: safe.x + 24, y: safe.y + 15, width: 76, height: 34 } : hasAzulejo ? { x: 44, y: 20, width: 753, height: 45 }
    : hasHomePresentation ? { x: 506, y: 20, width: 82, height: 42 }
      : { x: 48, y: 20, width: 92, height: 42 };
  await press(page, true, visual, villageLabel, safeHud);
  const davi = await scanHub(page, visual, ['espetáculo'], safe);
  await tapOrClick(page, true, davi('espetáculo'));
  // Wait for the actual primary action after the typewriter reveal.
  // Check its interactive cursor as well as the visible label.
  const startActivity = async () => {
    await advanceSetup(page, visual, true);
    const play = await visual.labels(['Jogar'], ['Jogar'], 'por', { clip: activityPlayClip(page) });
    await tapOrClick(page, true, play('Jogar'));
  };
  await startActivity();
  const safePuzzle = await visual.bounds('Both puzzle boards fit inside the safe area', puzzleColors, {
    matchesFrame: boxes => boxes.every(box => box.left >= 44 && box.top >= 14
      && box.left + box.width <= safe.x + safe.width && box.top + box.height <= safe.y + safe.height),
  });
  await info.attach(portrait ? 'portrait-safe-area-puzzle' : 'landscape-safe-area-puzzle', { body: safePuzzle.png, contentType: 'image/png' });

  await page.evaluate(() => {
    for (const edge of ['left', 'right', 'top', 'bottom']) {
      document.documentElement.style.removeProperty('--cozy-safe-' + edge);
    }
    delete window.cozyTestVisible;
  });
  await page.setViewportSize({ width: 390, height: 844 });
  await expectCanvas(page, [0, 0, 390, 844]);
  await visual.bounds('The same puzzle reflows in portrait', puzzleColors, {
    matchesFrame: ([board, tray]) => board.top + board.height < tray.top,
  });
  await press(page, true, visual, 'Voltar', activityBackClip(page));
  const natalina = await scanHub(page, visual, ['criatura']);
  await tapOrClick(page, true, natalina('criatura'));
  await startActivity();
  const searchPortrait = await visual.bounds('The search scene fits in portrait', searchColors, {
    matchesFrame: boxes => boxes.every(box => box.left >= 0 && box.top >= 0
      && box.left + box.width <= 390 && box.top + box.height <= 844),
  });
  await info.attach('portrait-search', { body: searchPortrait.png, contentType: 'image/png' });
  expect(JSON.parse(await readSaveSlot(page))).toEqual(startingSave);
  expect(errors).toEqual([]);
});
