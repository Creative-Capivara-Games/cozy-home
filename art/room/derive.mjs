// The master uses room coordinates, including the negative ceiling Y.
// Keep this a bounded extractor for the five named top-level SVG groups.
import assert from 'node:assert/strict';
import { readFileSync, writeFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { fileURLToPath } from 'node:url';

const svg = new URL('portrait.svg', import.meta.url);
const dir = new URL('../../assets/art/v02/', import.meta.url);
const digest = text => createHash('sha256').update(text).digest('hex');
const master = readFileSync(svg, 'utf8');
assert.match(master, /viewBox="0 -220 240 620"/);
assert.doesNotMatch(master, /<(?:script|image|foreignObject|style|!DOCTYPE)\b|href=|url\(/i);
const groups = [...master.matchAll(/^<g id="([-a-z]+)"/gm)];
assert.deepEqual(groups.map(m => m[1]), ['wall-base','wall-detail','ceiling','floor','furnishing-proof']);
const [base, wall, ceiling, floor, furniture] = groups.map((m,i) => {
  const group = master.slice(m.index, groups[i+1]?.index ?? master.indexOf('</svg>')).trim();
  assert.equal(group.match(/<g\b/g).length, group.match(/<\/g>/g).length, m[1]);
  return group;
});
assert.match(base, /fill="#ffedcb"/);
const mask = base.replace('fill="#ffedcb"', 'fill="white"');
// These two full-bleed masks are solid rectangles. Godot can draw them
// directly without importing two more 4x textures.
function splitPlane(group, y, height) {
  const rect = group.match(/<rect x="0" y="(-?\d+)" width="240" height="(\d+)" fill="(#[a-f0-9]{6})"\/>/);
  assert.ok(rect, 'Missing solid base');
  assert.deepEqual(rect.slice(1, 3).map(Number), [y, height]);
  return { detail: group.replace(rect[0] + '\n', ''), color: rect[3] };
}
const overhead = splitPlane(ceiling, -220, 220);
const boards = splitPlane(floor, 127, 273);
export const finishes = { ceiling: overhead.color, floor: boards.color };
const wrap = (h, y, body, density = 4) =>
  `<svg xmlns="http://www.w3.org/2000/svg" width="${240*density}" height="${h*density}" viewBox="0 0 240 ${h}">
${y ? '<g transform="translate(0 '+(-y)+')">\n'+body+'\n</g>' : body}
</svg>\n`;
const layers = new Map([
  ['ceiling.svg', wrap(220, -220, overhead.detail)],
  ['wall_mask.svg', wrap(180, 0, mask)],
  ['wall.svg', wrap(180, 0, wall)],
  ['floor.svg', wrap(273, 127, boards.detail)],
  ['living_room.svg', wrap(180, 0, [base,wall,ceiling,floor,furniture].join('\n'), 3)],
]);

export function checkRoom() {
  const manifest = JSON.parse(readFileSync(new URL('manifest.json', dir)));
  assert.equal(manifest.roomMaster.sha256, digest(master), 'Inspect master changes before recording a new hash');
  for (const [name, body] of layers) {
    assert.equal(readFileSync(new URL(name, dir),'utf8') === body, true, name+' drifted from portrait.svg');
    const entry = manifest.assets.find(e => e.file === name);
    assert.equal(entry.source, 'art/room/portrait.svg');
    assert.equal(entry.sha256, digest(body), name);
  }
  assert.equal(mask.replace('fill="white"', 'fill="#ffedcb"'), base);
  assert.match(wall, /x="19" y="18" width="46" height="43"/);
  const room = readFileSync(new URL('../../scripts/domain/room_definition.gd', import.meta.url), 'utf8');
  for (const [plane, color] of Object.entries(finishes)) {
    assert.ok(room.includes(plane + '_color := Color("' + color + '")'), plane + ' finish differs from master');
  }
  console.log('Registered room master and five derivatives verified.');
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  if (process.argv[2] === '--write') {
    console.log('Master', digest(master));
    for (const [name, body] of layers) {
      writeFileSync(new URL(name, dir), body);
      console.log(name, digest(body));
    }
  } else checkRoom();
}
