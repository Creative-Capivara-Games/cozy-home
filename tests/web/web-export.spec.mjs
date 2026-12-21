import { expectPortraitCanvas, resumePortrait, usePackedPresentation } from './portrait-fixture.mjs';
import { getArtifactResource } from './artifact-probe.mjs';
import { writeFileSync } from 'node:fs';
import { expect } from '@playwright/test';
import { test } from './canvas-frames.mjs';
import { packedEntryScene, packedShellLocale } from '../../tools/hosting/entry-scene.mjs';
import { hasDialogue, hasPackedDialogue } from './dialogue-fixture.mjs';
import { homeLabelOptions, portugueseHomeLabels, settingsPanelClip, tapOrClick } from './canvas-input.mjs';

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

async function bootstrapFlow(page, visual, isMobile, testInfo, initial) {
  const buttonLabel = 'Increase';
  const count = value => visual.labels(['Count ' + value, buttonLabel]);
  let button = initial(buttonLabel);
  if (isMobile) {
    await tapOrClick(page, true, button);
    button = (await count(1))(buttonLabel);
    await tapOrClick(page, true, button);
    await count(2);
    await testInfo.attach('mobile-portrait', { body: visual.lastFrame(), contentType: 'image/png' });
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

async function settingsFlow(page, visual, isMobile, menu, labels, hasFullscreen) {
  const scan = (words, actions, options) => visual.labels(words, actions, labels.language, options);
  await tapOrClick(page, isMobile, menu(labels.settings));
  // In the fullscreen layout, scan the card itself so background menu text cannot mask Close.
  const clip = hasFullscreen ? await settingsPanelClip(page) : undefined;
  const settings = await scan([labels.settings, labels.close], [labels.close], { clip });
  await tapOrClick(page, isMobile, settings(labels.close));
  await scan([labels.newGame, labels.resume, labels.settings], [labels.newGame]);
}

async function shellFlow(page, visual, isMobile, testInfo, menu, labels, timings, homeLabels, dialogue) {
  const scan = (words, actions, options) => visual.labels(words, actions, labels.language, options);
  await tapOrClick(page, isMobile, menu(labels.newGame));
  const neighborhoodLabel = homeLabels[2];
  const home = await measuredStep(timings, 'Find Home navigation',
    () => scan(homeLabels, [neighborhoodLabel], homeLabelOptions(page, homeLabels)));
  await tapOrClick(page, isMobile, home(neighborhoodLabel));
  const encounterLabels = ['Davi', dialogue ? 'Dona Natalina' : 'Dona Nataliana', labels.home];
  if (isMobile) {
    await measuredStep(timings, 'Verify portrait Neighborhood and rotate', async () => {
      await scan(encounterLabels, [], {
        onMatch: png => testInfo.attach('mobile-portrait', { body: png, contentType: 'image/png' }),
      });
      await page.setViewportSize({ width: 844, height: 390 });
      await resumePortrait(page);
    });
  }
  const neighborhood = await measuredStep(timings, 'Find Neighborhood return control',
    () => scan(encounterLabels, [labels.home]));
  await tapOrClick(page, isMobile, neighborhood(labels.home));
  await measuredStep(timings, 'Verify return to Home',
    () => scan(homeLabels, [], { ...homeLabelOptions(page, homeLabels), fullFrame: true }));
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

async function withExport(page, visual, testInfo, actions, run) {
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
    const loaded =
      await measuredStep(timings, 'Load and verify Web export', async () => {
        const infoResponse = await getArtifactResource(page, '/build-info.json');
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
        // Do not depend on Chromium retaining the full pack in its inspector cache.
        // Browser status, MIME, caching and transfer checks above stay independent.
        const packResponse = await getArtifactResource(page, directory + 'index.pck');
        expect(packResponse.ok()).toBe(true);
        const pack = await packResponse.body();
        expect(packedEntryScene(pack), 'Runtime entry scene must match build-info.json').toBe(info.scene);
        const missing = await getArtifactResource(page, directory + 'missing.wasm');
        expect(missing.status()).toBe(404);
        usePackedPresentation(page, pack);
        const dialogue = hasPackedDialogue(pack);
        if (!process.env.HOSTING_URL) expect(dialogue, 'Packed presenter must match the checked-out runtime').toBe(hasDialogue);
        const labels = info.scene === 'shell' ? shellLabels[packedShellLocale(pack)] : null;
        const homeLabels = labels?.language === 'por' ? portugueseHomeLabels(pack)
          : labels ? [labels.home, labels.inventory, labels.neighborhood] : [];
        const initialLabels = labels
          ? ['Cozy Home', labels.newGame, labels.resume, labels.settings]
          : ['Cozy Home', 'Phase 0', 'Count 0', 'Increase'];
        const freshLabels = labels?.missingSave ? [...initialLabels, labels.missingSave] : initialLabels;
        const initial = await visual.labels(freshLabels, labels ? actions(labels) : [], labels?.language);

        await expectPortraitCanvas(page);
        const cold = await resourceStats(page);
        // The trusted hosting verifier can run against an artifact from another revision.
        const hasFullscreen = pack.includes(Buffer.from('msgid "SHELL_FULLSCREEN_ENTER"'));
        return { info, directory, labels, initialLabels, initial, cold, homeLabels, hasFullscreen, dialogue };
      });
    await run(loaded, timings);
  } finally {
    console.log(testInfo.project.name + ' stage durations (ms):', timings);
    await testInfo.attach('stage-durations', { body: JSON.stringify(timings), contentType: 'application/json' });
    await testInfo.attach('browser-errors', { body: JSON.stringify(errors), contentType: 'application/json' });
    expect(errors).toEqual([]);
  }
}

function newGameActions(labels) {
  return [labels.newGame];
}

test('export boots, verifies transport and handles Settings', async ({ page, visual, isMobile }, testInfo) => {
  await withExport(page, visual, testInfo, labels => [labels.settings], async ({ labels, initial, cold, directory, hasFullscreen }, timings) => {
    expect(cold.some(entry => entry.path === directory + 'index.wasm')).toBe(true);
    if (labels) {
      await measuredStep(timings, 'Settings opens and closes', () => settingsFlow(page, visual, isMobile, initial, labels, hasFullscreen));
    }
    await testInfo.attach('boot-and-settings', { body: visual.lastFrame(), contentType: 'image/png' });
  });
});

test('export handles input and mobile rotation', async ({ page, visual, isMobile }, testInfo) => {
  await withExport(page, visual, testInfo, newGameActions, async ({ info, labels, initial, homeLabels, dialogue }, timings) => {
    const interaction = info.scene === 'shell' ? shellFlow : bootstrapFlow;
    await measuredStep(timings, info.scene + ' input and resize', async () => {
      await interaction(page, visual, isMobile, testInfo, initial, labels, timings, homeLabels, dialogue);
      await testInfo.attach('interaction', { body: visual.lastFrame(), contentType: 'image/png' });
    });
  });
});

test('export reload restores the expected initial screen and save', async ({ page, visual, isMobile }, testInfo) => {
  await withExport(page, visual, testInfo, newGameActions, async ({ info, directory, labels, initialLabels, initial, cold, homeLabels }, timings) => {
    await measuredStep(timings, 'Change game state before reload', async () => {
      if (labels) {
        await tapOrClick(page, isMobile, initial(labels.newGame));
        await visual.labels(homeLabels, [], labels.language, homeLabelOptions(page, homeLabels));
      } else {
        await tapOrClick(page, isMobile, initial('Increase'));
        await visual.labels(['Count 1', 'Increase']);
      }
      if (isMobile) await page.setViewportSize({ width: 844, height: 390 });
    });

    const repeat = await measuredStep(timings, 'Reload and verify initial screen', async () => {
      await page.goto('/');
      await page.waitForURL('**/' + info.entrypoint);
      if (isMobile) await resumePortrait(page);
      await visual.labels(initialLabels, labels?.missingSave ? [labels.resume] : [], labels?.language);
      return resourceStats(page);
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
  });
});
