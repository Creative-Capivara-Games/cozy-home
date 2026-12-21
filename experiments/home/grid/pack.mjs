// Single-file study for local evaluation, separate from CI and Hosting.
import { readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { gzipSync } from 'node:zlib';
import assert from 'node:assert/strict';

const [, , directory, destination] = process.argv;
assert(directory && destination, 'Usage: node pack.mjs WEB_DIR STUDY.html');
const read = name => readFileSync(join(directory, 'index.' + name));
const compressed = name => gzipSync(read(name)).toString('base64');
const loader = `
const studyBundle = {
  'index.wasm': '${compressed("wasm")}',
  'index.pck': '${compressed("pck")}',
};
async function studyFile(file) {
  const encoded = studyBundle[file];
  if (!encoded) throw Error('Missing study resource ' + file);
  const value = atob(encoded);
  const array = new Uint8Array(value.length);
  for (let i = 0; i < value.length; i++) array[i] = value.charCodeAt(i);
  const stream = new Blob([array]).stream().pipeThrough(new DecompressionStream('gzip'));
  const type = file.endsWith('wasm') ? 'application/wasm' : 'application/octet-stream';
  return new Response(stream, { headers: {'Content-Type': type} });
}
`;
let engine = read('js').toString().replace('return fetch(file).then', 'return studyFile(file).then');
assert(engine.includes('return studyFile(file).then'));
// The local file has no service worker origin.
engine = engine.replace('if("serviceWorker"in navigator){', 'if(location.protocol!=="file:" && "serviceWorker"in navigator){');
for (const name of ['audio.worklet.js', 'audio.position.worklet.js']) {
  const url = 'data:text/javascript;base64,' + read(name).toString('base64');
  engine = engine.replace('return `\${loadPath}.' + name + '`;', 'return "' + url + '";');
  assert(engine.includes(url));
}
const html = read('html').toString()
  .replaceAll('src="index.png"', 'src="data:image/png;base64,' + read('png').toString('base64') + '"')
  .replace('const engine = new Engine(', 'GODOT_CONFIG.persistentPaths = []; const engine = new Engine(')
  .replace('<script src="index.js"></script>', () => '<script>' + loader + engine + '</script>');
assert(html.includes('studyBundle'));
writeFileSync(destination, html, {flag: 'wx'});
