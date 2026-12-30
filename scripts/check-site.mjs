import { existsSync, readdirSync, readFileSync, statSync } from 'node:fs';
import { dirname, extname, join, relative, resolve, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

const repoRoot = resolve(fileURLToPath(new URL('..', import.meta.url)));
const distRoot = join(repoRoot, 'dist');
const errors = [];

const required = [
  'index.html',
  'privacy.html',
  'SECURITY.md',
  'assets/css/styles.css',
  'assets/js/app.js',
  'assets/js/election-data.js'
];

function fail(message) {
  errors.push(message);
}

function walk(dir, files = []) {
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    const path = join(dir, entry.name);
    if (entry.isDirectory()) walk(path, files);
    else files.push(path);
  }
  return files;
}

function htmlFiles() {
  return walk(distRoot).filter((file) => extname(file) === '.html');
}

function collectIds(html) {
  const ids = new Set();
  const pattern = /\bid\s*=\s*("([^"]*)"|'([^']*)')/gi;
  let match;
  while ((match = pattern.exec(html))) ids.add(match[2] ?? match[3] ?? '');
  return ids;
}

function collectRefs(html) {
  const refs = [];
  const pattern = /\b(?:href|src|action)\s*=\s*("([^"]*)"|'([^']*)')/gi;
  let match;
  while ((match = pattern.exec(html))) refs.push(match[2] ?? match[3] ?? '');
  return refs;
}

function checkHtml(file, html) {
  const rel = relative(distRoot, file);
  if (!/^<!DOCTYPE html>/i.test(html.trim())) fail(`${rel}: missing <!DOCTYPE html>`);
  if (!/<html\b[^>]*\blang\s*=\s*["'][^"']+["']/i.test(html)) fail(`${rel}: missing html lang`);
  if (!/<meta\b[^>]*charset\s*=\s*["']?utf-8["']?/i.test(html)) fail(`${rel}: missing utf-8 charset`);
  if (!/<meta\b[^>]*name\s*=\s*["']viewport["']/i.test(html)) fail(`${rel}: missing viewport`);
  const title = html.match(/<title>([^<]*)<\/title>/i);
  if (!title || !title[1].trim()) fail(`${rel}: missing title`);
  for (const tag of ['html', 'head', 'body']) {
    const open = (html.match(new RegExp(`<${tag}\\b`, 'gi')) || []).length;
    const close = (html.match(new RegExp(`</${tag}>`, 'gi')) || []).length;
    if (open !== 1 || close !== 1) fail(`${rel}: expected one <${tag}> element`);
  }

  const ids = [...html.matchAll(/\bid\s*=\s*("([^"]*)"|'([^']*)')/gi)].map((match) => match[2] ?? match[3] ?? '');
  const seen = new Set();
  for (const id of ids) {
    if (!id) fail(`${rel}: empty id`);
    else if (seen.has(id)) fail(`${rel}: duplicate id "${id}"`);
    seen.add(id);
  }

  const images = html.matchAll(/<img\b[^>]*>/gi);
  for (const image of images) {
    if (!/\balt\s*=/.test(image[0])) fail(`${rel}: image missing alt`);
  }
}

function isExternal(url) {
  return /^(https?:)?\/\//i.test(url);
}

function splitRef(url) {
  const hashIndex = url.indexOf('#');
  const withoutHash = hashIndex === -1 ? url : url.slice(0, hashIndex);
  const hash = hashIndex === -1 ? '' : url.slice(hashIndex + 1);
  const path = withoutHash.split('?')[0];
  return { path, hash };
}

function resolveDistFile(fromFile, urlPath) {
  if (!urlPath || urlPath === '.') {
    const index = join(dirname(fromFile), 'index.html');
    return existsSync(index) ? { file: index } : { missing: true };
  }

  let decoded;
  try {
    decoded = decodeURIComponent(urlPath);
  } catch {
    return { invalid: true };
  }

  const absolute = decoded.startsWith('/')
    ? resolve(distRoot, '.' + decoded)
    : resolve(dirname(fromFile), decoded);

  if (absolute !== distRoot && !absolute.startsWith(distRoot + sep)) return { missing: true };
  if (existsSync(absolute) && statSync(absolute).isDirectory()) {
    const index = join(absolute, 'index.html');
    return existsSync(index) ? { file: index } : { missing: true };
  }
  if (existsSync(absolute) && statSync(absolute).isFile()) return { file: absolute };
  if (!extname(absolute) && existsSync(absolute + '.html')) return { file: absolute + '.html' };
  return { missing: true };
}

if (!existsSync(distRoot)) {
  console.error('dist/ is missing. Run node scripts/build-site.mjs first.');
  process.exit(1);
}

for (const file of required) {
  if (!existsSync(join(distRoot, file))) fail(`dist/${file} is missing`);
}

const pages = htmlFiles();
if (pages.length === 0) fail('dist/ contains no HTML files');

const idsByFile = new Map();
for (const file of pages) {
  const html = readFileSync(file, 'utf8');
  checkHtml(file, html);
  idsByFile.set(file, collectIds(html));
}

for (const file of pages) {
  const html = readFileSync(file, 'utf8');
  const rel = relative(distRoot, file);
  for (const ref of collectRefs(html)) {
    if (!ref) {
      fail(`${rel}: empty link`);
      continue;
    }
    if (
      ref.startsWith('mailto:') ||
      ref.startsWith('tel:') ||
      ref.startsWith('data:') ||
      ref.startsWith('javascript:') ||
      isExternal(ref)
    ) {
      continue;
    }

    const { path, hash } = splitRef(ref);
    let targetFile = file;
    if (path) {
      const resolved = resolveDistFile(file, path);
      if (resolved.invalid) {
        fail(`${rel}: invalid link ${ref}`);
        continue;
      }
      if (resolved.missing) {
        fail(`${rel}: missing internal link ${ref}`);
        continue;
      }
      targetFile = resolved.file;
    }

    if (hash) {
      if (extname(targetFile) !== '.html') {
        fail(`${rel}: fragment #${hash} on non-HTML target ${ref}`);
        continue;
      }
      const ids = idsByFile.get(targetFile) || collectIds(readFileSync(targetFile, 'utf8'));
      if (!ids.has(hash)) fail(`${rel}: missing fragment #${hash} for ${ref}`);
    }
  }
}

if (errors.length) {
  for (const error of errors) console.error(error);
  console.error(`${errors.length} site check(s) failed`);
  process.exit(1);
}

console.log(`Site checks passed for ${pages.length} HTML files`);
