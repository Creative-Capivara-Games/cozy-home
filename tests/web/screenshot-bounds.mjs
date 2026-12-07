// The pinned Playwright distribution already uses this decoder for image comparisons.
import { PNG } from 'playwright-core/lib/utilsBundle';

export function screenshotColorBounds(png, colors) {
  const { data, width, height } = PNG.sync.read(png);
  const probes = colors.map(hex => ({
    color: Number.parseInt(hex, 16),
    left: width,
    top: height,
    right: -1,
    bottom: -1,
    count: 0,
  }));

  for (let offset = 0; offset < data.length; offset += 4) {
    const color = (data[offset] << 16) | (data[offset + 1] << 8) | data[offset + 2];
    for (const probe of probes) {
      if (color !== probe.color) continue;
      const pixel = offset / 4;
      const x = pixel % width;
      const y = Math.floor(pixel / width);
      probe.left = Math.min(probe.left, x);
      probe.top = Math.min(probe.top, y);
      probe.right = Math.max(probe.right, x);
      probe.bottom = Math.max(probe.bottom, y);
      probe.count++;
    }
  }

  return probes.map(({ left, top, right, bottom, count }) => ({
    left, top, width: right - left + 1, height: bottom - top + 1, count,
  }));
}

export function cropScreenshot(png, { x, y, width, height }) {
  const source = PNG.sync.read(png);
  const crop = new PNG({ width, height });
  PNG.bitblt(source, crop, x, y, width, height, 0, 0);
  return PNG.sync.write(crop, { deflateLevel: 1 });
}
