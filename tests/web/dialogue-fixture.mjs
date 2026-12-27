import { playfield, portrait } from './portrait-fixture.mjs';
import assert from 'node:assert/strict';
import { existsSync } from 'node:fs';
import { tapOrClick } from './canvas-input.mjs';

const presenterPath = 'scenes/ui/dialogue_presenter.tscn';
export const hasDialogue = existsSync(new URL('../../' + presenterPath, import.meta.url));

// The packedEntryScene verifier has already checked the standalone pack and
// directory, including remaps and exclusion of non-runtime resources. Read the
// exact resource path, not arbitrary bytes or the displayed character name.
// The trusted host can verify an older artifact from a newer main.
export function hasPackedDialogue(pack) {
  const directory = Number(pack.readBigUInt64LE(32));
  const count = pack.readUInt32LE(directory);
  let cursor = directory + 4;
  let found = false;
  for (let index = 0; index < count; index++) {
    const pathBytes = pack.readUInt32LE(cursor);
    cursor += 4;
    const path = pack.toString('utf8', cursor, cursor + pathBytes)
      .replace(/\0+$/, '').replace(/^res:\/\//, '');
    if (path === presenterPath || path === presenterPath + '.remap') found = true;
    cursor += pathBytes + 36;
  }
  assert(cursor <= pack.length, 'Expected the verified Godot pack directory');
  return found;
}

export function speechPanelClip(page) {
  // The full speech panel, including speaker and action, occupies the bottom
  // of the illustrated stage. Exclude the unrelated poster and header above.
  const area = playfield(page);
  const scale = area.width / 360;
  const height = Math.ceil(260 * scale);
  const inset = Math.floor(26 * scale);
  return portrait ? { x: area.x + inset, y: area.height - Math.ceil(20 * scale) - height,
    width: area.width - 2 * inset, height } : undefined;
}

// CH-10 uses the shared, vertically expanding stage. Observe the action in
// its bottom region; derive the geometry from the actual canvas for safe areas.
export async function dialogueActionClip(page) {
  const { x, y, width, height } = await page.locator('canvas').boundingBox();
  const scale = Math.min(width, height) / 360;
  const stageWidth = Math.min(width - 24 * scale, 660 * scale);
  const stageHeight = Math.min(height - 20 * scale, 736 * scale);
  const depth = Math.min(stageHeight, 100 * scale);
  const clipWidth = Math.floor(stageWidth * 0.84);
  return { x: Math.ceil(x + (width - clipWidth) / 2),
    y: Math.floor(y + (height + stageHeight) / 2 - depth),
    width: clipWidth, height: Math.ceil(depth) };
}

export async function advanceSetup(page, visual, isMobile) {
  if (!hasDialogue) return;
  const first = await visual.labels(['Avançar'], ['Avançar'], 'por', {
    clip: () => dialogueActionClip(page),
  });
  await tapOrClick(page, isMobile, first('Avançar'));
}
