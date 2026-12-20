import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, resolve } from 'node:path';

const read = path => readFileSync(new URL(path, import.meta.url), 'utf8');
const root = '../../../';
const art = root + 'assets/art/v02/';
const proofs = root + 'art/room/';
const icons = root + 'assets/ui/icons/';
const inside = svg => svg.slice(svg.indexOf('>') + 1, svg.lastIndexOf('</svg>'));
const master = inside(read(proofs + 'portrait.svg'));
const end = master.indexOf('<g id="furnishing-proof">');
if (end < 0) throw Error('Check room master structure');
const parts = {
  architecture: master.slice(0, end),
  license: read(icons + 'LICENSE'),
  village: 'data:image/svg+xml;base64,' + Buffer.from(read(art + 'village.svg')).toString('base64')
};
const furniture = {
  fixed_shelf: [161, 62, 46, 12, 'Prateleira'],
  cabinet: [167, 116, 50, 36, 'Armário'],
  plant: [171, 86, 22, 32, 'Planta'],
  sofa: [74, 125.86, 68, 34, 'Sofá'],
  floor_lamp: [46.6, 110.1, 22, 54, 'Luminária']
};
parts.furniture = Object.entries(furniture).map(([key, [x,y,w,h]]) => {
  const mask = key === 'sofa' ? inside(read(art + 'sofa_mask.svg')).replace('fill="white"', 'class="upholstery"') : '';
  return '<g id="' + key + '" transform="translate(' + x + ' ' + y + ')">' +
    '<g id="icon-' + key + '">' + mask + inside(read(art + key + '.svg')) + '</g>' +
    '<rect class="outline" x="-2" y="-2" rx="4" width="' + (w+4) + '" height="' + (h+4) + '"/></g>';
}).join('');
parts.items = JSON.stringify(furniture);
for (const id of ['sliders-horizontal','check','plus','minus','arrow-left','archive','rotate-ccw']) {
  parts[id] = read(icons + id + ".svg").replaceAll("\n"," ").replace('#ffffff', 'currentColor').replace('<svg', '<svg aria-hidden="true"');
}
const fill = (name, values) => read(name).replace(/{{([\w-]+)}}/g, (_, key) => {
  if (!(key in values)) throw Error('Missing ' + key);
  return values[key];
});
const board = {screen: JSON.stringify(fill('screen.html', parts)).replaceAll('<', '\\u003c')};
for (const w of [320,390]) {
  const path = new URL(proofs + 'proofs/room' + w + '.png', import.meta.url);
  board['proof' + w] = 'data:image/png;base64,' + readFileSync(path).toString('base64');
}
const output = process.argv[2] ? resolve(process.argv[2]) : fileURLToPath(new URL(root+'build/Cozy-Home-UI.html',import.meta.url));
mkdirSync(dirname(output), { recursive:true });
writeFileSync(output, fill('board.html', board));
console.log(output);
