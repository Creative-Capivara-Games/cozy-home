// Build independent RGBA layers in the same pixel coordinate system as Mel.
// Run after study.sh layers. No Blender dependency is needed to replay the kit.
import assert from 'node:assert/strict';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { PNG } from 'playwright-core/lib/utilsBundle';

const dir = new URL('../../../build/diorama/', import.meta.url);
const read = name => readFileSync(new URL(name, dir));
const layout = JSON.parse(read('passes/layout.json'));
const { parts, canvas_px: size, axes_px_per_m: axes, origin_px: origin } = layout;
const load = file => PNG.sync.read(read(file + '.png'));
const save = (file, image) => writeFileSync(new URL(file + '.png', dir), PNG.sync.write(image));
const project = xyz => origin.map((v, i) => xyz.reduce((sum, t, k) => sum + axes[k][i] * t, v));
const add = (a, b) => a.map((x, i) => x + b[i]);
const subtract = (a, b) => a.map((x, i) => x - b[i]);
const blank = (width, height) => new PNG({ width, height, fill: true });
mkdirSync(new URL('mel-kit/', dir), { recursive: true });
assert.equal(layout.finish, 'mel');
assert.equal(Object.keys(parts).length, layout.turn_groups ? 35 : 18);

function quarterTurn([x,y], angle) {
  switch (angle) {
    case 90: return [-y,x];
    case -90: return [y,-x];
    case -180:
    case 180: return [-x,-y];
    default: return [x,y];
  }
}

// Positions and radii in the object's local support plane. The shadows are
// soft painted contact patches, never baked into furniture or the floor.
// Local centre and full size of each floor, top or wall contact envelope.
const contacts = {
  cabinet:[[0,0],[1.18,.434]], sofa:[[0,0],[.68,1.62]], floor_lamp:[[0,0],[.376,.376]],
  plant:[[0,0],[.218,.218]], radio:[[0,0],[.42,.14]], books:[[-.288,-.14],[.377,.18]],
  vintage_figure:[[0,0],[.278,.278]], rug:[[0,0],[1.56,2.288]],
  fixed_shelf:[[0,-.042],[1.21,.084]], framed_show_poster:[[0,0],[.76,.97]], clock:[[0,0],[.448,.448]],
};
const feet = (x, y) => [-x, x].flatMap(u => [-y, y].map(v => [u, v, .094, .094, .35]));
const patches = {
  cabinet: [[0, 0, .72, .33, .21], ...feet(.53, .156)],
  sofa: [[0, 0, .46, .98, .24], ...feet(.28, .75)],
  floor_lamp: [[0, 0, .25, .25, .38]],
  plant: [[0, 0, .158, .158, .44]],
  radio: [[0, 0, .29, .13, .36]],
  books: [[-.288, -.146, .24, .127, .32]],
  vintage_figure: [[0, 0, .155, .155, .28]],
};
function contact(part) {
  const spots = patches[part.id];
  if (!spots) return;
  const radius = Math.ceil(Math.max(...spots.map(([x,y,w,h]) =>
    Math.hypot(x,y) + Math.hypot(w,h))) * Math.hypot(axes[0][0], axes[1][0])) + 2;
  const image = blank(2 * radius, 2 * radius);
  for (let i = 0; i < image.data.length; i += 4) {
    const x = ((i/4) % image.width + .5 - radius) / axes[0][0];
    const y = (Math.floor(i/4/image.width) + .5 - radius) / axes[0][1];
    const [u,v] = quarterTurn([(x+y)/2, (x-y)/2], -part.rotation_deg);
    let alpha = 0;
    for (const [a,b,w,h,opacity] of spots) {
      const t = Math.max(0, 1 - ((u-a)/w)**2 - ((v-b)/h)**2);
      alpha += (1-alpha) * opacity * t**2;
    }
    if (alpha > 0) image.data.set([73, 37, 28, Math.round(255*alpha)], i);
  }
  return image;
}

