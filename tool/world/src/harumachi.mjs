// Walkable anchors in metres, X east, Z south. The udon counter is at (0, 0).
export const places = {
  home: { x: -12, z: 16, title: 'Nhà của Cốm', jp: '家', residents: ['Hana'] },
  plaza: { x: 0, z: 10, title: 'Quảng trường', jp: '広場', residents: ['Aoi', 'Ren'] },
  ramen: { x: 0, z: 3, title: 'Quán mì Sumi', jp: 'うどん', residents: ['Sumi', 'Haru'] },
  shop: { x: 12, z: 3, title: 'Cửa hàng', jp: '商店', residents: ['Kenta', 'Mio'] },
  library: { x: -12, z: 3, title: 'Thư viện', jp: '図書館', residents: ['Rin', 'Jun'] },
  shrine: { x: 12, z: 16, title: 'Đền nhỏ', jp: '神社', residents: ['Yui'] },
  station: { x: 0, z: 22, title: 'Nhà ga', jp: '駅', residents: ['Nao', 'Toma'] },
};

export const anchors = {
  ...places,
  west: { x: -12, z: 10 },
  east: { x: 12, z: 10 },
  south: { x: 0, z: 16 },
};
export const streets = [
  ['library', 'ramen'],
  ['ramen', 'shop'],
  ['library', 'west'],
  ['ramen', 'plaza'],
  ['shop', 'east'],
  ['west', 'plaza'],
  ['plaza', 'east'],
  ['west', 'home'],
  ['plaza', 'south'],
  ['east', 'shrine'],
  ['home', 'south'],
  ['south', 'shrine'],
  ['south', 'station'],
];

export function distance(a, b) {
  return Math.hypot(anchors[a].x - anchors[b].x, anchors[a].z - anchors[b].z);
}

// Dijkstra for the small undirected street graph. null means unreachable.
export function route(start, end, closed = new Set()) {
  const pending = new Set(Object.keys(anchors));
  if (!pending.has(start) || !pending.has(end) || closed.has(start) || closed.has(end)) return null;
  const cost = new Map([[start, 0]]);
  const previous = new Map();
  while (pending.size) {
    let here;
    let best = Infinity;
    for (const node of pending) {
      if (cost.get(node) < best) {
        best = cost.get(node);
        here = node;
      }
    }
    if (!here) break;
    if (here === end) {
      const path = [here];
      while (previous.has(here)) {
        here = previous.get(here);
        path.unshift(here);
      }
      return { path, metres: best };
    }
    pending.delete(here);
    for (const [a, b] of streets) {
      const next = a === here ? b : b === here ? a : null;
      if (!pending.has(next) || closed.has(next)) continue;
      const candidate = best + distance(here, next);
      if (candidate >= (cost.get(next) ?? Infinity)) continue;
      cost.set(next, candidate);
      previous.set(next, here);
    }
  }
  return null;
}

// Project onto the nearest walkable street, retaining room to steer on either side.
export function project(x, z, radius = 1.28) {
  let best = Infinity,
    result;
  for (const [a, b] of streets) {
    const u = anchors[a],
      v = anchors[b];
    const px = Math.min(Math.max(x, Math.min(u.x, v.x)), Math.max(u.x, v.x));
    const pz = Math.min(Math.max(z, Math.min(u.z, v.z)), Math.max(u.z, v.z));
    const d = Math.hypot(x - px, z - pz);
    if (d >= best) continue;
    best = d;
    const f = d > radius ? radius / d : 1;
    result = { x: px + (x - px) * f, z: pz + (z - pz) * f, px, pz, a, b };
  }
  return result;
}

export function journey(x, z, id) {
  const { px, pz, a, b } = project(x, z);
  const paths = [a, b].map((start) => route(start, id)).filter(Boolean);
  if (!paths.length) return [];
  const length = (p) => p.metres + Math.hypot(anchors[p.path[0]].x - px, anchors[p.path[0]].z - pz);
  const best = paths.sort((u, v) => length(u) - length(v))[0];
  return [{ x: px, z: pz }, ...best.path.map((k) => anchors[k])];
}
