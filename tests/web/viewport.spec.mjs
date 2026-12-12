import { existsSync } from 'node:fs';
import { expect, test as base } from '@playwright/test';
import { canvasLabels, decorationHudClip, homeLabelOptions, settingsPanelClip, tapOrClick } from './canvas-input.mjs';
import { withCanvasFrames } from './canvas-frames.mjs';
import { readSaveSlot, seedSaveSlots, starterItems } from './ch02-storage.mjs';

const test = base.extend({ visual: withCanvasFrames });
const available = existsSync(new URL('../../scripts/services/web_viewport.js', import.meta.url));
// Finish on the compact landscape viewport so the navigation check also exercises small controls.
const sizes = [[320, 568], [390, 844], [844, 390], [768, 1024], [1366, 768], [740, 320]];
const startingSave = { schema_version: 1, revision: 3, owned_item_ids: starterItems,
  completed_activity_ids: [], placements: [] };

test.skip(!available || Boolean(process.env.HOSTING_URL),
  'CH-01A display tests require the local Web export with the viewport bridge');

function scan(page, labels, clip, options = {}) {
  return canvasLabels(page, labels, [], 'por', { clip, ...options });
}

async function press(page, isMobile, capture, label, clip) {
  const labelAt = (await scan(page, [label], clip, { capture }))(label);
  await tapOrClick(page, isMobile, labelAt);
}

async function menuControls(page, labels, options) {
  const clip = await settingsPanelClip(page);
  const { width, height } = page.viewportSize();
  const menuHeight = Math.min(height, Math.ceil(340 * Math.min(width, height) / 360));
  return scan(page, labels, { ...clip, y: Math.floor((height - menuHeight) / 2), height: menuHeight }, options);
}

async function continueSavedGame(page, capture) {
  const menu = await menuControls(page, ['Continuar'], { capture });
  await tapOrClick(page, true, menu('Continuar'));
}

function stageHeaderClip(page, depth) {
  const { width, height } = page.viewportSize();
  const scale = Math.min(width, height) / 360;
  const stageWidth = Math.min(width, Math.ceil(660 * scale));
  const y = Math.max(0, Math.floor((height - 736 * scale) / 2));
  return { x: Math.floor((width - stageWidth) / 2), y,
    width: stageWidth, height: Math.min(height - y, Math.ceil(depth * scale)) };
}

function activityBackClip(page) {
  const { width, height } = page.viewportSize();
  const scale = Math.min(width, height) / 360;
  const stage = stageHeaderClip(page, 90);
  return { x: stage.x + Math.round(20 * scale), y: stage.y + Math.round(19 * scale),
    width: Math.ceil(70 * scale), height: Math.ceil(34 * scale) };
}

