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
const panels = finishes.map(([file, name, description], i) => {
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
  <text x="32" y="82" font-size="32" font-weight="bold">Uma sala, três acabamentos</text>
  <text x="1072" y="80" text-anchor="end" font-size="17">3,60 × 3,20 m   ·   câmera isométrica fixa</text>
  ${panels}
  <text x="32" y="548" font-size="15">Cada vista ocupa 320 px na imagem original. Estudo de arte sem os controles do jogo.</text>
</svg>`;
const svg = fileURLToPath(new URL('comparison.svg', output));
writeFileSync(svg, board);
execFileSync('inkscape', [svg, '-o', fileURLToPath(new URL('comparison.png', output))]);
