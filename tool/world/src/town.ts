import * as T from 'three';
import { group, box, drum, oval, batch, sign, person } from './ramen';
import { places, streets, anchors } from './harumachi.mjs';

export type Place = keyof typeof places;
export const ids = Object.keys(places) as Place[];
const nodes: Record<string, { x: number; z: number }> = anchors;
const wood = '#703e34',
  tile = '#33465a',
  cream = '#fff2d0',
  red = '#cb4933';
export function buildTown(scene: T.Scene) {
  const town = group(scene);
  const occluders: { root: T.Group; bounds: T.Box3 }[] = [];
  function fadeWhenBehind(root: T.Group) {
    batch(root);
    occluders.push({ root, bounds: new T.Box3().setFromObject(root).expandByScalar(0.36) });
  }
  box(town, '#81aa78', 0, -0.24, 12, 70, 0.3, 70);
  for (const [a, b] of streets) {
    const u = nodes[a],
      v = nodes[b],
      x = (u.x + v.x) / 2,
      z = (u.z + v.z) / 2;
    const w = Math.abs(u.x - v.x),
      d = Math.abs(u.z - v.z);
    box(town, '#c4b9ad', x, -0.04, z, w + 3.6, 0.076, d + 3.6);
    for (let n = 1; n < w + d; n++) {
      const dx = u.x + Math.sign(v.x - u.x) * n,
        dz = u.z + Math.sign(v.z - u.z) * n;
      box(town, '#ac9f94', dx, -0.002, dz, w ? 0.018 : 3.5, 0.004, d ? 0.018 : 3.5);
    }
  }
  for (const side of [-1, 1]) {
    for (let n = 0; n < 10; n++) {
      const x = side * 19,
        z = n * 3.8 - 5,
        h = 4 + ((n * 7) % 5);
      box(town, n % 2 ? '#8b99a0' : '#ae998c', x, h / 2, z, 5, h, 3.74);
      for (let f = 0; f < h - 1; f += 1.5)
        for (let i = -1; i <= 1; i++)
          box(town, (n + i) % 3 ? '#64839a' : '#ffda90', side * 16.48, 1 + f, z + i, 0.06, 0.9, 0.73);
    }
    for (const x of [3, 8, 13])
      for (const z of [6.4, 13, 20.4]) {
        const q = side * (x === 13 ? 15 : x === 3 ? 4.6 : x);
        const tree = group(scene);
        drum(tree, wood, q, 1.2, z, 0.28, 2.4);
        for (let i = 0; i < 7; i++)
          oval(
            tree,
            ['#e79aab', '#f9c1be', '#ffd3c6'][i % 3],
            q + Math.cos(i * 2.4),
            3 + Math.sin(i * 4) * 0.52,
            z + Math.sin(i * 2.4),
            2.3,
            1.8,
            2.1,
          );
        fadeWhenBehind(tree);
      }
    for (const x of [5, 10])
      for (const z of [5, 12, 18]) {
        const post = group(scene);
        drum(post, tile, side * x, 1.36, z, 0.12, 2.72);
        drum(post, '#ffe396', side * x, 2.79, z, 0.44, 0.68);
        drum(post, tile, side * x, 3.17, z, 0.62, 0.12);
        fadeWhenBehind(post);
      }
  }
  // Close the northern and southern sight lines with the far bank and tiled houses.
  for (const z of [-8, 29]) {
    for (let i = -4; i <= 4; i++) {
      const x = i * 4.5,
        h = 3.8 + ((i * i) % 3) * 1.38;
      box(town, [cream, '#c49978', '#bac6c3'][(i + 6) % 3], x, h / 2, z, 4.39, h, 3.2);
      box(town, tile, x, h, z, 4.5, 0.3, 3.7);
      for (let y = 1; y < h - 0.4; y += 1.5)
        for (let j = -1; j <= 1; j++)
          box(
            town,
            (i + j) % 3 ? '#ffdc9a' : '#516478',
            x + j * 1.23,
            y,
            z + (z < 0 ? 1.61 : -1.61),
            0.9,
            0.88,
            0.05,
          );
    }
  }
  const people: { id: Place; name: string; actor: ReturnType<typeof person> }[] = [];
  for (const id of ids) {
    const { x, z, jp, residents } = places[id];
    if (id !== 'ramen') {
      const facade = group(scene, x, 0, z);
      const angle =
        id === 'station' ? Math.PI : id === 'home' ? Math.PI / 2 : id === 'shrine' ? -Math.PI / 2 : 0;
      facade.rotation.y = angle;
      if (id === 'shrine') {
        for (const side of [-1, 1]) {
          drum(facade, red, side * 1.8, 2, -3, 0.32, 4);
          drum(facade, tile, side * 1.8, 0.31, -3, 0.42, 0.62);
        }
        box(facade, red, 0, 3.89, -3, 5.8, 0.38, 0.52);
        box(facade, tile, 0, 4.15, -3, 6.1, 0.19, 0.63);
        box(facade, red, 0, 3.1, -3, 5, 0.23, 0.27);
        sign(facade, jp, 0, 3.52, -2.7, 0.68, 0.69, tile, cream);
      } else if (id === 'plaza') {
        facade.position.y = 0.73;
        for (const side of [-1, 1]) {
          drum(facade, wood, side * 2.6, 1.48, -2.3, 0.13, 4.44);
          box(facade, wood, side * 4, -0.27, -2.25, 2, 0.15, 0.54);
          for (const j of [-1, 1]) box(facade, tile, side * 4 + j * 0.8, -0.53, -2.25, 0.14, 0.46, 0.36);
        }
        box(facade, wood, 0, 3.58, -2.3, 5.3, 0.1, 0.1);
        for (let j = -3; j <= 3; j++)
          oval(facade, j % 2 ? red : cream, j * 0.68, 3.24, -2.3, 0.43, 0.64, 0.43);
      } else {
        const color = id === 'station' ? '#255e83' : id === 'shop' ? red : id === 'home' ? wood : '#306b61';
        box(facade, cream, 0, 1.9, -4.1, 7.6, 3.8, 3.3);
        box(facade, tile, 0, 3.95, -4, 8, 0.34, 4.9);
        box(facade, color, 0, 2.92, -2.36, 7.7, 0.78, 0.28);
        sign(facade, id === 'station' ? '春町駅' : jp, 0, 2.92, -2.2, 2.5, 0.77, color, cream);
        for (let i = -4; i <= 4; i++) {
          const door = Math.abs(i) < 2;
          box(
            facade,
            door ? wood : '#446273',
            i * 0.78,
            door ? 1.2 : 1.5,
            -2.4,
            0.74,
            door ? 2.4 : 1.62,
            0.14,
          );
          if (!door)
            for (let j = 0; j < 3; j++)
              box(facade, '#ffdc98', i * 0.78, 1 + j * 0.52, -2.32, 0.68, 0.46, 0.04);
          if (id === 'shop')
            box(facade, i % 2 ? cream : red, i * 0.78, 2.46, -1.96, 0.78, 0.15, 0.91).rotation.x = 0.25;
          if (id === 'library' && !door)
            for (let j = 0; j < 4; j++)
              box(
                facade,
                [wood, red, tile, '#23695b'][j],
                i * 0.78 - 0.25 + j * 0.16,
                1.45,
                -2.28,
                0.12,
                0.34,
                0.08,
              );
        }
        if (id === 'station')
          for (let j = -2; j <= 2; j++) {
            box(facade, tile, j * 0.98, 0.43, -1.94, 0.31, 0.86, 0.93);
            box(facade, '#4ccab6', j * 0.98, 0.87, -1.7, 0.28, 0.04, 0.22);
          }
      }
      fadeWhenBehind(facade);
    }
    residents.forEach((name, i) => {
      if (name === 'Sumi') return;
      const n = people.length;
      const actor = person(scene, false, [red, '#386792', '#bd7851', '#834465', '#4a8273'][n % 5], n);
      const side = i ? 1 : -1;
      const offset = new T.Vector3(side * (id === 'ramen' ? 2.5 : 0.91), 0, id === 'ramen' ? -1.25 : -1.55);
      offset.applyAxisAngle(
        T.Object3D.DEFAULT_UP,
        id === 'station' ? Math.PI : id === 'home' ? Math.PI / 2 : id === 'shrine' ? -Math.PI / 2 : 0,
      );
      actor.root.position.set(x, 0, z).add(offset);
      actor.root.scale.setScalar(0.76 + (n % 3) * 0.04);
      people.push({ name, id, actor });
    });
  }
  batch(town);
  const ray = new T.Ray(),
    hit = new T.Vector3();
  function reveal(from: T.Vector3, to: T.Vector3) {
    ray.origin.copy(from);
    ray.direction.subVectors(to, from).normalize();
    const distance = from.distanceToSquared(to);
    for (const { root, bounds } of occluders) {
      root.visible =
        !bounds.containsPoint(from) &&
        (!ray.intersectBox(bounds, hit) || from.distanceToSquared(hit) > distance);
    }
  }
  return { people, reveal };
}

export function lighting(scene: T.Scene, hour: number) {
  const night = hour >= 19 || hour < 5,
    dusk = hour >= 16 || hour < 7;
  const sky = night ? '#243254' : dusk ? '#efb69e' : '#add6eb';
  scene.background = new T.Color(sky);
  scene.fog = new T.FogExp2(sky, 0.042);
  for (const obj of scene.children) {
    if (obj instanceof T.HemisphereLight) obj.intensity = night ? 1.3 : 1.84;
    if (obj instanceof T.DirectionalLight) {
      obj.intensity = night ? 0.93 : dusk ? 1.22 : 1.63;
      obj.color.set(night ? '#9ab2ff' : dusk ? '#ff945d' : '#ffebc4');
    }
  }
}
