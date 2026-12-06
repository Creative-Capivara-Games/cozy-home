import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';
import { packedEntryScene, packedShellLocale } from '../../tools/hosting/entry-scene.mjs';

const artifact = fileURLToPath(new URL('../../tools/hosting/artifact.mjs', import.meta.url));
const bootstrap = 'scenes/shell/bootstrap.tscn';
const shell = 'scenes/shell/game_shell.tscn';
const env = { ...process.env, WEB_COMMIT: 'a'.repeat(40), WEB_RUN_ID: '10', WEB_RUN_ATTEMPT: '1', WEB_PR: '1' };

function uint32(value) {
  const bytes = Buffer.alloc(4);
  bytes.writeUInt32LE(value);
  return bytes;
}

function fixturePack(entryScene, extraFiles = []) {
  const name = Buffer.from('application/run/main_scene');
  const path = Buffer.from('res://' + entryScene);
  const value = Buffer.concat([uint32(4), uint32(path.length), path, Buffer.alloc((4 - path.length % 4) % 4)]);
  const config = Buffer.concat([Buffer.from('ECFG'), uint32(1), uint32(name.length), name, uint32(value.length), value]);
  const entries = [
    ['project.binary', config],
    [entryScene + '.remap', Buffer.from('scene fixture')],
    ...extraFiles.map(file => [file, Buffer.from('extra fixture')]),
  ];
  const header = Buffer.alloc(112);
  header.write('GDPC');
  header.writeUInt32LE(4, 4);
  header.writeUInt32LE(2, 20);
  header.writeBigUInt64LE(BigInt(header.length), 24);
  let offset = 0;
  const directory = entries.map(([file, data]) => {
    const nameBytes = Buffer.from(file);
    const entry = Buffer.alloc(36);
    entry.writeBigUInt64LE(BigInt(offset), 0);
    entry.writeBigUInt64LE(BigInt(data.length), 8);
    offset += data.length;
    return Buffer.concat([uint32(nameBytes.length), nameBytes, entry]);
  });
  header.writeBigUInt64LE(BigInt(header.length + offset), 32);
  return Buffer.concat([header, ...entries.map(([, data]) => data), uint32(entries.length), ...directory]);
}

test('identifies the supported packed entry scenes', () => {
  assert.equal(packedEntryScene(fixturePack(bootstrap)), 'bootstrap');
  assert.equal(packedEntryScene(fixturePack(shell)), 'shell');
});

test('rejects unknown, ambiguous and non-runtime packed scenes', () => {
  assert.throws(() => packedEntryScene(fixturePack('other.tscn')), /Unsupported packed entry scene/);
  assert.throws(() => packedEntryScene(fixturePack(shell, [bootstrap + '.remap'])), /second entry scene/);
  assert.throws(() => packedEntryScene(fixturePack(shell, ['experiments/concept.png'])), /Non-runtime resource/);
  assert.throws(() => packedEntryScene(fixturePack(shell, ['tests/fixture.tscn'])), /Non-runtime resource/);
  assert.throws(() => packedEntryScene(fixturePack(bootstrap).subarray(0, -1)), /Invalid pack path length/);
});

test('requires the Portuguese shell and first-slice content to ship together', () => {
  const english = 'content/ui/shell.en.po';
  const portuguese = 'content/ui/shell.pt_BR.po';
  const catalog = 'content/first_slice.tres';
  assert.equal(packedShellLocale(fixturePack(shell, [english])), 'en');
  for (const path of [catalog, catalog + '.remap']) {
    assert.equal(packedShellLocale(fixturePack(shell, [portuguese, path])), 'pt_BR');
  }
  for (const paths of [[], [english, portuguese, catalog]]) {
    assert.throws(() => packedShellLocale(fixturePack(shell, paths)), /exactly one supported shell catalog/);
  }
  for (const paths of [[portuguese], [english, catalog]]) {
    assert.throws(() => packedShellLocale(fixturePack(shell, paths)), /must ship together/);
  }
});

test('trusted verifier rejects relabeling a shell artifact as bootstrap even with a matching manifest', t => {
  // The verifier has no project or preset from the build checkout.
  const cwd = mkdtempSync(join(tmpdir(), 'cozy-home-artifact-'));
  t.after(() => rmSync(cwd, { recursive: true, force: true }));
  const web = join(cwd, 'build', 'web');
  mkdirSync(web, { recursive: true });
  for (const file of ['index.html', 'index.js', 'index.png', 'index.audio.worklet.js', 'index.audio.position.worklet.js']) {
    writeFileSync(join(web, file), 'fixture\n');
  }
  writeFileSync(join(web, 'index.pck'), fixturePack(shell));
  writeFileSync(join(web, 'index.wasm'), Buffer.from([0, 97, 115, 109, 1, 0, 0, 0]));
  const run = action => spawnSync(process.execPath, [artifact, action], { cwd, env, encoding: 'utf8' });
  const prepared = run('prepare');
  assert.equal(prepared.status, 0, prepared.stderr);
  const verified = run('verify');
  assert.equal(verified.status, 0, verified.stderr);
  const infoPath = join(web, 'build-info.json');
  const info = JSON.parse(readFileSync(infoPath, 'utf8'));
  assert.equal(info.scene, 'shell');

  const manifestPath = join(cwd, 'build', 'hosting-sha256.txt');
  const manifest = readFileSync(manifestPath, 'utf8');
  const altered = JSON.stringify({ ...info, scene: 'bootstrap' }) + '\n';
  writeFileSync(infoPath, altered);
  const digest = createHash('sha256').update(altered).digest('hex');
  writeFileSync(manifestPath, manifest.replace(/^[a-f0-9]{64}(?=  build-info\.json)/, digest));
  const rejected = run('verify');
  assert.notEqual(rejected.status, 0);
  assert.match(rejected.stderr, /scene: 'bootstrap'/);
  assert.match(rejected.stderr, /scene: 'shell'/);
});
