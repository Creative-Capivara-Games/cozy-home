import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { lstatSync, mkdirSync, readFileSync, readdirSync, renameSync, writeFileSync } from 'node:fs';
import { packedEntryScene } from './entry-scene.mjs';

const web = 'build/web';
const manifestPath = 'build/hosting-sha256.txt';
const exportFiles = [
  'index.audio.position.worklet.js',
  'index.audio.worklet.js',
  'index.html',
  'index.js',
  'index.pck',
  'index.png',
  'index.wasm',
];

function sha256(data) {
  return createHash('sha256').update(data).digest('hex');
}

function readFile(path) {
  const entry = lstatSync(path);
  assert(entry.isFile() && entry.size > 0, `Expected nonempty regular file: ${path}`);
  return readFileSync(path);
}

function directory(path, expectedEntries) {
  assert(lstatSync(path).isDirectory(), `Expected directory: ${path}`);
  assert.deepEqual(readdirSync(path).sort(), [...expectedEntries].sort(), `Unexpected entries in ${path}`);
}

function checksums(root, names) {
  return names.map(name => `${sha256(readFile(`${root}/${name}`))}  ${name}\n`).join('');
}

function releasePath(checksum) {
  return `versions/${checksum}`;
}

function indexHtml(entrypoint) {
  return '<!doctype html>\n<meta charset="utf-8">\n<title>Cozy Home</title>\n' +
    `<meta http-equiv="refresh" content="0;url=./${entrypoint}">\n` +
    `<a href="./${entrypoint}">Open Cozy Home</a>\n`;
}

function metadata(contentChecksum, scene) {
  const { WEB_COMMIT, WEB_RUN_ID, WEB_RUN_ATTEMPT, WEB_PR = '' } = process.env;
  assert.match(WEB_COMMIT ?? '', /^[a-f0-9]{40}$/);
  assert.match(WEB_RUN_ID ?? '', /^[1-9][0-9]*$/);
  assert.match(WEB_RUN_ATTEMPT ?? '', /^[1-9][0-9]*$/);
  assert.match(WEB_PR, /^(?:[1-9][0-9]*)?$/);
  return {
    commit: WEB_COMMIT,
    runId: WEB_RUN_ID,
    runAttempt: WEB_RUN_ATTEMPT,
    pr: WEB_PR || null,
    scene,
    contentChecksum,
    entrypoint: `${releasePath(contentChecksum)}/index.html`,
  };
}

function verify() {
  directory(web, ['index.html', 'build-info.json', 'versions']);
  const info = JSON.parse(readFile(`${web}/build-info.json`));
  assert.match(info.contentChecksum ?? '', /^[a-f0-9]{64}$/);
  const version = releasePath(info.contentChecksum);
  directory(`${web}/versions`, [info.contentChecksum]);
  directory(`${web}/${version}`, exportFiles);
  const pack = readFile(`${web}/${version}/index.pck`);
  assert.deepEqual(info, metadata(info.contentChecksum, packedEntryScene(pack)));
  assert.equal(sha256(checksums(`${web}/${version}`, exportFiles)), info.contentChecksum);
  assert.equal(readFile(`${web}/index.html`).toString(), indexHtml(info.entrypoint));
  const manifest = checksums(web, ['build-info.json', 'index.html', ...exportFiles.map(name => `${version}/${name}`)]);
  assert.equal(readFile(manifestPath).toString(), manifest);
  assert(WebAssembly.validate(readFile(`${web}/${version}/index.wasm`)), 'Invalid WebAssembly');
  console.log(`Verified hosting artifact ${sha256(manifest)} for ${info.commit}`);
}

if (process.argv[2] === 'prepare') {
  directory(web, exportFiles);
  const archived = 'build/web-export';
  const scene = packedEntryScene(readFile(`${web}/index.pck`));
  const info = metadata(sha256(checksums(web, exportFiles)), scene);
  renameSync(web, archived);
  mkdirSync(`${web}/versions`, { recursive: true });
  const version = releasePath(info.contentChecksum);
  renameSync(archived, `${web}/${version}`);
  writeFileSync(`${web}/build-info.json`, JSON.stringify(info, null, 2) + '\n');
  writeFileSync(`${web}/index.html`, indexHtml(info.entrypoint));
  writeFileSync(manifestPath, checksums(web, [
    'build-info.json', 'index.html', ...exportFiles.map(name => `${version}/${name}`),
  ]));
} else {
  assert.equal(process.argv[2], 'verify', 'Use prepare or verify');
}
verify();