function resetDialogClip(page) {
  const { width, height } = page.viewportSize();
  const scale = Math.min(width, height) / 360;
  const scanWidth = Math.min(width, Math.ceil(350 * scale));
  return { x: Math.floor((width - scanWidth) / 2), y: Math.floor(height / 2 + 22 * scale),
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
  const info = await (await page.request.get('/build-info.json')).json();
  await page.goto('/');
  await page.waitForURL('**/' + info.entrypoint);
  return errors;
}

const fullscreen = page => page.evaluate(() => document.fullscreenElement === document.documentElement);

async function openSavedHome(page, isMobile, capture) {
  const errors = await load(page, startingSave);
  const menu = await menuControls(page, ['Continuar'], { capture });
  await tapOrClick(page, isMobile, menu('Continuar'));
  return errors;
}

async function openHomeSettings(page, isMobile, capture) {
  const hud = await scan(page, ['Ajustes'], decorationHudClip(page), { capture });
  await tapOrClick(page, isMobile, hud('Ajustes'));
}

function fullscreenSettings(page, labels, capture, onMatch) {
  return scan(page, labels, () => settingsPanelClip(page), { exact: true, capture, onMatch });
}

async function gameCanvasClip(page) {
  // Headless Chromium can change the effective viewport when entering fullscreen.
  const { x, y, width, height } = await page.locator('canvas').boundingBox();
  return { x: Math.round(x), y: Math.round(y), width: Math.round(width), height: Math.round(height) };
}

test('Settings toggles browser fullscreen and reflects both states', async ({ page, visual, isMobile }, info) => {
  const errors = await openSavedHome(page, isMobile, visual.capture);
  await openHomeSettings(page, isMobile, visual.capture);
  const entry = await fullscreenSettings(page, ['Tela cheia'], visual.capture);
  await tapOrClick(page, isMobile, entry('Tela cheia'));
  await expect.poll(() => fullscreen(page)).toBe(true);

  const exit = await fullscreenSettings(page, ['Sair da tela cheia', 'Fechar'], visual.capture,
    png => info.attach('settings-fullscreen', { body: png, contentType: 'image/png' }));
  await tapOrClick(page, isMobile, exit('Sair da tela cheia'));
  await expect.poll(() => fullscreen(page)).toBe(false);
  const windowed = await fullscreenSettings(page, ['Tela cheia', 'Fechar'], visual.capture);

  // Verify the same Settings control supports reentry and can close while fullscreen.
  await tapOrClick(page, isMobile, windowed('Tela cheia'));
  await expect.poll(() => fullscreen(page)).toBe(true);
  const reopened = await fullscreenSettings(page, ['Fechar'], visual.capture);
  await tapOrClick(page, isMobile, reopened('Fechar'));
  await visual.bounds('Find the inventory sofa after closing Settings in fullscreen', ['b66664'], {
    clip: () => gameCanvasClip(page),
  });
  expect(await fullscreen(page)).toBe(true);
  expect(JSON.parse(await readSaveSlot(page))).toEqual(startingSave);
  expect(errors).toEqual([]);
});

test('Browser exits fullscreen during a drag and cancels placement', async ({ page, visual, isMobile }, info) => {
  const errors = await openSavedHome(page, isMobile, visual.capture);
  const client = await visual.session();
  // Establish browser fullscreen directly. The Settings scenario verifies the user-facing controls.
  const result = await client.send('Runtime.evaluate', {
    expression: 'document.documentElement.requestFullscreen()', awaitPromise: true, userGesture: true,
  });
  expect(result.exceptionDetails).toBeUndefined();
  await expect.poll(() => fullscreen(page)).toBe(true);

  const { matches: [sofa], clip } = await visual.bounds('Find the sofa grip in fullscreen', ['b66664'], {
    clip: () => gameCanvasClip(page),
  });
  const from = { x: Math.round(clip.x + sofa.left + sofa.width / 2),
    y: Math.round(clip.y + sofa.top + sofa.height / 2) };
  const side = Math.min(clip.width, clip.height);
  const to = { x: Math.round(clip.x + clip.width / 2),
    y: Math.round(clip.y + (clip.height - side) / 2 + side * 0.86) };
  if (isMobile) {
    await client.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [from] });
    await client.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [to] });
  } else {
    await page.mouse.move(from.x, from.y);
    await page.mouse.down();
    await page.mouse.move(to.x, to.y, { steps: 3 });
  }
  const active = await visual.bounds('Confirm the valid placement preview while holding the pointer', ['3c6448'], {
    clip: () => gameCanvasClip(page),
  });
  await info.attach('fullscreen-active-drag', { body: active.png, contentType: 'image/png' });

  await page.evaluate(() => document.exitFullscreen());
  await expect.poll(() => fullscreen(page)).toBe(false);
  const cancelled = await visual.bounds('Find the inventory sofa with no placement preview after exit', ['b66664'], {
    absent: ['3c6448'],
  });
  await info.attach('fullscreen-cancelled-drag', { body: cancelled.png, contentType: 'image/png' });
  if (isMobile) await client.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
  else await page.mouse.up();

  await openHomeSettings(page, isMobile, visual.capture);
  await fullscreenSettings(page, ['Tela cheia', 'Fechar'], visual.capture);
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
      await continueSavedGame(page, visual.capture);
      await press(page, true, visual.capture, 'Ajustes', decorationHudClip(page));
    } else {
      await press(page, false, visual.capture, 'Configurações');
    }
  };
  const closeWithFeedback = async (message, evidence) => {
    const controls = await scan(page, [message, 'Fechar'], await settingsPanelClip(page),
      { capture: visual.capture, onMatch: png => info.attach(evidence, { body: png, contentType: 'image/png' }) });
    await tapOrClick(page, isMobile, controls('Fechar'));
  };
  const playFromHome = async () => {
    await press(page, true, visual.capture, 'Vizinhança', decorationHudClip(page));
    await press(page, true, visual.capture, 'Casa', stageHeaderClip(page, 90));
    await scan(page, ['Vizinhança'], decorationHudClip(page), { capture: visual.capture });
  };
  await openSettings();
  await press(page, isMobile, visual.capture, 'Tela cheia', await settingsPanelClip(page));
  await closeWithFeedback('não permitiu', 'fullscreen-rejected');
  expect(await page.evaluate(() => window.activationAtRequest)).toBe(true);
  expect(await fullscreen(page)).toBe(false);
  if (isMobile) await playFromHome();
  else await scan(page, ['Continuar'], undefined, { capture: visual.capture });

  await page.evaluate(() => sessionStorage.setItem('cozy-test-unsupported', '1'));
  if (isMobile) await page.setViewportSize({ width: 740, height: 320 });
  await page.reload();
  await openSettings();
  await closeWithFeedback('indisponível', 'fullscreen-unsupported');
  expect(await fullscreen(page)).toBe(false);
  if (isMobile) await playFromHome();
  else {
    await press(page, false, visual.capture, 'Continuar');
    await scan(page, ['Vizinhança'], decorationHudClip(page), { capture: visual.capture });
  }
  expect(JSON.parse(await readSaveSlot(page))).toEqual(startingSave);
  expect(errors).toEqual([]);
});

