import { homeDock, melHome, playfield } from './portrait-fixture.mjs';
import { getArtifactResource } from './artifact-probe.mjs';
import { expect } from '@playwright/test';
import { test } from './canvas-frames.mjs';
import { delayNextCapture } from './capture-stress.mjs';
import { packedEntryScene, packedShellLocale } from '../../tools/hosting/entry-scene.mjs';
import { homeLabelOptions, portugueseHomeLabels, tapOrClick } from './canvas-input.mjs';
import { databaseName, readSaveSlot, seedSaveSlots, starterItems, starterSave } from './ch02-storage.mjs';
import { hasPaint, hasNarrative, hasPackedNarrative } from './narrative-fixture.mjs';

test.skip(Boolean(process.env.HOSTING_URL), 'Storage tests run on loopback; HTTPS checks Continue after reload');
test.use({ locale: 'en-US' });

const progressedSave = {
  ...starterSave,
  revision: 2,
  owned_item_ids: [...starterItems, 'framed_show_poster'],
  completed_activity_ids: ['davi_show_poster'],
};

async function openPtBrShell(page) {
  const response = await getArtifactResource(page, '/build-info.json');
  expect(response.ok()).toBe(true);
  const info = await response.json();
  expect(info.entrypoint).toMatch(/^versions\/[a-f0-9]{64}\/index\.html$/);
  const packResponse = await getArtifactResource(page, '/' + info.entrypoint.replace(/\.html$/, '.pck'));
  expect(packResponse.ok()).toBe(true);
  const pack = await packResponse.body();
  expect(packedEntryScene(pack)).toBe(info.scene);
  test.skip(info.scene === 'bootstrap' || packedShellLocale(pack) === 'en', 'Pre-CH-02 artifact');

  const open = async () => {
    await page.goto('/');
    await page.waitForURL('**/' + info.entrypoint);
    await expect(page.locator('canvas')).toBeVisible();
  };
  const narrative = hasPackedNarrative(pack);
  expect(narrative, 'Packed narrative marker must match the checked-out runtime').toBe(hasNarrative);
  return { open, homeLabels: portugueseHomeLabels(pack), narrative };
}

test('a new game persists its starter state and can continue after reload', async ({ page, visual, isMobile }) => {
  const { open, homeLabels, narrative } = await openPtBrShell(page);
  await open();
  // The new game and Continue controls swap rows after the first save.
  // Read both rows and the status together, excluding the illustration.
  const area = playfield(page);
  const scale = Math.min(area.width / 360, area.height / 640);
  const clip = homeDock ? {
    x: area.x + Math.round(area.width / 2 - 146 * scale),
    y: area.y + Math.round(area.height / 2 - 60 * scale),
    width: Math.round(292 * scale), height: Math.round(144 * scale),
  } : undefined;
  const fresh = await visual.labels(['Nenhum jogo salvo', 'Novo jogo'], ['Novo jogo'], 'por', { clip });
  await tapOrClick(page, isMobile, fresh('Novo jogo'));
  await expect.poll(async () => typeof (await readSaveSlot(page))).toBe('string');
  // The former conventional screenshot timed out at this exact Home transition.
  const delayed = await delayNextCapture(visual);
  await visual.labels(homeLabels, [], 'por', homeLabelOptions(page, homeLabels));
  expect(delayed()).toBeGreaterThan(5_000);
  const state = JSON.parse(await readSaveSlot(page));
  if (melHome) expect(state).toEqual(starterSave);
  else expect(state.schema_version).toBe(hasPaint ? 3 : narrative ? 2 : 1);
  if (!melHome && hasPaint) expect(state.personalization).toEqual({});
  if (narrative) expect(state.completed_dialogue_episode_ids).toEqual([]);
  expect(Number.isSafeInteger(state.revision) && state.revision >= 1).toBe(true);
  expect([...state.owned_item_ids].sort()).toEqual([...starterItems].sort());
  expect(state.completed_activity_ids).toEqual([]);
  if (!melHome) expect(state.placements).toEqual([]);

  await open();
  const saved = await visual.labels(['Continuar', 'Novo jogo'], ['Continuar'], 'por', { clip });
  await tapOrClick(page, isMobile, saved('Continuar'));
  await visual.labels(homeLabels, [], 'por', homeLabelOptions(page, homeLabels));
});

