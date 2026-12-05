import { spawnSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';
import { test, expect } from '@playwright/test';
import { packedEntryScene } from '../../tools/hosting/entry-scene.mjs';

function normalize(text) {
  return text.toLowerCase().normalize('NFD').replace(/\p{M}/gu, '')
    .replace(/[^\p{L}\p{N}]+/gu, ' ').trim();
}

async function canvasLabels(page, labels, actions = []) {
  const canvas = page.locator('canvas');
  let matches;
  await expect.poll(async () => {
    // The Web canvas fills the viewport and can resize during startup.
    const png = await page.screenshot({ scale: 'css', timeout: 5_000 });
    const ocr = spawnSync('tesseract', ['stdin', 'stdout', '--psm', '11', 'tsv'], {
      input: png, encoding: 'utf8', timeout: 5_000,
    });
    if (ocr.error) throw ocr.error;
    expect(ocr.status, ocr.stderr).toBe(0);
    const rows = ocr.stdout.split('\n').map(row => row.split('\t'));
    const lines = new Map();
    for (const row of rows.filter(row => row[0] === '5')) {
      const label = normalize(row[11] ?? '');
      if (!label) continue;
      const key = row.slice(1, 5).join('/');
      const line = lines.get(key) ?? [];
      line.push({ label, x: Number(row[6]), y: Number(row[7]), w: Number(row[8]), h: Number(row[9]) });
      lines.set(key, line);
    }

    matches = new Map(labels.map(label => [label, []]));
    for (const line of lines.values()) {
      const words = line.flatMap(box => box.label.split(' ').map(label => ({ ...box, label })));
      for (const label of labels) {
        const wanted = normalize(label).split(' ');
        for (let i = 0; i <= words.length - wanted.length; i++) {
          if (!wanted.every((word, j) => words[i + j].label === word)) continue;
          const first = words[i];
          const last = words[i + wanted.length - 1];
          matches.get(label).push({ x: (first.x + last.x + last.w) / 2, y: first.y + first.h / 2 });
        }
      }
    }
    const unresolved = labels.filter(label => matches.get(label).length === 0);
    if (unresolved.length) return unresolved;

    // GDScript controls advertise their standard pointing-hand cursor on Web.
    // Headings may share the same text; cursor probes never click the canvas.
    for (const label of actions) {
      const targets = [];
      for (const point of matches.get(label)) {
        await page.mouse.move(point.x, point.y);
        const cursor = await canvas.evaluate(async element => {
          await new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)));
          return getComputedStyle(element).cursor;
        });
        if (cursor === 'pointer') targets.push(point);
      }
      if (targets.length !== 1) unresolved.push(`${label}: ${targets.length} interactive matches`);
      matches.set(label, targets);
    }
    return unresolved;
  }, { timeout: 20_000, message: 'Expected visible canvas labels and unambiguous actions' }).toEqual([]);
  return label => {
    const points = matches.get(label);
    expect(points, `Expected one target for "${label}"`).toHaveLength(1);
    return points[0];
  };
}

async function tapOrClick(page, isMobile, point) {
  if (isMobile) await page.touchscreen.tap(point.x, point.y);
  else await page.mouse.click(point.x, point.y);
}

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

async function shellFlow(page, isMobile, testInfo, menu) {
  await tapOrClick(page, isMobile, menu('Settings'));
  const settings = await canvasLabels(page, ['Settings', 'Close'], ['Close']);
  await tapOrClick(page, isMobile, settings('Close'));
  const reopened = await canvasLabels(page, ['New Game', 'Continue', 'Settings'], ['New Game']);
  await tapOrClick(page, isMobile, reopened('New Game'));
  const home = await canvasLabels(page, ['Home', 'Inventory', 'Neighborhood'], ['Neighborhood']);
  await tapOrClick(page, isMobile, home('Neighborhood'));
  const encounterLabels = ['Davi', 'Dona Nataliana', 'Home'];
  if (isMobile) {
    await canvasLabels(page, encounterLabels);
    await testInfo.attach('mobile-portrait', { body: await page.screenshot(), contentType: 'image/png' });
    await page.setViewportSize({ width: 844, height: 390 });
  }
  const neighborhood = await canvasLabels(page, encounterLabels, ['Home']);
  await tapOrClick(page, isMobile, neighborhood('Home'));
  await canvasLabels(page, ['Home', 'Inventory', 'Neighborhood']);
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
    const { info, directory, initialLabels, initial, cold } =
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
        const pack = responses.get(directory + 'index.pck');
        expect(packedEntryScene(await pack.body()), 'Runtime entry scene must match build-info.json').toBe(info.scene);
        const missing = await page.request.get(directory + 'missing.wasm');
        expect(missing.status()).toBe(404);
        const initialLabels = info.scene === 'shell'
          ? ['Cozy Home', 'New Game', 'Continue', 'Settings']
          : ['Cozy Home', 'Phase 0', 'Count 0', 'Increase'];
        const initial = await canvasLabels(page, initialLabels, info.scene === 'shell' ? ['Settings'] : []);

        const cold = await resourceStats(page);
        return { info, directory, initialLabels, initial, cold };
      });

    const interaction = info.scene === 'shell' ? shellFlow : bootstrapFlow;
    await measuredStep(timings, info.scene + ' input and resize', async () => {
      await interaction(page, isMobile, testInfo, initial);
      await testInfo.attach('interaction', { body: await page.screenshot(), contentType: 'image/png' });
    });

    const repeat = await measuredStep(timings, 'Reload and verify initial screen', async () => {
      await page.goto('/');
      await page.waitForURL('**/' + info.entrypoint);
      await canvasLabels(page, initialLabels);
      return await resourceStats(page);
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
