import { playfield, portrait, resumePortrait } from './portrait-fixture.mjs';
import { expect } from '@playwright/test';
import { getArtifactResource } from './artifact-probe.mjs';
import { test } from './canvas-frames.mjs';
import { decorationHudClip, tapOrClick, villageLabel } from './canvas-input.mjs';
import { readSaveSlot, seedSaveSlots, starterItems } from './ch02-storage.mjs';
import { afterSuccessfulMutation, hasNarrative, hasPackedNarrative } from './narrative-fixture.mjs';
import { packedEntryScene } from '../../tools/hosting/entry-scene.mjs';

test.skip(Boolean(process.env.HOSTING_URL) || !hasNarrative,
  'CH-11 scenarios require the local artifact with narrative runtime');

const rehearsal = 'episode_davi_rehearsal';

function fixture({ lake = true, dialogues } = {}) {
  return {
    schema_version: dialogues === undefined ? 1 : 2, revision: 7,
    owned_item_ids: [...starterItems, 'framed_show_poster', ...(lake ? ['vintage_figure'] : [])],
    completed_activity_ids: ['davi_show_poster', ...(lake ? ['nataliana_lake_creature'] : [])],
    placements: [{ item_id: 'sofa', room_id: 'living_room', surface_id: 'floor', x: .5, y: .8, order: 3 }],
    ...(dialogues === undefined ? {} : { completed_dialogue_episode_ids: dialogues }),
  };
}

const readSlots = async page => [await readSaveSlot(page), await readSaveSlot(page, 'backup')];

async function action(page, visual, isMobile, label, words = [label], clip) {
  const frame = await visual.labels(words, [label], 'por', { clip });
  await tapOrClick(page, isMobile, frame(label));
}

async function load(page, visual, isMobile, saved) {
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  page.on('console', message => { if (message.type() === 'error') errors.push(message.text()); });
  const body = JSON.stringify(saved);
  await seedSaveSlots(page, { current: body, backup: body });
  const info = await (await getArtifactResource(page, '/build-info.json')).json();
  const response = await getArtifactResource(page, '/' + info.entrypoint.replace(/\.html$/, '.pck'));
  expect(response.ok()).toBe(true);
  const pack = await response.body();
  expect(packedEntryScene(pack)).toBe('shell');
  expect(hasPackedNarrative(pack), 'Packed narrative must match the checked-out runtime').toBe(true);
  await page.goto('/');
  await page.waitForURL('**/' + info.entrypoint);
  await action(page, visual, isMobile, 'Continuar');
  await action(page, visual, isMobile, villageLabel, [villageLabel], decorationHudClip(page));
  expect(await readSlots(page)).toEqual([body, body]);
  return { errors, body };
}

// The compact root cards keep both characters accessible; disclosure reveals
// the independent Davi stories. Each action uses the actual rendered button.
async function expand(page, visual, isMobile) {
  await action(page, visual, isMobile, 'Mais histórias', ['Davi', 'Dona Natalina', 'Mais histórias']);
}

// Result copy and Return sit in the top portion of the centered activity
// stage. Crop the same rendered frame so the patterned background below the
// card cannot obscure the full OCR phrase; retain the real action probe and
// whole-frame attachment from that observation.
function stageHeaderClip(page, depth) {
  const { width, height } = playfield(page);
  const scale = Math.min(width, height) / 360;
  const stageWidth = Math.min(width, Math.ceil(660 * scale));
  const y = Math.max(0, Math.floor((height - 736 * scale) / 2));
  return { x: playfield(page).x + Math.floor((width - stageWidth) / 2), y,
    width: stageWidth, height: Math.min(height - y, Math.ceil(depth * scale)) };
}

function activityBackClip(page) {
  const { width, height } = playfield(page);
  const scale = Math.min(width, height) / 360;
  const stage = stageHeaderClip(page, 90);
  return { x: stage.x + Math.round(20 * scale), y: stage.y + Math.round(19 * scale),
    width: Math.ceil(70 * scale), height: Math.ceil(34 * scale) };
}

