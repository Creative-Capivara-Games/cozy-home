import { writeFileSync } from 'node:fs';
import { test, expect } from '@playwright/test';
import { packedEntryScene, packedShellLocale } from '../../tools/hosting/entry-scene.mjs';
import { readCurrentSave, starterItems } from './ch02-storage.mjs';
import { canvasLabels, tapOrClick } from './canvas-input.mjs';

const shellLabels = {
  en: {
    language: 'eng', newGame: 'New Game', resume: 'Continue',
    settings: 'Settings', close: 'Close',
    home: 'Home', inventory: 'Inventory', neighborhood: 'Neighborhood',
  },
  pt_BR: {
    language: 'por', newGame: 'Novo jogo', resume: 'Continuar',
    settings: 'Configurações', close: 'Fechar',
    home: 'Casa', inventory: 'Inventário', neighborhood: 'Vizinhança',
    missingSave: 'Nenhum jogo salvo',
  },
};

async function bootstrapFlow(page, isMobile, testInfo, initial) {
  const buttonLabel = 'Increase';
  const count = value => canvasLabels(page, ['Count ' + value, buttonLabel]);
  let button = initial(buttonLabel);
  if (isMobile) {
    await tapOrClick(page, true, button);
    button = (await count(1))(buttonLabel);
    await tapOrClick(page, true, button);
    await count(2);
    await testInfo.attach('mobile-portrait', { body: await page.screenshot(), contentType: 'image/png' });
    await page.setViewportSize({ width: 844, height: 390 });
    button = (await count(2))(buttonLabel);
    await tapOrClick(page, true, button);
    await count(3);
  } else {
    await page.mouse.move(button.x, button.y);
    await page.mouse.down();
    await count(0);
    await page.mouse.up();
    button = (await count(1))(buttonLabel);
    await tapOrClick(page, false, button);
    await count(2);
    await page.mouse.click(12, 12);
    await count(2);
  }
}

async function shellFlow(page, isMobile, testInfo, menu, labels) {
  const scan = (words, actions) => canvasLabels(page, words, actions, labels.language);
  await tapOrClick(page, isMobile, menu(labels.settings));
  const settings = await scan([labels.settings, labels.close], [labels.close]);
  await tapOrClick(page, isMobile, settings(labels.close));
  const reopened = await scan([labels.newGame, labels.resume, labels.settings], [labels.newGame]);
  await tapOrClick(page, isMobile, reopened(labels.newGame));
  const homeLabels = [labels.home, labels.inventory, labels.neighborhood];
  const home = await scan(homeLabels, [labels.neighborhood]);
  if (labels.missingSave) {
    const state = JSON.parse(await readCurrentSave(page));
    expect(state.schema_version).toBe(1);
    expect(Number.isSafeInteger(state.revision) && state.revision >= 1).toBe(true);
    expect([...state.owned_item_ids].sort()).toEqual([...starterItems].sort());
    expect(state.completed_activity_ids).toEqual([]);
    expect(state.placements).toEqual([]);
  }
  await tapOrClick(page, isMobile, home(labels.neighborhood));
  const encounterLabels = ['Davi', 'Dona Nataliana', labels.home];
  if (isMobile) {
    await scan(encounterLabels);
    await testInfo.attach('mobile-portrait', { body: await page.screenshot(), contentType: 'image/png' });
    await page.setViewportSize({ width: 844, height: 390 });
  }
  const neighborhood = await scan(encounterLabels, [labels.home]);
  await tapOrClick(page, isMobile, neighborhood(labels.home));
  await scan(homeLabels);
}

async function measuredStep(timings, name, run) {
  const start = performance.now();
  try {
    return await test.step(name, run);
  } finally {
    timings[name] = Math.round(performance.now() - start);
  }
}

function resourceStats(page) {
  return page.evaluate(() => performance.getEntriesByType('resource')
    .filter(entry => entry.name.startsWith(location.origin + '/versions/'))
    .map(entry => ({
      path: new URL(entry.name).pathname,
      transferBytes: entry.transferSize,
      encodedBodyBytes: entry.encodedBodySize,
      decodedBodyBytes: entry.decodedBodySize,
    })));
}

test.use({ locale: 'en-US' });

