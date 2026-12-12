import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

// Run for both local and hosted validation when Playwright loads its config.
export function assertCaptureContract(evidence) {
  if (evidence.screenshot !== 'off' || evidence.trace.screenshots !== false) {
    throw new Error('Failure evidence must use the canonical CDP fixture, not automatic screenshots or screencasts');
  }
  const root = fileURLToPath(new URL('.', import.meta.url));
  for (const file of readdirSync(root, { recursive: true }).filter(path => path.endsWith('.mjs'))) {
    if (file === 'capture-contract.mjs') continue;
    const source = readFileSync(join(root, file), 'utf8');
    if (/\.(?:screenshot|toHaveScreenshot)\s*\(/.test(source)) {
      throw new Error(file + ': use the canonical visual fixture for screenshots');
    }
    if (file !== 'canvas-frames.mjs' && /\.(?:newCDPSession\s*\(|send\s*\(\s*['"]Page\.captureScreenshot['"])/.test(source)) {
      throw new Error(file + ': CDP capture belongs in canvas-frames.mjs');
    }
    if (file !== 'canvas-frames.mjs' && file !== 'canvas-input.mjs' && /\bcanvasLabels\s*\(/.test(source)) {
      throw new Error(file + ': use visual.labels for OCR; do not call the matcher directly');
    }
    if (file.endsWith('.spec.mjs') && !/import\s*\{\s*test\s*\}\s*from\s*['"]\.\/canvas-frames\.mjs['"]/.test(source)) {
      throw new Error(file + ': import the shared canvas test fixture');
    }
  }
}
