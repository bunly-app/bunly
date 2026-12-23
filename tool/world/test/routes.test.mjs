import test from 'node:test';
import assert from 'node:assert/strict';
import { anchors, places, streets, route, distance, project, journey } from '../src/harumachi.mjs';

test('seven destinations, twelve residents and every directed journey', () => {
  const ids = Object.keys(places);
  assert.equal(ids.length, 7);
  assert.equal(new Set(Object.values(places).flatMap((p) => p.residents)).size, 12);
  let count = 0;
  for (const start of ids)
    for (const end of ids) {
      if (start === end) continue;
      const { path, metres } = route(start, end);
      assert.equal(path[0], start);
      assert.equal(path.at(-1), end);
      assert.equal(path.length, new Set(path).size);
      assert.equal(
        metres,
        Math.abs(anchors[start].x - anchors[end].x) + Math.abs(anchors[start].z - anchors[end].z),
      );
      let sum = 0;
      for (let i = 1; i < path.length; i++) {
        const a = path[i - 1],
          b = path[i];
        assert.ok(streets.some((pair) => pair.includes(a) && pair.includes(b)));
        sum += distance(a, b);
      }
      assert.equal(sum, metres);
      count++;
    }
  assert.equal(count, 42);
});
test('closed plaza reroutes, isolated station and stale destination fail safely', () => {
  assert.equal(route('ramen', 'station').metres, 19);
  assert.equal(route('ramen', 'station', new Set(['plaza'])).metres, 43);
  assert.equal(route('home', 'station', new Set(['south'])), null);
  assert.equal(route('ramen', 'unknown'), null);
  assert.deepEqual(route('home', 'home'), { path: ['home'], metres: 0 });
});

test('Resume mid-block without jumping across buildings', () => {
  for (const [a, b] of streets) {
    const u = anchors[a],
      v = anchors[b];
    for (const id of Object.keys(places)) {
      const x = (u.x + v.x) / 2 + 0.35,
        z = (u.z + v.z) / 2 + 0.35;
      const path = journey(x, z, id);
      assert.equal(path.at(-1), places[id]);
      let start = { x, z };
      for (const end of path) {
        for (let t = 0; t <= 1; t += 0.05) {
          const px = start.x + (end.x - start.x) * t,
            pz = start.z + (end.z - start.z) * t;
          const q = project(px, pz);
          assert.ok(Math.hypot(px - q.x, pz - q.z) < 1e-5);
        }
        start = end;
      }
    }
  }
  assert.deepEqual(journey(0, 3, 'unknown'), []);
  assert.ok(project(0, -50).z > 1.6);
});
