import { readFileSync, writeFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { join } from 'node:path';

const root = 'build/world/assets/world';
const read = (file) => readFileSync(join(root, file), 'utf8');
const html = read('index.html');
const tag = /<script type="module" crossorigin src="\.\/(assets\/[\w-]+\.js)"><\/script>/;
const match = html.match(tag);
if (!match) throw Error('Build the World bundle first');
const js = read(match[1]).replaceAll('</script', '<\\/script');
const hash = createHash('sha256').update(js).digest('base64');
const standalone = html.replace(tag, () => '<script type="module">'+js+'</script>')
  .replace("default-src 'self';", "default-src 'none'; script-src 'sha256-"+hash+"';")
  .replace('</body>', () => '<!-- Three.js\n'+read('three-LICENSE.txt')+'-->\n</body>');
writeFileSync('build/Harumachi-3D.html', standalone);
