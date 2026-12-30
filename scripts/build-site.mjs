import { cp, mkdir, rm } from 'node:fs/promises';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const out = join(root, 'dist');

// Local preview and CI output only. GitHub Pages still publishes the repository root.
const files = [
  'index.html',
  'privacy.html',
  'SECURITY.md'
];

const dirs = [
  'assets'
];

await rm(out, { recursive: true, force: true });
await mkdir(out, { recursive: true });

for (const file of files) {
  await cp(join(root, file), join(out, file));
}

for (const dir of dirs) {
  await cp(join(root, dir), join(out, dir), { recursive: true });
}

console.log('VoteReady site written to dist/');
