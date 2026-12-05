import { spawnSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';
import { test, expect } from '@playwright/test';

async function canvasText(page, count) {
  let buttonY;
  await expect.poll(async () => {
    const png = await page.screenshot({ scale: 'css' });
    const ocr = spawnSync('tesseract', ['stdin', 'stdout', '--psm', '11', 'tsv'], {
      input: png, encoding: 'utf8', timeout: 5_000,
    });
    if (ocr.error) throw ocr.error;
    expect(ocr.status, ocr.stderr).toBe(0);
    const words = ocr.stdout.split('\n').map(row => row.split('\t')).filter(row => row[0] === '5');
    const text = words.map(row => row[11]).join(' ');
    const button = words.find(row => row[11] === 'Increase');
    if (button) buttonY = Number(button[7]) + Number(button[9]) / 2;
    return text;
  }, { timeout: 20_000 }).toMatch(new RegExp(`Cozy Home.*Phase 0.*Count:\\s*${count}\\b.*Increase count`));
  return { x: page.viewportSize().width / 2, y: buttonY };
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
    const infoResponse = await page.request.get('/build-info.json');
    expect(infoResponse.ok()).toBe(true);
    expect(infoResponse.headers()['cache-control']).toContain('no-store');
    const info = await infoResponse.json();
    expect(info.commit).toMatch(/^[a-f0-9]{40}$/);
    expect(info.contentChecksum).toMatch(/^[a-f0-9]{64}$/);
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
    let button = await canvasText(page, 0);

    const directory = '/' + info.entrypoint.replace('index.html', '');
    for (const [file, type] of [['index.wasm', 'application/wasm'], ['index.pck', 'application/octet-stream']]) {
      const response = responses.get(directory + file);
      expect(response?.status(), file).toBe(200);
      const headers = await response.allHeaders();
      expect(headers['content-type'], file).toContain(type);
      expect(headers['cache-control'], file).toContain('immutable');
    }
    const missing = await page.request.get(directory + 'missing.wasm');
    expect(missing.status()).toBe(404);
    const cold = await resourceStats(page);

    if (isMobile) {
      await page.touchscreen.tap(button.x, button.y);
      button = await canvasText(page, 1);
      await page.touchscreen.tap(button.x, button.y);
      await canvasText(page, 2);
      await testInfo.attach('mobile-portrait', { body: await page.screenshot(), contentType: 'image/png' });
      await page.setViewportSize({ width: 844, height: 390 });
      button = await canvasText(page, 2);
      await page.touchscreen.tap(button.x, button.y);
      await canvasText(page, 3);
    } else {
      await page.mouse.move(button.x, button.y);
      await page.mouse.down();
      await canvasText(page, 0);
      await page.mouse.up();
      button = await canvasText(page, 1);
      await page.mouse.click(button.x, button.y);
      await canvasText(page, 2);
      await page.mouse.click(12, 12);
      await canvasText(page, 2);
    }
    await testInfo.attach('interaction', { body: await page.screenshot(), contentType: 'image/png' });

    await page.goto('/');
    await page.waitForURL(`**/${info.entrypoint}`);
    await canvasText(page, 0);
    const repeat = await resourceStats(page);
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
    await testInfo.attach('browser-errors', { body: JSON.stringify(errors), contentType: 'application/json' });
    expect(errors).toEqual([]);
  }
});
