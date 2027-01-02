import {readFileSync, writeFileSync, readdirSync, mkdirSync} from 'node:fs';
import assert from 'node:assert/strict';

const frames = new URL('frames/', import.meta.url);
const out = new URL('../../../build/', import.meta.url);
const source = readFileSync(new URL('index.html', import.meta.url),'utf8');
const images = {};
for (const file of readdirSync(frames).sort()) {
  if (!file.endsWith('.png')) continue;
  const key = file.replace(/^phone-/, '').slice(0,-4);
  const bytes = readFileSync(new URL(file, frames));
  assert.deepEqual([bytes.readUInt32BE(16), bytes.readUInt32BE(20)],
    key.startsWith('small-') ? [320,568] : [390,844]);
  assert(source.includes(JSON.stringify(key)), file);
  images[key]='data:image/png;base64,'+bytes.toString('base64');
}
assert(source.includes('const assets = {};'));
mkdirSync(out,{recursive:true});
writeFileSync(new URL('Vila-do-Ipe-UI.html',out),
  source.replace('const assets = {};',()=> 'const assets = '+JSON.stringify(images)+';'));
