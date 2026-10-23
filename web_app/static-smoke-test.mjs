import { readFile } from 'node:fs/promises';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('.', import.meta.url));
const read = name => readFile(join(root, name), 'utf8');
const requireMarker = (source, marker, file) => {
  if (!source.includes(marker)) {
    throw new Error(`${file} is missing expected marker: ${marker}`);
  }
};

const html = await read('index.html');
for (const marker of [
  'app.js',
  'styles.css',
  'auth-email-login',
  'auth-email-reg',
  'cloud-token',
]) {
  requireMarker(html, marker, 'index.html');
}

const app = await read('app.js');
for (const marker of [
  'webCan',
  'guardWebPermission',
  'applyWebPermissions',
  'api/v1/auth/me',
  'reconcileRoutersFromTelemetry',
  'api/v1/telemetry?limit=120',
]) {
  requireMarker(app, marker, 'app.js');
}

const css = await read('styles.css');
if (css.trim().length < 1000) {
  throw new Error('styles.css is unexpectedly small; dashboard styling may be missing.');
}

console.log('WireSpot static dashboard smoke test passed.');
