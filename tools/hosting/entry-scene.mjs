import assert from 'node:assert/strict';

const scenes = new Map([
  ['res://scenes/shell/bootstrap.tscn', 'bootstrap'],
  ['res://scenes/shell/game_shell.tscn', 'shell'],
]);

// Read the pinned Godot 4.7.2 standalone Web pack as data. Only the unencrypted
// v4 directory and the ECFG String setting for the entry scene are needed.
export function packedEntryScene(pack) {
  assert(pack.length >= 112 && pack.toString('ascii', 0, 4) === 'GDPC', 'Invalid Godot pack header');
  assert.equal(pack.readUInt32LE(4), 4, 'Unsupported Godot pack format');
  assert.equal(pack.readUInt32LE(20), 2, 'Expected a standalone unencrypted Godot pack');

  const fileBase = Number(pack.readBigUInt64LE(24));
  const directory = Number(pack.readBigUInt64LE(32));
  assert(fileBase >= 112 && fileBase <= directory && directory <= pack.length - 4, 'Invalid pack offsets');
  const files = new Map();
  const count = pack.readUInt32LE(directory);
  let cursor = directory + 4;
  assert(count <= (pack.length - cursor) / 44, 'Invalid pack entry count');

  for (let i = 0; i < count; i++) {
    assert(cursor + 4 <= pack.length, 'Truncated pack directory');
    const pathBytes = pack.readUInt32LE(cursor);
    cursor += 4;
    assert(pathBytes > 0 && cursor + pathBytes + 36 <= pack.length, 'Invalid pack path length');
    const path = pack.toString('utf8', cursor, cursor + pathBytes)
      .replace(/\0+$/, '').replace(/^res:\/\//, '');
    cursor += pathBytes;
    const offset = fileBase + Number(pack.readBigUInt64LE(cursor));
    const length = Number(pack.readBigUInt64LE(cursor + 8));
    const flags = pack.readUInt32LE(cursor + 32);
    cursor += 36;
    assert(flags === 0 && offset <= directory && length <= directory - offset, 'Unsupported pack entry');
    assert(path && !/[\\\0]/.test(path) && path.split('/').every(part => part && part !== '.' && part !== '..'),
      'Invalid resource path');
    assert(!files.has(path), 'Duplicate packed resource');
    assert(!/^(?:experiments|tests)\//.test(path), 'Non-runtime resource in Web export');
    files.set(path, pack.subarray(offset, offset + length));
  }

  assert(!files.has('override.cfg') && !files.has('project.godot'), 'Unexpected project settings override');
  const config = files.get('project.binary');
  assert(config?.length >= 8 && config.toString('ascii', 0, 4) === 'ECFG', 'Missing binary project settings');
  const mainKey = 'application/run/main_scene';
  const properties = config.readUInt32LE(4);
  let mainScene;
  cursor = 8;
  assert(properties <= (config.length - cursor) / 8, 'Invalid project settings count');

  for (let i = 0; i < properties; i++) {
    assert(cursor + 4 <= config.length, 'Truncated project settings');
    const keyLength = config.readUInt32LE(cursor);
    cursor += 4;
    assert(cursor + keyLength + 4 <= config.length, 'Invalid project setting name');
    const key = config.toString('utf8', cursor, cursor + keyLength);
    cursor += keyLength;
    const valueLength = config.readUInt32LE(cursor);
    cursor += 4;
    assert(cursor + valueLength <= config.length, 'Invalid project setting value');
    assert(!key.startsWith(mainKey + '.'), 'Unexpected entry-scene override');
    if (key === mainKey) {
      assert(mainScene === undefined && valueLength >= 8 && config.readUInt32LE(cursor) === 4,
        'Expected one String entry scene');
      const size = config.readUInt32LE(cursor + 4);
      assert(size > 0 && valueLength === 8 + Math.ceil(size / 4) * 4, 'Invalid entry scene length');
      mainScene = config.toString('utf8', cursor + 8, cursor + 8 + size);
    }
    cursor += valueLength;
  }

  assert(scenes.has(mainScene), 'Unsupported packed entry scene');
  const otherScene = mainScene.endsWith('/bootstrap.tscn') ? 'game_shell' : 'bootstrap';
  const otherResource = `scenes/shell/${otherScene}.tscn`;
  assert(!files.has(otherResource) && !files.has(otherResource + '.remap'), 'Unexpected second entry scene');
  const resource = mainScene.slice('res://'.length);
  assert(files.has(resource) || files.has(resource + '.remap'), 'Packed entry scene is missing');
  return scenes.get(mainScene);
}
