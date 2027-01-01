// Offline review board. Each room has exactly 320 CSS pixels in the 1:1 SVG.
import { readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { execFileSync } from 'node:child_process';

const output = new URL('../../../build/diorama/', import.meta.url);
const finishes = [
  ['mel', 'Mel', 'Luz quente e sombras suaves'],
  ['papel', 'Papel', 'Contorno forte e pintura plana'],
  ['jardim', 'Jardim', 'Tons de ameixa, sálvia e pêssego'],
];
function renderBoard(name, title, caption, rows) {
  const panels = rows.map(([file, name, description], i) => {
    const image = readFileSync(new URL(file + '.png', output)).toString('base64');
    return `<g transform="translate(${i * 360 + 20} 108)">
      <rect width="344" height="406" rx="20" fill="#fffaf0"/>
      <image x="12" y="6" width="320" height="320" xlink:href="data:image/png;base64,${image}"/>
      <text x="172" y="355" text-anchor="middle" font-size="22" font-weight="bold" fill="#23656e">${name}</text>
      <text x="172" y="382" text-anchor="middle" font-size="15">${description}</text>
    </g>`;
  }).join('');
  const board = `<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="1104" height="570" font-family="DejaVu Sans" fill="#593c38">
    <rect width="1104" height="570" fill="#f4e9d6"/>
    <text x="32" y="41" font-size="16" font-weight="bold" fill="#23656e">VILA DO IPÊ   /   0.3</text>
    <text x="32" y="82" font-size="32" font-weight="bold">${title}</text>
    <text x="1072" y="80" text-anchor="end" font-size="17">3,60 × 3,20 m   ·   câmera isométrica fixa</text>
    ${panels}
    <text x="32" y="548" font-size="15">${caption}</text>
  </svg>`;
  const svg = fileURLToPath(new URL(name + '.svg', output));
  writeFileSync(svg, board);
  execFileSync('inkscape', [svg, '-o', fileURLToPath(new URL(name + '.png', output))], { stdio: "inherit" });
}
if (process.argv.includes('--layers')) {
  renderBoard('layers', 'Montagem por peças', 'O vaso e a miniatura trocaram de apoio. O rádio acompanhou o armário, que ganhou portas cor de mel.', [
    ['mel-kit/room', 'Sala vazia', 'Piso, paredes e janela'],
    ['restored', 'Composição inicial', '11 peças independentes'],
    ['moved', 'Após a troca', 'Novas posições e cores'],
  ]);
  process.exit(0);
}
if (process.argv.includes('--materials')) {
  renderBoard('materials', 'Como a sala foi feita', 'A mesma geometria nas três vistas. Os desenhos das flores e do tapete também são peças modeladas.', [
    ['clay', 'Volumes', 'Um material e luz suave'],
    ['flat', 'Cores', '18 materiais sem luz nem sombra'],
    ['mel', 'Mel', 'Luz, sombras e contornos marrons'],
  ]);
  process.exit(0);
}
renderBoard('comparison', 'Uma sala, três acabamentos',
  'Cada vista ocupa 320 px na imagem original. Estudo de arte sem os controles do jogo.', finishes);

const dimensions = JSON.parse(readFileSync(new URL('dimensions-m.json', output), 'utf8'));
const scaleImage = readFileSync(new URL('papel-scale.png', output)).toString('base64');
const ruler = [
  ['Adulto em pé', 'Adult', 2],
  ['Criança em pé', 'Child', 2],
  ['Adulto sentado¹', 'Seated', 2],
  ['Largura do sofá', 'sofa', 1],
  ['Altura do armário', 'cabinet', 2],
  ['Altura da luminária', 'floor_lamp', 2],
].map(([label, key, axis], i) => {
  const value = dimensions[key][axis].toFixed(2).replace('.', ',');
  return `<g transform="translate(535 ${136 + i * 46})">
    <text font-size="16">${label}</text>
    <text x="251" font-size="17" text-anchor="end" font-weight="bold" fill="#23656e">${value} m</text>
    <path d="M0 14H251" stroke="#e1d2bb"/>
  </g>`;
}).join('');
const scale = `<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="820" height="510" font-family="DejaVu Sans" fill="#593c38">
  <rect width="820" height="510" fill="#fffaf0"/>
  <image x="6" y="5" width="500" height="500" xlink:href="data:image/png;base64,${scaleImage}"/>
  <text x="535" y="53" font-size="14" font-weight="bold" fill="#23656e">VILA DO IPÊ   /   0.3</text>
  <text x="535" y="89" font-size="26" font-weight="bold">Prova de escala</text>
  ${ruler}
  <text x="535" y="425" font-size="14">¹ Do piso ao topo da cabeça,</text>
  <text x="535" y="447" font-size="14">com assento a 42 cm do piso.</text>
</svg>`;
const scaleFile = fileURLToPath(new URL('scale.svg', output));
writeFileSync(scaleFile, scale);
execFileSync('inkscape', [scaleFile, '-o', fileURLToPath(new URL('scale.png', output))], { stdio: "inherit" });