for (const [key, part] of Object.entries(parts)) {
  const {rect_px: [x,y,w,h], anchor_px: anchor} = part;
  const sprite = load('passes/' + key);
  assert.deepEqual([sprite.width, sprite.height], [w,h], key);
  assert.ok(subtract(project(part.anchor_m), anchor).every(n => Math.abs(n) < .002), key);
  const mask = part.paint && load('passes/' + key + '_mask');
  if (mask) assert.deepEqual([mask.width, mask.height], [w,h]);
  let painted = 0, visible = 0;
  for (let i = 0; i < sprite.data.length; i += 4) {
    const a = sprite.data[i+3], col = (i/4) % w, row = Math.floor(i/4/w);
    if (a) visible++;
    if (!col || !row || col === w-1 || row === h-1) assert.equal(a, 0, 'Clipped ' + key);
    if (!mask) continue;
    // Keep the dark Freestyle strokes out of the paintable region.
    const inkGuard = Math.min(1, Math.max(0, (Math.max(...sprite.data.subarray(i,i+3))-99)/31));
    const weight = Math.round(Math.min(a, mask.data[i+3]) * inkGuard);
    mask.data.set([255,255,255,weight], i);
    if (weight > 150) painted++;
  }
  assert.ok(visible > 100);
  part.pivot_px = subtract(anchor, [x,y]);
  if (contacts[part.id]) {
    const [center, extent] = contacts[part.id];
    const angle = ['back','left'].includes(part.surface) ? 0 : part.rotation_deg;
    const rotated = quarterTurn(center,angle);
    assert.deepEqual(quarterTurn(rotated,-angle), center, key + ' contact projection');
    part.contact_m = [rotated, angle % 180 ? extent.toReversed() : extent];
  }
  part.image = key + '.png';
  save('mel-kit/' + key, sprite);
  if (mask) {
    assert.ok(painted > 100 && painted < visible, key + ' paint coverage');
    part.mask = key + '_mask.png';
    save('mel-kit/' + key + '_mask', mask);
  }
  const shadow = contact(part);
  if (shadow) {
    part.contact = key + '_contact.png';
    part.contact_pivot_px = [shadow.width/2, shadow.height/2];
    save('mel-kit/' + key + '_contact', shadow);
  }
  if (parts[part.surface]) part.offset_m = subtract(part.anchor_m, parts[part.surface].anchor_m);
}
if (layout.turn_groups) {
  // Keep grain and lighting while tinting. The master supplies the strokes
  // under these grayscale layers, and holdouts protect the ornaments.
  const room = load('mel-kit/room');
  layout.finishes = {};
  for (const surface of ['left','back','floor']) {
    const image = load('passes/room_' + surface);
    assert.deepEqual([image.width,image.height], [size,size]);
    let count = 0;
    for (let i=0; i<image.data.length; i+=4) {
      const peak = Math.max(room.data[i],room.data[i+1],room.data[i+2]);
      const ink = Math.min(1, Math.max(0, (peak-110)/46));
      const alpha = Math.round(Math.min(image.data[i+3],room.data[i+3]) * ink);
      const light = Math.min(255, Math.round(peak * (surface === 'floor' ? 1.04 : 1.07)));
      image.data.set(alpha ? [light,light,light,alpha] : [0,0,0,0], i);
      if (alpha > 180) count++;
    }
    assert.ok(count > 30000 && count < 400000, surface + ' coverage ' + count);
    layout.finishes[surface] = 'room_' + surface + '.png';
    save('mel-kit/room_' + surface, image);
  }
}
writeFileSync(new URL('mel-kit/layout.json', dir), JSON.stringify(layout, null, 2) + '\n');

