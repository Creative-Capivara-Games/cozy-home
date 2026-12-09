import { existsSync } from 'node:fs';
import { expect, test as base } from '@playwright/test';
import { canvasLabels, decorationHudClip, homeLabelOptions, settingsPanelClip, tapOrClick } from './canvas-input.mjs';
import { withCanvasFrames } from './canvas-frames.mjs';
import { screenshotColorBounds } from './screenshot-bounds.mjs';
import { readSaveSlot, seedSaveSlots, starterItems } from './ch02-storage.mjs';

const test = base.extend({ visual: withCanvasFrames });
const available = existsSync(new URL('../../scripts/services/web_viewport.js', import.meta.url));
const sizes = [[320, 568], [390, 844], [844, 390], [740, 320], [768, 1024], [1366, 768]];
const startingSave = { schema_version: 1, revision: 3, owned_item_ids: starterItems,
  completed_activity_ids: [], placements: [] };

test.skip(!available || Boolean(process.env.HOSTING_URL),
  'CH-01A display tests require the local Web export with the viewport bridge');

function scan(page, labels, clip, options = {}) {
  return canvasLabels(page, labels, [], 'por', { clip, ...options });
}

async function press(page, isMobile, label, clip) {
  const labelAt = (await scan(page, [label], clip))(label);
  await tapOrClick(page, isMobile, labelAt);
}

async function menuControls(page, labels, options) {
  const clip = await settingsPanelClip(page);
  const { width, height } = page.viewportSize();
  const menuHeight = Math.min(height, Math.ceil(340 * Math.min(width, height) / 360));
  return scan(page, labels, { ...clip, y: Math.floor((height - menuHeight) / 2), height: menuHeight }, options);
}

async function continueSavedGame(page) {
  const menu = await menuControls(page, ['Continuar']);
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

const screenshot = page => page.screenshot({ scale: 'css' });

async function renderedColors(page, colors, matchesFrame = () => true, absent = []) {
  let frame;
  await expect.poll(async () => {
    const png = await screenshot(page);
    const matches = screenshotColorBounds(png, [...colors, ...absent]);
    frame = { png, matches };
    return matches.slice(0, colors.length).every(box => box.count > 20)
      && matches.slice(colors.length).every(box => box.count === 0)
      && matchesFrame(matches);
  }, { message: 'Expected visible areas: ' + colors.join(', ') }).toBe(true);
  return frame;
}

const fullscreen = page => page.evaluate(() => document.fullscreenElement === document.documentElement);

test('Settings enters, exits and reflects a browser exit during an active drag', async ({
  page, visual, isMobile,
}, info) => {
  const errors = await load(page, startingSave);
  const windowed = { capture: visual.capture };
  // A fullscreen event can precede the final canvas layout. Resolve the crop
  // for each rendered probe so pixel coordinates always follow that layout.
  const settings = (labels, options) =>
    scan(page, labels, () => settingsPanelClip(page), { exact: true, ...options });
  const openSettings = async () => {
    const hud = await scan(page, ['Ajustes'], decorationHudClip(page), windowed);
    await tapOrClick(page, isMobile, hud('Ajustes'));
  };

  await visual.step('Enter and exit fullscreen with the Settings button', async () => {
    const menu = await menuControls(page, ['Continuar'], windowed);
    await tapOrClick(page, isMobile, menu('Continuar'));
    await openSettings();
    const entry = await settings(['Tela cheia'], windowed);
    await tapOrClick(page, isMobile, entry('Tela cheia'));
    await expect.poll(() => fullscreen(page)).toBe(true);
    // Reuse the rendered confirmation as evidence and as the target for the next tap.
    const controls = await settings(['Sair da tela cheia', 'Fechar'], {
      onMatch: png => info.attach('settings-fullscreen', { body: png, contentType: 'image/png' }),
    });
    await tapOrClick(page, isMobile, controls('Sair da tela cheia'));
    await expect.poll(() => fullscreen(page)).toBe(false);
  });

  let client;
  await visual.step('Reenter fullscreen and verify the active placement preview', async () => {
    const entry = await settings(['Tela cheia'], windowed);
    await tapOrClick(page, isMobile, entry('Tela cheia'));
    await expect.poll(() => fullscreen(page)).toBe(true);
    const controls = await settings(['Fechar']);
    await tapOrClick(page, isMobile, controls('Fechar'));

    const { matches: [sofa] } = await renderedColors(page, ['b66664']);
    const from = { x: Math.round(sofa.left + sofa.width / 2), y: Math.round(sofa.top + sofa.height / 2) };
    const bounds = await page.locator('canvas').boundingBox();
    const side = Math.min(bounds.width, bounds.height);
    const to = { x: Math.round(bounds.x + bounds.width / 2),
      y: Math.round(bounds.y + (bounds.height - side) / 2 + side * 0.86) };
    if (isMobile) {
      client = await visual.session();
      await client.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [from] });
      await client.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [to] });
    } else {
      await page.mouse.move(from.x, from.y);
      await page.mouse.down();
      await page.mouse.move(to.x, to.y, { steps: 3 });
    }
    const active = await renderedColors(page, ['3c6448']);
    await info.attach('fullscreen-active-drag', { body: active.png, contentType: 'image/png' });
  });

  await visual.step('Browser exits fullscreen, cancels the drag and updates Settings', async () => {
    await page.evaluate(() => document.exitFullscreen());
    await expect.poll(() => fullscreen(page)).toBe(false);
    const cancelled = await visual.bounds('Find the inventory sofa without the placement preview', ['b66664'], {
      absent: ['3c6448'],
    });
    await info.attach('fullscreen-cancelled-drag', { body: cancelled.png, contentType: 'image/png' });
    if (isMobile) await client.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
    else await page.mouse.up();
    await openSettings();
    await settings(['Tela cheia', 'Fechar'], windowed);
    expect(JSON.parse(await readSaveSlot(page))).toEqual(startingSave);
    expect(errors).toEqual([]);
  });
});