async function expectCanvas(page, expected) {
  await expect.poll(() => page.locator('canvas').evaluate(canvas => {
    const r = canvas.getBoundingClientRect();
    return [r.x, r.y, r.width, r.height, canvas.width, canvas.height];
  })).toEqual(await page.evaluate(([x, y, width, height]) => [
    x, y, width, height, Math.floor(width * devicePixelRatio), Math.floor(height * devicePixelRatio),
  ], expected));
}

async function atEachViewport(page, visual, check) {
  for (const [width, height] of sizes) {
    await visual.step(width + ' × ' + height, async () => {
      await page.setViewportSize({ width, height });
      await expectCanvas(page, [0, 0, width, height]);
      await check();
    });
  }
}

async function expectMatrixState(page, errors) {
  expect(JSON.parse(await readSaveSlot(page))).toEqual(startingSave);
  expect(errors).toEqual([]);
}

async function openNeighborhood(page, capture) {
  const errors = await openSavedHome(page, true, capture);
  await press(page, true, capture, 'Vizinhança', decorationHudClip(page));
  return errors;
}

async function openIntroduction(page, capture, encounter) {
  const errors = await openNeighborhood(page, capture);
  await press(page, true, capture, encounter, stageHeaderClip(page, 320));
  return errors;
}

function activityPlayClip(page) {
  const clip = stageHeaderClip(page, 260);
  // Read the centered action without OCR interference from the heading and body.
  return {
    x: clip.x + Math.floor(clip.width * 0.18), y: clip.y + Math.floor(clip.height * 0.35),
    width: Math.floor(clip.width * 0.64), height: Math.ceil(clip.height * 0.65),
  };
}

test('main menu exposes its essential controls at all six viewports', async ({ page, visual, isMobile }) => {
  test.skip(!isMobile, 'The responsive matrix uses the touch project for all six CSS sizes');
  const errors = await load(page, startingSave);
  const capture = { capture: visual.capture };
  const menuLabels = ['Novo jogo', 'Continuar', 'Configurações'];
  let menu;
  await atEachViewport(page, visual, async () => { menu = await menuControls(page, menuLabels, capture); });
  await tapOrClick(page, true, menu('Configurações'));
  await scan(page, ['Tela cheia', 'Fechar'], await settingsPanelClip(page), capture);
  await expectMatrixState(page, errors);
});

test('Settings exposes its essential controls at all six viewports', async ({ page, visual, isMobile }) => {
  test.skip(!isMobile, 'The responsive matrix uses the touch project for all six CSS sizes');
  const errors = await load(page, startingSave);
  const capture = { capture: visual.capture };
  const menu = await menuControls(page, ['Configurações'], capture);
  await tapOrClick(page, true, menu('Configurações'));

  let settings;
  await atEachViewport(page, visual, async () => {
    settings = await scan(page, ['Tela cheia', 'Fechar'], await settingsPanelClip(page), capture);
  });
  await tapOrClick(page, true, settings('Fechar'));
  await continueSavedGame(page, visual.capture);
  await scan(page, ['Vizinhança'], decorationHudClip(page), capture);
  await expectMatrixState(page, errors);
});

test('Home exposes its essential controls at all six viewports', async ({ page, visual, isMobile }) => {
  test.skip(!isMobile, 'The responsive matrix uses the touch project for all six CSS sizes');
  const errors = await openSavedHome(page, true, visual.capture);
  const capture = { capture: visual.capture };
  const labels = ['Ver sala', 'Inventário', 'Vizinhança', 'Ajustes'];
  let hud;
  await atEachViewport(page, visual, async () => {
    hud = await canvasLabels(page, labels, [], 'por', { ...homeLabelOptions(page, labels), ...capture });
  });
  await tapOrClick(page, true, hud('Vizinhança'));
  await scan(page, ['Casa', 'espetáculo', 'do lago'], stageHeaderClip(page, 320), capture);
  await expectMatrixState(page, errors);
});

test('Neighborhood exposes its essential controls at all six viewports', async ({ page, visual, isMobile }) => {
  test.skip(!isMobile, 'The responsive matrix uses the touch project for all six CSS sizes');
  const errors = await openNeighborhood(page, visual.capture);
  const capture = { capture: visual.capture };
  let neighborhood;
  await atEachViewport(page, visual, async () => {
    neighborhood = await scan(page, ['Casa', 'espetáculo', 'do lago'], stageHeaderClip(page, 320), capture);
  });
  await tapOrClick(page, true, neighborhood('Casa'));
  await scan(page, ['Vizinhança'], decorationHudClip(page), capture);
  await expectMatrixState(page, errors);
});