// Replay solely from the exported files. Source-over blending uses straight alpha.
function stamp(dst, file, at, pivot, tint) {
  const pixels = PNG.sync.read(read('mel-kit/' + file));
  const [x,y] = subtract(project(at), pivot).map(Math.round);
  const mask = tint && PNG.sync.read(read('mel-kit/' + tint.mask));
  for (let i = 0; i < pixels.data.length; i += 4) {
    const a = pixels.data[i+3]/255;
    if (!a) continue;
    const u = x + (i/4) % pixels.width, v = y + Math.floor(i/4/pixels.width);
    assert.ok(u>=0 && u<size && v>=0 && v<size, 'Outside canvas: ' + file);
    const j = (v*size + u)*4;
    const b = dst.data[j+3]/255*(1-a);
    const paint = mask ? mask.data[i+3]/255 : 0;
    const shade = Math.max(pixels.data[i], pixels.data[i+1], pixels.data[i+2]) / 190;
    for (let k=0; k<3; k++) {
      let value = pixels.data[i+k];
      if (paint) value += paint*(Math.min(255,tint.rgb[k]*shade)-value);
      dst.data[j+k] = Math.round((value*a + dst.data[j+k]*b)/(a+b));
    }
    dst.data[j+3] = Math.round(255*(a+b));
  }
}
// Draw carried pieces immediately after the support at their new location.
// This handles the studied layouts, not general 3D depth sorting.
function proof(name, poses = {}, colors = {}, supports = {}, turned = []) {
  const view = key => parts[turned.includes(key) ? key + "_turn" : key];
  const image = blank(size, size);
  const placed = {};
  function draw(key) {
    const p = view(key);
    const surface = supports[key] ?? p.surface;
    let offset = p.offset_m;
    if (offset && turned.includes(surface)) {
      assert.equal(view(surface).rotation_deg, 90);
      offset = [-offset[1], offset[0], offset[2]];
    }
    const at = placed[key] = poses[key] ?? (offset ? add(placed[surface], offset) : p.anchor_m);
    if (parts[surface]) {
      const [offset, area] = view(surface).top_m;
      const delta = subtract(at, add(placed[surface], offset));
      const [centre, width] = p.contact_m;
      assert.ok(Math.abs(delta[2]) < 1e-6 && area.every((extent, i) =>
        Math.abs(delta[i] + centre[i]) + width[i]/2 <= extent/2 + .0001), 'Unsupported ' + key);
    }
    if (p.contact) stamp(image, p.contact, at, p.contact_pivot_px);
    stamp(image, p.image, at, p.pivot_px, colors[key] && {mask:p.mask, rgb:colors[key]});
    for (const child of layout.proof_order) {
      if ((supports[child] ?? parts[child].surface) === key) draw(child);
    }
  }
  for (const key of layout.proof_order) {
    if (!parts[supports[key] ?? parts[key].surface]) draw(key);
  }
  assert.equal(Object.keys(placed).length, layout.proof_order.length);
  save(name,image);
  return {image, placed};
}
const restored = proof('restored');
const moved = proof('moved', {cabinet:[2.32,2.75,0], plant:[1.25,3.055,1.71],
  vintage_figure:[2.65,2.75,.95]}, {cabinet:[239,190,88], plant:[85,170,162]},
  {plant:'fixed_shelf', vintage_figure:'cabinet'});
assert.ok(subtract(moved.placed.radio, restored.placed.radio)
  .every((n,i) => Math.abs(n-[-.3,-.13,0][i]) < 1e-6));
assert.throws(() => proof('invalid', {plant:[2.94,2.88,.98]}), /Unsupported plant/);
assert.throws(() => proof('invalid', {plant:[3.25,2.88,.95]}), /Unsupported plant/);
// Swap the two large furniture locations and check a rigid quarter turn.
const turn = proof('turned', {cabinet:[.42,1.6,0], sofa:[2.43,2.7,0]},
  {}, {}, ['cabinet','radio','sofa']);
for (const key of ['radio','plant']) {
  const [dx,dy,dz] = parts[key].offset_m;
  assert.deepEqual(subtract(turn.placed[key], turn.placed.cabinet).map(x => x.toFixed(5)),
    [-dy,dx,dz].map(x => x.toFixed(5)));
}
const reference = load('mel');
assert.deepEqual([reference.width, reference.height], [size,size]);
let error = 0, count = 0;
for (let i=0; i<reference.data.length; i+=4) {
  if (reference.data[i+3] < 250) continue;
  for (let k=0;k<3;k++) error += Math.abs(reference.data[i+k]-restored.image.data[i+k]);
  count++;
}
const mae = error/(count*3);
console.log('Opaque reference pixels:', count, 'Mean absolute channel difference:', mae.toFixed(2));
assert.ok(count > size*size*.5 && mae < 18, 'Inspect isolated geometry and anchor alignment');
