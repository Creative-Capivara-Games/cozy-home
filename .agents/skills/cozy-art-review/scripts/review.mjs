import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';

import { checkRoom, finishes } from '../../../../art/room/derive.mjs';

checkRoom();
const dir = 'assets/art/v02/';
const read = file => readFileSync(file, 'utf8');
const manifest = JSON.parse(read(dir + 'manifest.json'));
const catalog = read('content/first_slice.tres');
const palette = read('scripts/domain/paint_palette.gd');
const layers = new Map();
const cast = [];
assert.equal(manifest.version, 1);
for (const field of ['origin', 'license', 'tool', 'recipe']) assert.ok(manifest[field], field);
for (const reference of manifest.references) read(reference);
assert.deepEqual(manifest.assets.map(a => a.file).sort(), readdirSync(dir).filter(f => f.endsWith('.svg')).sort(),
  'Every illustration must appear exactly once in the manifest');

for (const { file, pixels, logical, density, pivot, item, role, speaker, name, status, sha256 } of manifest.assets) {
  const source = read(dir + file);
  assert.equal(createHash('sha256').update(source).digest('hex'), sha256, file + ' changed since review');
  assert.ok(role && ['draft', 'approved', 'rejected'].includes(status), file);
  assert.doesNotMatch(source, /<(?:script|image|foreignObject|style|!DOCTYPE)\b|\bon\w+=|href=["'](?!#)|url\((?!#)/i, file);
  const header = source.match(/^<svg [^>]+>/)?.[0];
  const [w, h] = logical;
  assert.ok(header?.includes('width="' + pixels[0] + '"') && header.includes('height="' + pixels[1] + '"')
    && header.includes('viewBox="0 0 ' + w + ' ' + h + '"'), file + ' framing');
  assert.deepEqual(pixels, [w * density, h * density], file + ' non-uniform scale');
  assert.ok(source.trimEnd().endsWith('</svg>'), file);
  const body = source.slice(header.length, source.lastIndexOf('</svg>'));
  layers.set(file.slice(0, -4), body);
  if (role === 'furnishing') {
    const geometry = catalog.split('id="' + item + '_geometry"]')[1]?.split('[sub_resource')[0];
    assert.ok(geometry?.includes('visual_bounds = Rect2(0, 0, ' + w + ', ' + h + ')'), file + ' bounds');
    assert.ok(geometry.includes('pivot = Vector2(' + pivot.join(', ') + ')'), file + ' pivot');
    assert.equal(density, 4, file);
    assert.ok(catalog.includes(dir + file), file);
  } else if (role === 'portrait') {
    assert.ok(read('content/narrative/npcs/' + speaker + '.tres').includes(dir + file), file + ' speaker');
    assert.deepEqual(logical, [100, 100], file);
    assert.ok(name && !/[<>&]/.test(name), file + ' name');
    cast.push({ name, body });
  }
}
const layer = key => {
  assert.ok(layers.has(key), 'Missing layer ' + key);
  return layers.get(key);
};
const original = {
  fixed_shelf: '#fcc481', cabinet: '#629e90', plant: '#ed806d', floor_lamp: '#e6b866', sofa: '#ed806d',
};
function paint(key, color = original[key]) {
  const mask = layer(key + '_mask');
  assert.ok(palette.includes(color), key);
  assert.match(mask, /fill="white"/, key);
  assert.doesNotMatch(mask, /fill="(?!white"|none")/, key);
  const entry = id => manifest.assets.find(a => a.file === id + '.svg');
  assert.deepEqual(entry(key).pixels, entry(key + '_mask').pixels, key);
  assert.deepEqual(entry(key).logical, entry(key + '_mask').logical, key);
  return mask.replaceAll('fill="white"', 'fill="' + color + '"') + layer(key);
}
const plane = (key, h, color) =>
  '<rect width="240" height="' + h + '" fill="' + color + '"/>' + layer(key);
assert.match(layer('wall_mask'), /x="0" y="0" width="240" height="127"/);
assert.match(layer('wall'), /translate\(0 27\)">\s*<rect x="19" y="18" width="46" height="43"/, 'Window sill must be at y=88');
mkdirSync('build', { recursive: true });
const at = (x, y, body) => '<g transform="translate(' + x + ' ' + y + ')">' + body + '</g>';
const room = [
  paint('wall', '#ffedcb'), at(0, 127, plane('floor', 273, finishes.floor)), at(161, 62, paint('fixed_shelf')),
  at(175, 46, layer('vintage_figure')), at(107, 45, layer('framed_show_poster_r2')),
  at(183, 116, paint('cabinet')), at(39, 114, paint('plant')), at(155, 92, paint('floor_lamp')), at(81, 118, paint('sofa')),
].join('');
const labels=[['01','Sofá','1,79 × 0,89 m'],['02','Assento','0,42 m do piso'],['03','Janela','1,21 × 1,13 m'],['04','Peitoril','1,03 m do piso'],['05','Luminária','1,42 m de altura'],['06','Prateleira','1,71 m do piso'],['07','Vaso com planta','0,84 m de altura'],['08','Quadro','0,76 × 0,97 m'],['09','Miniatura','0,42 × 0,47 m'],['10','Armário','1,32 × 0,95 m']];
const drawing=`<svg width="1380" height="1010" xmlns="http://www.w3.org/2000/svg" font-family="DejaVu Sans">
<rect width="1380" height="1010" fill="#fff9eb"/><text x="58" y="58" font-size="17" fill="#23656e" font-weight="bold" letter-spacing="3">VILA DO IPÊ   /   ESTUDO DE ESCALA</text>
<text font-size="39" font-weight="bold" x="54" y="116" fill="#423432">A sala e seus moradores</text>
<g transform="translate(55 160) scale(4)"><clipPath id="crop"><rect width="240" height="180"/></clipPath><g clip-path="url(#crop)">${room}</g>
<g fill="#31576c" stroke="#193a46" stroke-width=".75" stroke-linejoin="round">
<circle cx="72" cy="69" r="5"/><path d="M70 73L70 75 Q63 76 63 80 L61 98Q63 101 65 98L67 84 L67 97L66 126H71L72 101L74 126H79L77 97L77 83 L80 98Q82 101 84 98L81 79Q80 75 74 75L74 73Z"/>
<circle cx="115" cy="107" r="5"/><path d="M113 111V113Q106 113 105 119L103 132L107 135L109 122L109 134L121 134L121 121L124 135L128 133L125 117Q123 113 117 113V111Z"/>
<path d="M108 132Q104 132 105 137L106 151H112L111 138H119L118 151H124L125 137Q126 132 121 132Z"/>
</g>
<g stroke="#23656e" stroke-width=".6" fill="none" stroke-dasharray="1.2 1"><path d="M19 88H72 M22 127H77 M82 64H62 M105 102H127 M86 136H143 M85 152H146"/></g>
<g fill="#23656e" font-size="4.2" font-weight="bold"><text x="70" y="59">1,70 m</text><text x="107" y="98">1,30 m</text></g>
${[[88,154],[137,137],[17,44],[22,88],[169,99],[209,61],[39,115],[139,46],[195,45],[228,116]].map(([x,y],i)=>`<circle cx="${x}" cy="${y}" r="4" fill="#23656e"/><text x="${x}" y="${y+1.4}" fill="white" font-size="3.6" font-weight="bold" text-anchor="middle">${String(i+1).padStart(2,'0')}</text>`).join('')}
</g>
${labels.map(([no,k,v],i)=>`<g transform="translate(1055 ${191+80*i})"><text font-size="18" fill="#23656e" font-weight="bold">${no}   ${k}</text><text y="30" font-size="19" fill="#59403d">${v}</text></g>`).join('')}
<text x="55" y="938" fill="#423432" font-size="19">Escala frontal de referência de 38 unidades por metro. Alturas medidas a partir do piso de cada objeto.</text>
<text x="55" y="972" fill="#705b51" font-size="17">As silhuetas ajudam a conferir as proporções e aparecem apenas neste estudo.</text></svg>`;
writeFileSync('build/scale.svg',drawing);

const height = 130 + Math.ceil(cast.length / 3) * 345;
const portraits = cast.map(({ name, body }, i) => at(70 + (i % 3) * 345, 118 + Math.floor(i / 3) * 345,
  '<g transform="scale(2.6)">' + body + '</g><text x="130" y="298" font-size="26" text-anchor="middle" fill="#423432">' + name + '</text>'));
writeFileSync('build/cast.svg', [
  '<svg xmlns="http://www.w3.org/2000/svg" width="1090" height="' + height + '" font-family="DejaVu Sans">',
  '<rect width="100%" height="100%" fill="#fff9eb"/>',
  '<text x="67" y="68" font-size="22" fill="#23656e" letter-spacing="3" font-weight="bold">VILA DO IPÊ   /   MORADORES</text>',
  ...portraits, '</svg>',
].join('\n'));
console.log(manifest.assets.length, 'SVGs checked,', cast.length, 'portraits,',
  manifest.assets.filter(a => a.status !== 'approved').length, 'without approval. See build/scale.svg and build/cast.svg.');

// Reassemble the same registered planes with isolated material changes.
// Keep the trim, boards, window and light fixed in every column.
const variants = [
  [finishes.ceiling, '#ffedcb', finishes.floor],
  ['#fff5db', '#ffedcb', '#f5cf99', '#ffedcb'],
  ['#537677', '#55aaa2', '#986046', '#55aaa2'],
];
const proofs = variants.map(([ceiling, wall, floor, swatch], index) => `<svg x="${index * 244}" width="240" height="620" overflow="hidden">` + [
  plane('ceiling', 220, ceiling),
  at(0, 220, paint('wall', wall)),
  at(0, 347, plane('floor', 273, floor)),
  at(161, 282, paint('fixed_shelf', swatch)), at(167, 336, paint('cabinet', swatch)),
  at(171, 306, paint('plant', swatch)), at(47, 330, paint('floor_lamp', swatch)), at(74, 346, paint('sofa', swatch)),
].join('') + '</svg>');
writeFileSync('build/finishes.svg',
  '<svg xmlns="http://www.w3.org/2000/svg" width="1092" height="780" viewBox="0 50 728 520">' +
  proofs.join('') + '</svg>\n');
