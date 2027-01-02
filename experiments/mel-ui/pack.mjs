// Standalone design review. Read only the approved project's own layer kit.
import {readFileSync, writeFileSync, mkdirSync} from 'node:fs';
import {strict as assert} from 'node:assert';

const build = new URL('../../build/', import.meta.url);
const kit = new URL('diorama/mel-kit/', build);
const layout = JSON.parse(readFileSync(new URL('layout.json', kit)));
assert.equal(layout.finish, 'mel');
assert.equal(layout.canvas_px, 1200);
const data = {};
const png = name => 'data:image/png;base64,' + readFileSync(new URL(name,kit)).toString('base64');
for (const name of ['room','fixed_shelf','vintage_figure','clock','books','rug','rug_turn',
                    'sofa','sofa_turn','plant','cabinet']) {
  const p = layout.parts[name];
  const [x,y] = p.anchor_px;
  data[name] = {x,y,pivot:p.pivot_px, image:png(p.image)};
  if (name.startsWith('sofa')) data[name].mask = png(p.mask);
  if (p.contact) Object.assign(data[name],{shadow:png(p.contact), offset:p.contact_pivot_px});
}
const src = readFileSync(new URL('review.html',import.meta.url),'utf8');
assert(src.includes('/* LAYERS */'));
mkdirSync(build,{recursive:true});
writeFileSync(new URL('Mel-3D.html',build), src.replace('/* LAYERS */',JSON.stringify(data)));
