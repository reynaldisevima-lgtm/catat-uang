import http from 'node:http';
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const port = Number(process.env.PORT || 8080);

const FIREBASE_CONFIG = {
  apiKey: 'AIzaSyCJuoWyEmbEJUX9Iq8LoLxOtOCaadKzHuA',
  appId: '1:764497569086:web:f26de7e22ae3f9d713b86f',
  authDomain: 'extreme-phoenix-gtpdm.firebaseapp.com',
  messagingSenderId: '764497569086',
  projectId: 'extreme-phoenix-gtpdm',
  storageBucket: 'extreme-phoenix-gtpdm.firebasestorage.app',
  firestoreDatabaseId: 'catatuang-db',
};

async function serveFile(res, filename, contentType, binary = false) {
  const fullPath = path.join(__dirname, 'public', filename);
  const content = await fs.readFile(fullPath, binary ? undefined : 'utf8');
  res.writeHead(200, {
    'Content-Type': contentType,
    'Cache-Control': binary ? 'public, max-age=86400' : 'no-cache',
  });
  res.end(content);
}

const server = http.createServer(async (req, res) => {
  try {
    const url = new URL(req.url || '/', `http://${req.headers.host || 'localhost'}`);
    if (url.pathname === '/healthz') {
      res.writeHead(200, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify({ status: 'ok', service: 'catatuang-sync' }));
      return;
    }
    if (url.pathname === '/firebase-config.json') {
      res.writeHead(200, { 'Content-Type': 'application/json', 'Cache-Control': 'no-cache' });
      res.end(JSON.stringify(FIREBASE_CONFIG));
      return;
    }
    if (url.pathname === '/manifest.webmanifest') {
      await serveFile(res, 'manifest.webmanifest', 'application/manifest+json; charset=utf-8');
      return;
    }
    if (url.pathname === '/icon-192.png') {
      await serveFile(res, 'icon-192.png', 'image/png', true);
      return;
    }
    if (url.pathname === '/icon-512.png') {
      await serveFile(res, 'icon-512.png', 'image/png', true);
      return;
    }
    if (url.pathname === '/app.js') {
      await serveFile(res, 'app.js', 'application/javascript; charset=utf-8');
      return;
    }
    if (url.pathname === '/ios-auth') {
      await serveFile(res, 'ios-auth.html', 'text/html; charset=utf-8');
      return;
    }
    if (url.pathname === '/' || url.pathname === '/index.html') {
      await serveFile(res, 'index.html', 'text/html; charset=utf-8');
      return;
    }
    res.writeHead(404, { 'Content-Type': 'text/plain; charset=utf-8' });
    res.end('Not found');
  } catch (err) {
    console.error('[catatuang-sync]', err);
    res.writeHead(500, { 'Content-Type': 'text/plain; charset=utf-8' });
    res.end('Internal server error');
  }
});

server.listen(port, '0.0.0.0', () => {
  console.log(`CatatUang Sync listening on :${port}`);
});
