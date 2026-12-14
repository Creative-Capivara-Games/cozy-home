import assert from 'node:assert/strict';
import { existsSync } from 'node:fs';

const episodePath = 'scripts/domain/episode_definition.gd';
export const hasNarrative = existsSync(new URL('../../' + episodePath, import.meta.url));

// Called only after packedEntryScene validated the standalone unencrypted PCK
// directory. Match an exact resource or its remap, not arbitrary packed bytes.
export function hasPackedNarrative(pack) {
  let cursor = Number(pack.readBigUInt64LE(32));
  const count = pack.readUInt32LE(cursor);
  cursor += 4;
  let found = false;
  for (let index = 0; index < count; index++) {
    const pathBytes = pack.readUInt32LE(cursor);
    cursor += 4;
    const path = pack.toString('utf8', cursor, cursor + pathBytes)
      .replace(/\0+$/, '').replace(/^res:\/\//, '');
    if (path === episodePath || path === episodePath + '.remap') found = true;
    cursor += pathBytes + 36;
  }
  assert(cursor <= pack.length, 'Expected the verified Godot pack directory');
  return found;
}

// A mutation writes the selected runtime's exact schema. Legacy input fixtures
// and read-only assertions deliberately continue to use schema-v1 bytes.
export function afterSuccessfulMutation(save, narrative = hasNarrative) {
  return narrative ? { ...save, schema_version: 2, completed_dialogue_episode_ids: [] } : save;
}
