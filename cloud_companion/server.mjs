import http from 'node:http';
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const port = Number(process.env.PORT || 8080);

const FIREBASE_AUTH_ORIGIN = 'https://extreme-phoenix-gtpdm.firebaseapp.com';
const SAME_ORIGIN_AUTH_HOSTS = new Set([
  'catatuang-sync-764497569086.asia-southeast1.run.app',
  'catatuang-sync-4xgsv6mnra-as.a.run.app',
]);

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

async function readRequestBody(req) {
  const chunks = [];
  for await (const chunk of req) {
    chunks.push(chunk);
  }
  return chunks.length ? Buffer.concat(chunks) : undefined;
}

async function proxyFirebaseAuth(req, res, url) {
  const targetUrl = `${FIREBASE_AUTH_ORIGIN}${url.pathname}${url.search}`;
  const fwdHeaders = {};
  for (const [k, v] of Object.entries(req.headers)) {
    const lk = k.toLowerCase();
    if (
      lk === 'host' ||
      lk === 'connection' ||
      lk === 'content-length' ||
      lk === 'accept-encoding'
    ) {
      continue;
    }
    if (v !== undefined) fwdHeaders[k] = v;
  }

  const hasBody = req.method !== 'GET' && req.method !== 'HEAD';
  const body = hasBody ? await readRequestBody(req) : undefined;

  const upstream = await fetch(targetUrl, {
    method: req.method,
    headers: fwdHeaders,
    body,
    redirect: 'manual',
  });

  const outHeaders = {};
  upstream.headers.forEach((value, key) => {
    const lk = key.toLowerCase();
    if (
      lk === 'content-encoding' ||
      lk === 'content-length' ||
      lk === 'transfer-encoding' ||
      lk === 'connection' ||
      lk === 'set-cookie'
    ) {
      return;
    }
    outHeaders[key] = value;
  });

  const setCookies =
    typeof upstream.headers.getSetCookie === 'function'
      ? upstream.headers.getSetCookie()
      : [];
  if (setCookies.length) {
    outHeaders['set-cookie'] = setCookies;
  }

  const buf = Buffer.from(await upstream.arrayBuffer());
  res.writeHead(upstream.status, outHeaders);
  res.end(buf);
}

const server = http.createServer(async (req, res) => {
  try {
    const reqHost = String(req.headers.host || 'localhost').split(':')[0].toLowerCase();
    const url = new URL(req.url || '/', `https://${req.headers.host || 'localhost'}`);

    if (url.pathname.startsWith('/__/auth/') || url.pathname.startsWith('/__/firebase/')) {
      await proxyFirebaseAuth(req, res, url);
      return;
    }
    if (url.pathname === '/healthz') {
      res.writeHead(200, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify({ status: 'ok', service: 'catatuang-sync' }));
      return;
    }
    if (url.pathname === '/firebase-config.json') {
      const cfg = {
        ...FIREBASE_CONFIG,
        authDomain: SAME_ORIGIN_AUTH_HOSTS.has(reqHost)
          ? reqHost
          : FIREBASE_CONFIG.authDomain,
      };
      res.writeHead(200, { 'Content-Type': 'application/json', 'Cache-Control': 'no-cache' });
      res.end(JSON.stringify(cfg));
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
    if (url.pathname === '/ios-auth' || url.pathname === '/ios-auth.html') {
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
