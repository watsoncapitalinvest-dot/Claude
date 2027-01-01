// node test/run.mjs [name...]  — runs every test/*.test.mjs, or just the ones named.
import { readdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
const dir = fileURLToPath(new URL('.', import.meta.url));
const want = process.argv.slice(2);
const files = readdirSync(dir).filter(f => f.endsWith('.test.mjs') && (!want.length || want.some(w => f.startsWith(w)))).sort();
let failed = 0;
for (const f of files) {
  const t0 = Date.now();
  try {
    const note = await (await import('./' + f)).default();
    console.log(`PASS ${f} (${Date.now() - t0} ms)${note ? ' — ' + note : ''}`);
  } catch (e) {
    failed++;
    console.log(`FAIL ${f} — ${e.message}\n${(e.stack || '').split('\n').slice(1, 4).join('\n')}`);
  }
}
console.log(failed ? `\n${failed} of ${files.length} failed` : `\nall ${files.length} passed`);
process.exit(failed ? 1 : 0);
