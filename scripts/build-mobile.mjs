import { cp, mkdir, readFile, rm, writeFile } from 'node:fs/promises';
import { build } from 'esbuild';

const out = new URL('../www/', import.meta.url);
await rm(out, { recursive: true, force: true });
await mkdir(out, { recursive: true });
const html = await readFile(new URL('../design.html', import.meta.url), 'utf8');
await writeFile(new URL('index.html', out), html);
await cp(new URL('../assets/', import.meta.url), new URL('assets/', out), { recursive: true });
await build({
  entryPoints: [new URL('../src/native-capture.js', import.meta.url).pathname],
  outfile: new URL('native-capture.js', out).pathname,
  bundle: true,
  format: 'esm',
  platform: 'browser',
  target: 'safari16',
  minify: true,
});
console.log('Built iOS web assets in www/');
