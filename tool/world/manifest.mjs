import { createHash } from 'node:crypto';
import { readFileSync, readdirSync, writeFileSync, copyFileSync } from 'node:fs';
import { join } from 'node:path';
const dir = 'build/world/assets/world';
copyFileSync('node_modules/three/LICENSE', join(dir, 'three-LICENSE.txt'));
const files = {};
for (const f of readdirSync(dir, { recursive: true, withFileTypes: true })) {
  if (!f.isFile() || f.name === 'manifest.json') continue;
  const path = join(f.parentPath, f.name);
  const key = path.replaceAll('\\', '/').slice(dir.length + 1);
  files[key] = createHash('sha256').update(readFileSync(path)).digest('hex');
}
if (!files['index.html'] || !Object.keys(files).some((f) => f.endsWith('.js')))
  throw Error('Incomplete World bundle');
writeFileSync(join(dir, 'manifest.json'), JSON.stringify({ version: 1, files }, null, 2));