for (const { name, encounter, boardColor } of [
  { name: 'poster puzzle', encounter: 'espetáculo', boardColor: '70515e' },
  { name: 'hidden-object search', encounter: 'do lago', boardColor: '69483c' },
]) {
  test(name + ' introduction exposes Play at all six viewports', async ({ page, visual, isMobile }) => {
    test.skip(!isMobile, 'The responsive matrix uses the touch project for all six CSS sizes');
    const errors = await openIntroduction(page, visual.capture, encounter);
    const capture = { capture: visual.capture };

    let introduction;
    await atEachViewport(page, visual, async () => {
      introduction = await scan(page, ['Jogar'], activityPlayClip(page), capture);
    });
    await tapOrClick(page, true, introduction('Jogar'));
    await visual.bounds('Confirm the activity board is visible', [boardColor]);
    await expectMatrixState(page, errors);
  });

  test(name + ' gameplay exposes Back at all six viewports', async ({ page, visual, isMobile }) => {
    test.skip(!isMobile, 'The responsive matrix uses the touch project for all six CSS sizes');
    const errors = await openIntroduction(page, visual.capture, encounter);
    const capture = { capture: visual.capture };
    await press(page, true, visual.capture, 'Jogar', activityPlayClip(page));
    await visual.bounds('Confirm the activity board is visible', [boardColor]);

    let back;
    await atEachViewport(page, visual, async () => {
      back = await scan(page, ['Voltar'], activityBackClip(page), capture);
    });
    await tapOrClick(page, true, back('Voltar'));
    await scan(page, ['Casa', encounter], stageHeaderClip(page, 320), capture);
    await expectMatrixState(page, errors);
  });
}

test('canvas follows six CSS viewports, browser chrome and safe insets with reset dialog open', async ({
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
  const capture = { capture: visual.capture };
  await press(page, true, visual.capture, 'Novo jogo');
  await scan(page, ['Cancelar', 'Começar novo jogo'], resetDialogClip(page), capture);
  await atEachViewport(page, visual, () => scan(page, ['Cancelar', 'Começar novo jogo'], resetDialogClip(page), capture));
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
  const controls = await scan(page, ['Cancelar', 'Começar novo jogo'],
    { x: 44, y: 14, width: 753, height: 317 }, capture);
  await info.attach('landscape-safe-area-dialog', { body: await visual.capture(), contentType: 'image/png' });
  await tapOrClick(page, true, controls('Cancelar'));
  const menu = await menuControls(page, ['Novo jogo', 'Continuar'], capture);
  await tapOrClick(page, true, menu('Continuar'));

  const safeHud = { x: 48, y: 20, width: 92, height: 42 };
  await press(page, true, visual.capture, 'Vizinhança', safeHud);
  await press(page, true, visual.capture, 'espetáculo');
  await press(page, true, visual.capture, 'Jogar');
  const landscape = await visual.bounds('Both puzzle boards fit inside the safe area', ['70515e', '765246'], {
    matchesFrame: boxes => boxes.every(box => box.left >= 44 && box.top >= 14
      && box.left + box.width <= 797 && box.top + box.height <= 331),
  });
  await info.attach('landscape-safe-area-puzzle', { body: landscape.png, contentType: 'image/png' });

  await page.evaluate(() => {
    for (const edge of ['left', 'right', 'top', 'bottom']) {
      document.documentElement.style.removeProperty('--cozy-safe-' + edge);
    }
    delete window.cozyTestVisible;
  });
  await page.setViewportSize({ width: 390, height: 844 });
  await expectCanvas(page, [0, 0, 390, 844]);
  await visual.bounds('The same puzzle reflows in portrait', ['70515e', '765246'], {
    matchesFrame: ([board, tray]) => board.top + board.height < tray.top,
  });
  await press(page, true, visual.capture, 'Voltar', { x: 0, y: 0, width: 130, height: 95 });
  await press(page, true, visual.capture, 'criatura');
  await press(page, true, visual.capture, 'Jogar');
  const portrait = await visual.bounds('The search scene fits in portrait', ['69483c'], {
    matchesFrame: ([box]) => box.left >= 0 && box.top >= 0 && box.left + box.width <= 390 && box.top + box.height <= 844,
  });
  await info.attach('portrait-search', { body: portrait.png, contentType: 'image/png' });
  expect(JSON.parse(await readSaveSlot(page))).toEqual(startingSave);
  expect(errors).toEqual([]);
});
