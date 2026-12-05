// Loopback fixture for the same files Firebase receives. Hosted measurements use its HTTPS URL.
import { createHash } from 'node:crypto';
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { extname, resolve, sep } from 'node:path';
import { gzipSync } from 'node:zlib';

const root = resolve('build/web');
const types = {
  '.html': 'text/html; charset=utf-8',
  '.json': 'application/json',
  '.js': 'text/javascript',
  '.pck': 'application/octet-stream',
  '.png': 'image/png',
  '.wasm': 'application/wasm',
};

createServer(async (req, res) => {
  try {
    const path = new URL(req.url, 'http://127.0.0.1').pathname;
    const file = resolve(root, '.' + (path === '/' ? '/index.html' : path));
    if (!file.startsWith(root + sep)) throw new Error('Outside the web root');
    const type = types[extname(file)];
    if (!type) throw new Error('Unknown file type');
    const body = await readFile(file);
    const gzip = extname(file) !== '.png' && /\bgzip\b/.test(req.headers['accept-encoding'] ?? '');
    const payload = gzip ? gzipSync(body) : body;
    const etag = '"' + createHash('sha256').update(payload).digest('hex') + '"';
    const headers = {
      'Content-Type': type,
      'Content-Length': payload.length,
      'Cache-Control': path.startsWith('/versions/') ? 'public, max-age=31536000, immutable' : 'no-store',
      'Vary': 'Accept-Encoding',
      'ETag': etag,
      ...(gzip ? { 'Content-Encoding': 'gzip' } : {}),
    };
    if (req.headers['if-none-match'] === etag) {
      delete headers['Content-Length'];
      res.writeHead(304, headers).end();
    } else {
      res.writeHead(200, headers).end(req.method === 'HEAD' ? undefined : payload);
    }
  } catch {
    res.writeHead(404).end();
  }
}).listen(8766, '127.0.0.1');
