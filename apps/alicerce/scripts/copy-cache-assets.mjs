import { cpSync, existsSync, mkdirSync, readdirSync, rmSync } from 'node:fs';
import { join } from 'node:path';

const openNextDir = '.open-next';
const cacheDir = join(openNextDir, 'cache');
const assetsCacheDir = join(openNextDir, 'assets', 'cdn-cgi', '_next_cache');

if (!existsSync(cacheDir)) {
  console.log('No OpenNext cache directory found; skipping cache asset copy.');
  process.exit(0);
}

const buildIds = readdirSync(cacheDir, { withFileTypes: true })
  .filter((entry) => entry.isDirectory())
  .map((entry) => entry.name);

if (buildIds.length === 0) {
  console.log('No OpenNext cache build IDs found; skipping cache asset copy.');
  process.exit(0);
}

rmSync(assetsCacheDir, { force: true, recursive: true });
mkdirSync(assetsCacheDir, { recursive: true });

for (const buildId of buildIds) {
  cpSync(join(cacheDir, buildId), join(assetsCacheDir, buildId), {
    recursive: true
  });
}

console.log(`Copied ${buildIds.length} OpenNext cache build(s) to static assets.`);
