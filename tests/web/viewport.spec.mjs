import { existsSync } from 'node:fs';
import { expect, test as base } from '@playwright/test';
import { canvasLabels, decorationHudClip, tapOrClick } from './canvas-input.mjs';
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

function scan(page, labels, clip) {
  return canvasLabels(page, labels, [], 'por', { clip });
}

async function press(page, isMobile, label, clip) {
  const labelAt = (await scan(page, [label], clip))(label);
  await tapOrClick(page, isMobile, labelAt);
}

async function settingsClip(page) {
  const r = await page.locator('canvas').boundingBox();
  const scale = Math.min(r.width, r.height) / 360;
  const width = Math.floor(274 * scale);
  const height = Math.floor(256 * scale);
  return { x: Math.round(r.x + (r.width - width) / 2), y: Math.round(r.y + (r.height - height) / 2),
    width, height };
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
  await press(page, isMobile, 'Continuar');
  const hud = () => decorationHudClip(page);
  await press(page, isMobile, 'Ajustes', hud());
  await press(page, isMobile, 'Tela cheia', await settingsClip(page));
  await expect.poll(() => fullscreen(page)).toBe(true);
  await scan(page, ['Sair da tela cheia', 'Fechar'], await settingsClip(page));
  await info.attach('settings-fullscreen', { body: await screenshot(page), contentType: 'image/png' });

  await press(page, isMobile, 'Sair da tela cheia', await settingsClip(page));
  await expect.poll(() => fullscreen(page)).toBe(false);
  await press(page, isMobile, 'Tela cheia', await settingsClip(page));
  await expect.poll(() => fullscreen(page)).toBe(true);
  await press(page, isMobile, 'Fechar', await settingsClip(page));

  const { matches: [sofa] } = await renderedColors(page, ['b66664']);
  const from = { x: Math.round(sofa.left + sofa.width / 2), y: Math.round(sofa.top + sofa.height / 2) };
  const bounds = await page.locator('canvas').boundingBox();
  const side = Math.min(bounds.width, bounds.height);
  const to = { x: Math.round(bounds.x + bounds.width / 2),
    y: Math.round(bounds.y + (bounds.height - side) / 2 + side * 0.86) };
  const client = await visual.session();
  if (isMobile) {
    await client.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [from] });
    await client.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [to] });
  } else {
    await page.mouse.move(from.x, from.y);
    await page.mouse.down();
    await page.mouse.move(to.x, to.y, { steps: 3 });
  }
  await renderedColors(page, ['3c6448']);
  await page.evaluate(() => document.exitFullscreen());
  await expect.poll(() => fullscreen(page)).toBe(false);
  await renderedColors(page, ['b66664'], undefined, ['3c6448']);
  if (isMobile) await client.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
  else await page.mouse.up();
  await press(page, isMobile, 'Ajustes', hud());
  await scan(page, ['Tela cheia', 'Fechar'], await settingsClip(page));
  expect(JSON.parse(await readSaveSlot(page))).toEqual(startingSave);
  expect(errors).toEqual([]);
});

test('unsupported and rejected fullscreen leave Settings and Continue usable', async ({ page, isMobile }, info) => {
  test.skip(isMobile, 'One Chromium project exercises capability and permission failures');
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
  await press(page, false, 'Configurações');
  await press(page, false, 'Tela cheia', await settingsClip(page));
  await scan(page, ['não permitiu', 'Fechar'], await settingsClip(page));
  await info.attach('fullscreen-rejected', { body: await screenshot(page), contentType: 'image/png' });
  expect(await page.evaluate(() => window.activationAtRequest)).toBe(true);
  expect(await fullscreen(page)).toBe(false);
  await press(page, false, 'Fechar', await settingsClip(page));
  await scan(page, ['Continuar']);

  await page.evaluate(() => sessionStorage.setItem('cozy-test-unsupported', '1'));
  await page.reload();
  await press(page, false, 'Configurações');
  await scan(page, ['indisponível', 'Fechar'], await settingsClip(page));
  await info.attach('fullscreen-unsupported', { body: await screenshot(page), contentType: 'image/png' });
  await press(page, false, 'Fechar', await settingsClip(page));
  await press(page, false, 'Continuar');
  await scan(page, ['Vizinhança'], decorationHudClip(page));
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

test('canvas follows six CSS viewports, browser chrome and safe insets with reset dialog open', async ({
  page, isMobile,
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
  await press(page, true, 'Novo jogo');
  await scan(page, ['Cancelar', 'Começar novo jogo']);
  for (const [width, height] of sizes) {
    await page.setViewportSize({ width, height });
    await expectCanvas(page, [0, 0, width, height]);
  }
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