test('a corrupt primary restores the full progressed backup', async ({ page, visual, isMobile }) => {
  const { open, homeLabels } = await openPtBrShell(page);
  await seedSaveSlots(page, { current: '{', backup: JSON.stringify(progressedSave) });
  await open();
  const menu = await visual.labels(['Progresso recuperado', 'Continuar'], ['Continuar'], 'por');
  await tapOrClick(page, isMobile, menu('Continuar'));
  await visual.labels(homeLabels, [], 'por', homeLabelOptions(page, homeLabels));
  const recovered = JSON.parse(await readSaveSlot(page));
  expect({ ...recovered, owned_item_ids: [...recovered.owned_item_ids].sort() }).toEqual({
    ...progressedSave, owned_item_ids: [...progressedSave.owned_item_ids].sort(),
  });
});

test('a future primary schema preserves both slots and blocks Continue', async ({ page, visual, isMobile }) => {
  const { open } = await openPtBrShell(page);
  const current = JSON.stringify({ ...progressedSave, schema_version: 99, future_field: 'Preserve this data' });
  const backup = JSON.stringify(starterSave);
  await seedSaveSlots(page, { current, backup });
  await open();
  const menuLabels = ['versão mais recente', 'Continuar', 'Novo jogo'];
  const menu = await visual.labels(menuLabels, [], 'por');
  await tapOrClick(page, isMobile, menu('Continuar'));
  await visual.labels(menuLabels, [], 'por');
  expect(await readSaveSlot(page)).toBe(current);
  expect(await readSaveSlot(page, 'backup')).toBe(backup);
});

test('blocked save storage does not confirm a new game', async ({ page, visual, isMobile }) => {
  const { open } = await openPtBrShell(page);
  await page.addInitScript(name => {
    const original = IDBFactory.prototype.open;
    IDBFactory.prototype.open = function (database, ...args) {
      if (database === name) throw new DOMException('Test denied the save database', 'SecurityError');
      return original.call(this, database, ...args);
    };
  }, databaseName);
  await open();
  const menu = await visual.labels(['Novo jogo'], ['Novo jogo'], 'por');
  await tapOrClick(page, isMobile, menu('Novo jogo'));
  await visual.labels(['Armazenamento indisponível', 'Novo jogo'], [], 'por');
});

for (const { name, backupState } of [
  { name: 'future backup', backupState: { ...progressedSave, schema_version: 99, future_field: 'Preserve this data' } },
  melHome ? { name: 'v7 backup beside valid v6 primary', backupState: {
    ...progressedSave, schema_version: 7, completed_dialogue_episode_ids: ['episode_davi_rehearsal'],
  } } : { name: 'v2 backup beside valid v1 primary', backupState: {
    ...progressedSave, schema_version: 2, completed_dialogue_episode_ids: ['episode_davi_rehearsal'],
  } },
]) {
  test('CH-11 blocks both Continue and New Game with ' + name, async ({ page, visual, isMobile }) => {
    test.skip(!hasNarrative, 'CH-11 runtime has not landed');
    const { open } = await openPtBrShell(page);
    const current = JSON.stringify(progressedSave);
    const backup = JSON.stringify(backupState);
    await seedSaveSlots(page, { current, backup });
    await open();
    const labels = ['versão mais recente', 'Continuar', 'Novo jogo'];
    const menu = await visual.labels(labels, [], 'por');
    await tapOrClick(page, isMobile, menu('Continuar'));
    await tapOrClick(page, isMobile, menu('Novo jogo'));
    await visual.labels(labels, [], 'por');
    expect(await readSaveSlot(page)).toBe(current);
    expect(await readSaveSlot(page, 'backup')).toBe(backup);
  });
}