async function completeRehearsal(page, visual, isMobile) {
  // The full speech panel, including speaker and action, occupies the bottom
  // of the illustrated stage. Exclude the unrelated poster and header above.
  const area = playfield(page);
  const scale = area.width / 360;
  const height = Math.ceil(260 * scale);
  const inset = Math.floor(26 * scale);
  const clip = portrait ? { x: area.x + inset, y: area.height - Math.ceil(20 * scale) - height,
    width: area.width - 2 * inset, height } : undefined;
  await action(page, visual, isMobile, 'Avançar', ['Davi', 'figurinos', 'Avançar'], clip);
  await action(page, visual, isMobile, 'Avançar', ['Tita', 'Fantasia', 'Avançar'], clip);
  await action(page, visual, isMobile, 'Avançar', ['Roberto', 'refrão', 'Avançar'], clip);
  await action(page, visual, isMobile, 'Concluir', ['Davi', 'começo', 'Concluir'], clip);
}

test('a legacy v1 save unlocks Davi’s two stories and migrates only on explicit dialogue completion',
  async ({ page, visual, isMobile }, info) => {
    const saved = fixture();
    const { errors, body } = await load(page, visual, isMobile, saved);
    await expand(page, visual, isMobile);
    await action(page, visual, isMobile, 'O ensaio', ['O ensaio', 'A emissora do quintal', 'Disponível']);
    expect(await readSlots(page)).toEqual([body, body]);
    await completeRehearsal(page, visual, isMobile);
    const result = await visual.labels(['História concluída', 'Voltar às histórias'], ['Voltar às histórias'], 'por', { clip: () => stageHeaderClip(page, 225), fullFrame: true });
    let committed;
    await expect.poll(async () => {
      committed = JSON.parse(await readSaveSlot(page));
      return committed.revision;
    }).toBe(saved.revision + 1);
    expect(committed).toEqual({
      ...afterSuccessfulMutation(saved), revision: saved.revision + 1, completed_dialogue_episode_ids: [rehearsal],
    });
    expect(await readSaveSlot(page, 'backup')).toBe(body);
    await info.attach('dialogue-commit', { body: visual.lastFrame(), contentType: 'image/png' });
    await tapOrClick(page, isMobile, result('Voltar às histórias'));
    await visual.labels(['Rever', 'O ensaio', 'A emissora do quintal'], [], 'por');
    expect(errors).toEqual([]);
  });

test('a committed dialogue reopens from a v2 save and remains read-only on replay',
  async ({ page, visual, isMobile }) => {
    const saved = fixture({ dialogues: [rehearsal] });
    const { errors, body } = await load(page, visual, isMobile, saved);
    await expand(page, visual, isMobile);
    await action(page, visual, isMobile, 'O ensaio', ['Rever', 'O ensaio']);
    await completeRehearsal(page, visual, isMobile);
    const result = await visual.labels(['História já concluída', 'Voltar às histórias'], ['Voltar às histórias'], 'por', { clip: () => stageHeaderClip(page, 225), fullFrame: true });
    expect(await readSlots(page)).toEqual([body, body]);
    await tapOrClick(page, isMobile, result('Voltar às histórias'));
    await visual.labels(['Rever', 'O ensaio', 'A emissora do quintal'], [], 'por');
    expect(await readSlots(page)).toEqual([body, body]);
    expect(errors).toEqual([]);
  });

test('the cross-character prerequisite remains locked after only one root, through disclosure and rotation',
  async ({ page, visual, isMobile }) => {
    const saved = fixture({ lake: false });
    const { errors, body } = await load(page, visual, isMobile, saved);
    await expand(page, visual, isMobile);
    const words = ['O ensaio', 'A emissora do quintal', 'Antes', 'do lago'];
    const locked = await visual.labels(words, [], 'por');
    // A real tap/click on the disabled story must not open its dialogue.
    await tapOrClick(page, isMobile, locked('A emissora do quintal'));
    await visual.labels(words, [], 'por');
    expect(await readSlots(page)).toEqual([body, body]);
    if (isMobile) await page.setViewportSize({ width: 844, height: 390 });
    else await page.setViewportSize({ width: 1040, height: 640 });
    if (isMobile) await resumePortrait(page);
    const rotated = await visual.labels(['Casa', 'O ensaio'], ['O ensaio'], 'por');
    await tapOrClick(page, isMobile, rotated('O ensaio'));
    await visual.labels(['Davi', 'figurinos', 'Avançar'], [], 'por', { fullFrame: true });
    // Reuse the same full rendered frame for Back's isolated action crop.
    const introduction = await visual.labels(['Voltar'], ['Voltar'], 'por', {
      clip: () => activityBackClip(page), frame: visual.lastFrame(),
    });
    await tapOrClick(page, isMobile, introduction('Voltar'));
    await visual.labels(['Casa', 'O ensaio'], [], 'por');
    expect(await readSlots(page)).toEqual([body, body]);
    expect(errors).toEqual([]);
  });