test('unsupported and rejected fullscreen leave Settings and Continue usable', async ({ page, isMobile }, info) => {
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
      await continueSavedGame(page);
      await press(page, true, 'Ajustes', decorationHudClip(page));
    } else {
      await press(page, false, 'Configurações');
    }
  };
  const closeWithFeedback = async (message, evidence) => {
    const controls = await scan(page, [message, 'Fechar'], await settingsPanelClip(page),
      { onMatch: png => info.attach(evidence, { body: png, contentType: 'image/png' }) });
    await tapOrClick(page, isMobile, controls('Fechar'));
  };
  const playFromHome = async () => {
    await press(page, true, 'Vizinhança', decorationHudClip(page));
    await press(page, true, 'Casa', stageHeaderClip(page, 90));
    await scan(page, ['Vizinhança'], decorationHudClip(page));
  };
  await openSettings();
  await press(page, isMobile, 'Tela cheia', await settingsPanelClip(page));
  await closeWithFeedback('não permitiu', 'fullscreen-rejected');
  expect(await page.evaluate(() => window.activationAtRequest)).toBe(true);
  expect(await fullscreen(page)).toBe(false);
  if (isMobile) await playFromHome();
  else await scan(page, ['Continuar']);

  await page.evaluate(() => sessionStorage.setItem('cozy-test-unsupported', '1'));
  if (isMobile) await page.setViewportSize({ width: 740, height: 320 });
  await page.reload();
  await openSettings();
  await closeWithFeedback('indisponível', 'fullscreen-unsupported');
  expect(await fullscreen(page)).toBe(false);
  if (isMobile) await playFromHome();
  else {
    await press(page, false, 'Continuar');
    await scan(page, ['Vizinhança'], decorationHudClip(page));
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

async function atEachViewport(page, check) {
  for (const [width, height] of sizes) {
    await test.step(width + ' × ' + height, async () => {
      await page.setViewportSize({ width, height });
      await expectCanvas(page, [0, 0, width, height]);
      await check();
    });
  }
}

test('main menu and Settings expose their essential controls at all six viewports', async ({ page, visual, isMobile }) => {
  test.skip(!isMobile, 'The responsive matrix uses the touch project for all six CSS sizes');
  const errors = await load(page, startingSave);
  const capture = { capture: visual.capture };
  const menuLabels = ['Novo jogo', 'Continuar', 'Configurações'];
  let menu;
  await atEachViewport(page, async () => { menu = await menuControls(page, menuLabels, capture); });
  await tapOrClick(page, true, menu('Configurações'));

  let settings;
  await atEachViewport(page, async () => {
    settings = await scan(page, ['Tela cheia', 'Fechar'], await settingsPanelClip(page), capture);
  });
  await tapOrClick(page, true, settings('Fechar'));
  await continueSavedGame(page);
  await scan(page, ['Vizinhança'], decorationHudClip(page));
  expect(JSON.parse(await readSaveSlot(page))).toEqual(startingSave);
  expect(errors).toEqual([]);
});

test('Home and Neighborhood expose their essential controls at all six viewports', async ({ page, visual, isMobile }) => {
  test.skip(!isMobile, 'The responsive matrix uses the touch project for all six CSS sizes');
  const errors = await load(page, startingSave);
  const capture = { capture: visual.capture };
  await continueSavedGame(page);
  const labels = ['Ver sala', 'Inventário', 'Vizinhança', 'Ajustes'];
  let hud;
  await atEachViewport(page, async () => {
    hud = await canvasLabels(page, labels, [], 'por', { ...homeLabelOptions(page, labels), ...capture });
  });
  await tapOrClick(page, true, hud('Vizinhança'));

  let neighborhood;
  await atEachViewport(page, async () => {
    neighborhood = await scan(page, ['Casa', 'espetáculo', 'do lago'], stageHeaderClip(page, 320), capture);
  });
  await tapOrClick(page, true, neighborhood('Casa'));
  await scan(page, ['Vizinhança'], decorationHudClip(page));
  expect(JSON.parse(await readSaveSlot(page))).toEqual(startingSave);
  expect(errors).toEqual([]);
});

for (const { name, encounter, boardColor } of [
  { name: 'poster puzzle', encounter: 'espetáculo', boardColor: '70515e' },
  { name: 'hidden-object search', encounter: 'do lago', boardColor: '69483c' },
]) {
  test(name + ' controls remain visible at all six viewports', async ({ page, visual, isMobile }) => {
    test.skip(!isMobile, 'The responsive matrix uses the touch project for all six CSS sizes');
    const errors = await load(page, startingSave);
    const capture = { capture: visual.capture };
    await continueSavedGame(page);
    await press(page, true, 'Vizinhança', decorationHudClip(page));
    await press(page, true, encounter, stageHeaderClip(page, 320));

    let introduction;
    await atEachViewport(page, async () => {
      const clip = stageHeaderClip(page, 260);
      // Read the centered action without OCR interference from the heading and body.
      const playClip = {
        x: clip.x + Math.floor(clip.width * 0.18), y: clip.y + Math.floor(clip.height * 0.35),
        width: Math.floor(clip.width * 0.64), height: Math.ceil(clip.height * 0.65),
      };
      introduction = await scan(page, ['Jogar'], playClip, capture);
    });
    await tapOrClick(page, true, introduction('Jogar'));
    await renderedColors(page, [boardColor]);

    let back;
    await atEachViewport(page, async () => {
      back = await scan(page, ['Voltar'], activityBackClip(page));
    });
    await tapOrClick(page, true, back('Voltar'));
    await scan(page, ['Casa', encounter], stageHeaderClip(page, 320), capture);
    expect(JSON.parse(await readSaveSlot(page))).toEqual(startingSave);
    expect(errors).toEqual([]);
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
  await press(page, true, 'Novo jogo');
  await scan(page, ['Cancelar', 'Começar novo jogo']);
  await atEachViewport(page, () => scan(page, ['Cancelar', 'Começar novo jogo'], resetDialogClip(page), capture));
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
    { x: 44, y: 14, width: 753, height: 317 });
  await info.attach('landscape-safe-area-dialog', { body: await screenshot(page), contentType: 'image/png' });
  await tapOrClick(page, true, controls('Cancelar'));
  const menu = await scan(page, ['Novo jogo', 'Continuar']);
  await tapOrClick(page, true, menu('Continuar'));

  const safeHud = { x: 48, y: 20, width: 92, height: 42 };
  await press(page, true, 'Vizinhança', safeHud);
  await press(page, true, 'espetáculo');
  await press(page, true, 'Jogar');
  const landscape = await renderedColors(page, ['70515e', '765246'], boxes => boxes.every(box =>
    box.left >= 44 && box.top >= 14 && box.left + box.width <= 797 && box.top + box.height <= 331));
  await info.attach('landscape-safe-area-puzzle', { body: landscape.png, contentType: 'image/png' });

  await page.evaluate(() => {
    for (const edge of ['left', 'right', 'top', 'bottom']) {
      document.documentElement.style.removeProperty('--cozy-safe-' + edge);
    }
    delete window.cozyTestVisible;
  });
  await page.setViewportSize({ width: 390, height: 844 });
  await expectCanvas(page, [0, 0, 390, 844]);
  await renderedColors(page, ['70515e', '765246'], ([board, tray]) => board.top + board.height < tray.top);
  await press(page, true, 'Voltar', { x: 0, y: 0, width: 130, height: 95 });
  await press(page, true, 'criatura');
  await press(page, true, 'Jogar');
  const portrait = await renderedColors(page, ['69483c'], ([box]) =>
    box.left >= 0 && box.top >= 0 && box.left + box.width <= 390 && box.top + box.height <= 844);
  await info.attach('portrait-search', { body: portrait.png, contentType: 'image/png' });
  expect(JSON.parse(await readSaveSlot(page))).toEqual(startingSave);
  expect(errors).toEqual([]);
});
