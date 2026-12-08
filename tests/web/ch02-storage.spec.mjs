import { expect, test } from '@playwright/test';
import { packedEntryScene, packedShellLocale } from '../../tools/hosting/entry-scene.mjs';
import { canvasLabels, homeLabelOptions, portugueseHomeLabels, tapOrClick } from './canvas-input.mjs';
import { databaseName, readSaveSlot, seedSaveSlots, starterItems } from './ch02-storage.mjs';

test.skip(Boolean(process.env.HOSTING_URL), 'Storage tests run on loopback; HTTPS checks Continue after reload');
test.use({ locale: 'en-US' });

const starterSave = {
  schema_version: 1, revision: 1, owned_item_ids: starterItems, completed_activity_ids: [], placements: [],
};
const progressedSave = {
  ...starterSave,
  revision: 2,
  owned_item_ids: [...starterItems, 'framed_show_poster'],
  completed_activity_ids: ['davi_show_poster'],
};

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

  const open = async () => {
    await page.goto('/');
    await page.waitForURL('**/' + info.entrypoint);
    await expect(page.locator('canvas')).toBeVisible();
  };
  return { open, homeLabels: portugueseHomeLabels(pack) };
}

test('a new game persists its starter state and can continue after reload', async ({ page, isMobile }) => {
  const { open, homeLabels } = await openPtBrShell(page);
  await open();
  const fresh = await canvasLabels(page, ['Nenhum jogo salvo', 'Novo jogo'], ['Novo jogo'], 'por');
  await tapOrClick(page, isMobile, fresh('Novo jogo'));
  await canvasLabels(page, homeLabels, [], 'por', homeLabelOptions(page, homeLabels));
  const state = JSON.parse(await readSaveSlot(page));
  expect(state.schema_version).toBe(1);
  expect(Number.isSafeInteger(state.revision) && state.revision >= 1).toBe(true);
  expect([...state.owned_item_ids].sort()).toEqual([...starterItems].sort());
  expect(state.completed_activity_ids).toEqual([]);
  expect(state.placements).toEqual([]);

  await open();
  const saved = await canvasLabels(page, ['Continuar', 'Novo jogo'], ['Continuar'], 'por');
  await tapOrClick(page, isMobile, saved('Continuar'));
  await canvasLabels(page, homeLabels, [], 'por', homeLabelOptions(page, homeLabels));
});

test('a corrupt primary restores the full progressed backup', async ({ page, isMobile }) => {
  const { open, homeLabels } = await openPtBrShell(page);
  await seedSaveSlots(page, { current: '{', backup: JSON.stringify(progressedSave) });
  await open();
  const menu = await canvasLabels(page, ['Progresso recuperado', 'Continuar'], ['Continuar'], 'por');
  await tapOrClick(page, isMobile, menu('Continuar'));
  await canvasLabels(page, homeLabels, [], 'por', homeLabelOptions(page, homeLabels));
  const recovered = JSON.parse(await readSaveSlot(page));
  expect({ ...recovered, owned_item_ids: [...recovered.owned_item_ids].sort() }).toEqual({
    ...progressedSave, owned_item_ids: [...progressedSave.owned_item_ids].sort(),
  });
});

test('a future primary schema preserves both slots and blocks Continue', async ({ page, isMobile }) => {
  const { open } = await openPtBrShell(page);
  const current = JSON.stringify({ ...progressedSave, schema_version: 99, future_field: 'Preserve this data' });
  const backup = JSON.stringify(starterSave);
  await seedSaveSlots(page, { current, backup });
  await open();
  const menuLabels = ['versão mais recente', 'Continuar', 'Novo jogo'];
  const menu = await canvasLabels(page, menuLabels, [], 'por');
  await tapOrClick(page, isMobile, menu('Continuar'));
  await canvasLabels(page, menuLabels, [], 'por');
  expect(await readSaveSlot(page)).toBe(current);
  expect(await readSaveSlot(page, 'backup')).toBe(backup);
});

test('blocked save storage does not confirm a new game', async ({ page, isMobile }) => {
  const { open } = await openPtBrShell(page);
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