test('export boots, handles input and keeps versions coherent', async ({ page, isMobile }, testInfo) => {
  const errors = [];
  const responses = new Map();
  const timings = {};
  page.on('pageerror', error => errors.push(error.message));
  page.on('requestfailed', request => errors.push(`${request.url()} ${request.failure()?.errorText}`));
  page.on('console', message => {
    if (message.type() === 'error') errors.push(message.text());
  });
  page.on('response', response => {
    const path = new URL(response.url()).pathname;
    if (response.status() >= 400) errors.push(`HTTP ${response.status()} ${path}`);
    responses.set(path, response);
  });
  try {
    const { info, directory, labels, initialLabels, initial, cold } =
      await measuredStep(timings, 'Load and verify Web export', async () => {
        const infoResponse = await page.request.get('/build-info.json');
        expect(infoResponse.ok()).toBe(true);
        expect(infoResponse.headers()['cache-control']).toContain('no-store');
        const info = await infoResponse.json();
        expect(info.commit).toMatch(/^[a-f0-9]{40}$/);
        expect(info.contentChecksum).toMatch(/^[a-f0-9]{64}$/);
        expect(['bootstrap', 'shell']).toContain(info.scene);
        expect(info.entrypoint).toBe(`versions/${info.contentChecksum}/index.html`);
        if (process.env.WEB_COMMIT) expect(info.commit).toBe(process.env.WEB_COMMIT);
        if (process.env.WEB_RUN_ID) expect(info.runId).toBe(process.env.WEB_RUN_ID);
        if (process.env.WEB_RUN_ATTEMPT) expect(info.runAttempt).toBe(process.env.WEB_RUN_ATTEMPT);
        if (process.env.WEB_RUN_ID) expect(info.pr).toBe(process.env.WEB_PR || null);
        if (process.env.WEB_CONTENT_SHA256) expect(info.contentChecksum).toBe(process.env.WEB_CONTENT_SHA256);
        if (process.env.HOSTING_URL) expect(new URL(infoResponse.url()).protocol).toBe('https:');

        const root = await page.goto('/');
        expect(root.ok()).toBe(true);
        expect((await root.allHeaders())['cache-control']).toContain('no-store');
        await page.waitForURL(`**/${info.entrypoint}`);
        await expect(page.locator('canvas')).toBeVisible();
        const directory = '/' + info.entrypoint.replace('index.html', '');
        await expect.poll(() => responses.has(directory + 'index.wasm') && responses.has(directory + 'index.pck'), {
          message: 'Expected responses for the versioned Godot files',
          timeout: 15_000,
        }).toBe(true);
        for (const [file, type] of [['index.wasm', 'application/wasm'], ['index.pck', 'application/octet-stream']]) {
          const response = responses.get(directory + file);
          expect(response?.status(), file).toBe(200);
          const headers = await response.allHeaders();
          expect(headers['content-type'], file).toContain(type);
          expect(headers['cache-control'], file).toContain('immutable');
        }
        const pack = await responses.get(directory + 'index.pck').body();
        expect(packedEntryScene(pack), 'Runtime entry scene must match build-info.json').toBe(info.scene);
        const missing = await page.request.get(directory + 'missing.wasm');
        expect(missing.status()).toBe(404);
        const labels = info.scene === 'shell' ? shellLabels[packedShellLocale(pack)] : null;
        const initialLabels = labels
          ? ['Cozy Home', labels.newGame, labels.resume, labels.settings]
          : ['Cozy Home', 'Phase 0', 'Count 0', 'Increase'];
        const freshLabels = labels?.missingSave ? [...initialLabels, labels.missingSave] : initialLabels;
        const initial = await canvasLabels(page, freshLabels, labels ? [labels.settings] : [], labels?.language);

        const cold = await resourceStats(page);
        return { info, directory, labels, initialLabels, initial, cold };
      });

    const interaction = info.scene === 'shell' ? shellFlow : bootstrapFlow;
    await measuredStep(timings, info.scene + ' input and resize', async () => {
      await interaction(page, isMobile, testInfo, initial, labels);
      await testInfo.attach('interaction', { body: await page.screenshot(), contentType: 'image/png' });
    });

    const repeat = await measuredStep(timings, 'Reload and verify initial screen', async () => {
      await page.goto('/');
      await page.waitForURL('**/' + info.entrypoint);
      const menu = await canvasLabels(page, initialLabels, labels?.missingSave ? [labels.resume] : [], labels?.language);
      const resources = await resourceStats(page);
      if (labels?.missingSave) {
        await tapOrClick(page, isMobile, menu(labels.resume));
        await canvasLabels(page, [labels.home, labels.inventory, labels.neighborhood], [], labels.language);
      }
      return resources;
    });
    for (const resources of [cold, repeat]) {
      expect(resources.some(entry => entry.path === directory + 'index.wasm')).toBe(true);
    }
    const metrics = testInfo.outputPath('network.json');
    writeFileSync(metrics, JSON.stringify({ origin: new URL(page.url()).origin, ...info, cold, repeat }, null, 2));
    await testInfo.attach('network', { path: metrics, contentType: 'application/json' });
    console.log(`${testInfo.project.name} resource transfer bytes:`, {
      cold: cold.reduce((sum, entry) => sum + entry.transferBytes, 0),
      repeat: repeat.reduce((sum, entry) => sum + entry.transferBytes, 0),
    });
  } finally {
    console.log(testInfo.project.name + ' stage durations (ms):', timings);
    await testInfo.attach('stage-durations', { body: JSON.stringify(timings), contentType: 'application/json' });
    await testInfo.attach('browser-errors', { body: JSON.stringify(errors), contentType: 'application/json' });
    expect(errors).toEqual([]);
  }
});
