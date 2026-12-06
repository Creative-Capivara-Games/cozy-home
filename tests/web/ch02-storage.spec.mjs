import { expect, test } from '@playwright/test';
import { packedEntryScene, packedShellLocale } from '../../tools/hosting/entry-scene.mjs';
import { canvasLabels, tapOrClick } from './canvas-input.mjs';
import { databaseName, seedCorruptPrimary } from './ch02-storage.mjs';

test.skip(Boolean(process.env.HOSTING_URL), 'Failure injection is confined to loopback');
test.use({ locale: 'en-US' });

async function openPtBrShell(page) {
  const response = await page.request.get('/build-info.json');
  expect(response.ok()).toBe(true);
  const info = await response.json();
  expect(info.entrypoint).toMatch(/^versions\/[a-f0-9]{64}\/index\.html$/);
  const packResponse = await page.request.get('/' + info.entrypoint.replace(/\.html$/, '.pck'));
  expect(packResponse.ok()).toBe(true);
  const pack = await packResponse.body();
  expect(packedEntryScene(pack)).toBe(info.scene);
  test.skip(info.scene === 'bootstrap' || packedShellLocale(pack) === 'en', 'Pre-CH-02 artifact');

  return async () => {
    await page.goto('/');
    await page.waitForURL('**/' + info.entrypoint);
    await expect(page.locator('canvas')).toBeVisible();
  };
}

test('a corrupt primary save recovers the verified backup', async ({ page, isMobile }) => {
  const open = await openPtBrShell(page);
  await seedCorruptPrimary(page);
  await open();
  const menu = await canvasLabels(page, ['Progresso recuperado', 'Continuar'], ['Continuar'], 'por');
  await tapOrClick(page, isMobile, menu('Continuar'));
  await canvasLabels(page, ['Casa', 'Inventário', 'Vizinhança'], [], 'por');
});

test('blocked save storage does not confirm a new game', async ({ page, isMobile }) => {
  const open = await openPtBrShell(page);
  await page.addInitScript(name => {
    const original = IDBFactory.prototype.open;
    IDBFactory.prototype.open = function (database, ...args) {
      if (database === name) throw new DOMException('Test denied the save database', 'SecurityError');
      return original.call(this, database, ...args);
    };
  }, databaseName);
  await open();
  const menu = await canvasLabels(page, ['Novo jogo'], ['Novo jogo'], 'por');
  await tapOrClick(page, isMobile, menu('Novo jogo'));
  await canvasLabels(page, ['Armazenamento indisponível', 'Novo jogo'], [], 'por');
});
