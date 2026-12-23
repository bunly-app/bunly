import * as T from 'three';

const cube = new T.BoxGeometry(),
  sphere = new T.SphereGeometry(0.5, 16, 10),
  cylinder = new T.CylinderGeometry(0.5, 0.5, 1, 16),
  bowl = new T.CylinderGeometry(0.5, 0.29, 1, 24);
const paint = new Map<string, T.MeshLambertMaterial>();
function group(p: T.Object3D, x = 0, y = 0, z = 0) {
  const g = new T.Group();
  g.position.set(x, y, z);
  p.add(g);
  return g;
}
function shape(
  p: T.Object3D,
  g: T.BufferGeometry,
  c: string,
  x: number,
  y: number,
  z: number,
  w: number,
  h: number,
  d: number,
) {
  if (!paint.has(c)) paint.set(c, new T.MeshLambertMaterial({ color: c }));
  const o = new T.Mesh(g, paint.get(c));
  o.position.set(x, y, z);
  o.scale.set(w, h, d);
  p.add(o);
  return o;
}
const box = (p: T.Object3D, c: string, x: number, y: number, z: number, w: number, h: number, d: number) =>
  shape(p, cube, c, x, y, z, w, h, d);
const oval = (p: T.Object3D, c: string, x: number, y: number, z: number, w: number, h: number, d: number) =>
  shape(p, sphere, c, x, y, z, w, h, d);
const drum = (p: T.Object3D, c: string, x: number, y: number, z: number, w: number, h: number) =>
  shape(p, cylinder, c, x, y, z, w, h, w);
const oak = '#97472c',
  cedar = '#d68142',
  dark = '#442a2b',
  rice = '#fff2cc',
  ink = '#271f2c',
  red = '#df4830',
  moss = '#137861';

// Bake rigid shapes in local space so a whole wall or character head takes a few draws.
function batch(parent: T.Group) {
  for (const g of [cube, sphere, cylinder, bowl]) {
    const items = parent.children.filter((o): o is T.Mesh => o instanceof T.Mesh && o.geometry === g);
    if (items.length < 2) continue;
    const pack = new T.InstancedMesh(g, new T.MeshLambertMaterial(), items.length);
    items.forEach((m, i) => {
      m.updateMatrix();
      pack.setMatrixAt(i, m.matrix);
      pack.setColorAt(i, (m.material as T.MeshLambertMaterial).color);
      parent.remove(m);
    });
    parent.add(pack);
  }
}
function sign(
  p: T.Group,
  text: string,
  x: number,
  y: number,
  z: number,
  w: number,
  h: number,
  bg: string,
  fg: string,
) {
  const canvas = document.createElement('canvas');
  canvas.width = 512;
  canvas.height = Math.round((512 * h) / w);
  const ctx = canvas.getContext('2d')!;
  ctx.fillStyle = bg;
  ctx.fillRect(0, 0, 512, canvas.height);
  ctx.fillStyle = fg;
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.font = 'bold ' + Math.min(canvas.height * 0.76, 470 / text.length) + 'px serif';
  ctx.fillText(text, 256, canvas.height * 0.52);
  const map = new T.CanvasTexture(canvas);
  map.colorSpace = T.SRGBColorSpace;
  const panel = new T.Mesh(new T.PlaneGeometry(w, h), new T.MeshBasicMaterial({ map }));
  panel.position.set(x, y, z);
  p.add(panel);
  return panel;
}
function person(scene: T.Scene, host: boolean, jacket?: string, variant = 0) {
  const root = group(scene),
    head = group(root, 0, 1.47),
    eyes = group(head),
    skin = '#ffbf8e',
    coat = jacket ?? (host ? rice : moss);
  const legs = [],
    arms = [];
  for (const s of [-1, 1]) {
    const leg = group(root, s * 0.135, 0.55),
      arm = group(root, s * 0.33, 1.02);
    legs.push(leg);
    arms.push(arm);
    drum(leg, ink, 0, -0.22, 0, 0.22, 0.46);
    oval(leg, host ? dark : rice, 0, -0.45, 0.055, 0.24, 0.2, 0.34);
    oval(arm, coat, 0, -0.135, 0, 0.23, 0.42, 0.26);
    oval(arm, skin, 0, -0.34, 0, 0.17, 0.21, 0.2);
    oval(head, skin, s * 0.46, 0, 0, 0.15, 0.2, 0.17);
    oval(eyes, ink, s * 0.18, 0.005, 0.388, 0.059, 0.093, 0.042);
    oval(head, '#f58770', s * 0.287, -0.079, 0.338, 0.128, 0.052, 0.034);
    oval(head, ink, s * 0.177, 0.106, 0.389, 0.1, 0.027, 0.028).rotation.z = s * 0.1;
  }
  oval(head, skin, 0, 0, 0, 0.94, 0.88, 0.82);
  oval(head, ink, 0, 0.093, -0.106, 1.02, 0.97, 0.92);
  oval(head, ink, 0, -0.109, 0.398, 0.088, 0.039, 0.022);
  oval(root, coat, 0, 0.805, 0, 0.697, 0.85, 0.51);
  if (host) {
    oval(root, red, 0, 0.855, 0.152, 0.52, 0.62, 0.29);
    for (const s of [-1, 1]) box(root, red, s * 0.16, 1.08, 0.191, 0.068, 0.23, 0.076);
    oval(head, ink, 0, 0.535, -0.115, 0.58, 0.49, 0.53);
    for (let i = -2; i <= 2; i++)
      oval(head, ink, i * 0.166, 0.345 - 0.013 * i * i, 0.266, 0.26, 0.3, 0.27).rotation.z = -0.32;
    oval(head, red, 0, 0.47, 0, 0.9, 0.15, 0.77);
    oval(head, red, 0.403, 0.372, 0.185, 0.21, 0.21, 0.21);
  } else if (jacket) {
    oval(head, variant % 2 ? dark : ink, 0, 0.29, -0.02, 1.04, 0.56, 0.92);
    for (let i = -2; i <= 2; i++)
      oval(head, variant % 2 ? dark : ink, i * 0.16, 0.28, 0.27, 0.27, 0.3, 0.24).rotation.z = 0.42;
    if (variant % 3 === 0) oval(head, dark, 0, 0.55, -0.22, 0.51, 0.46, 0.5);
    if (variant % 3 === 1) {
      drum(head, jacket, 0, 0.48, 0, 0.95, 0.17);
      box(head, jacket, 0, 0.41, 0.4, 0.8, 0.06, 0.45);
    }
    box(root, rice, 0, 1.09, 0.17, 0.51, 0.09, 0.18);
  } else {
    drum(root, '#eca836', 0, 0.73, 0, 0.667, 0.12).scale.z = 0.53;
    oval(root, '#eb9c43', 0, 0.865, -0.205, 0.5, 0.48, 0.27);
    box(root, '#ffd576', 0, 0.895, -0.337, 0.28, 0.148, 0.052);
    oval(head, moss, 0, 0.266, 0, 1.095, 0.72, 1.04);
    for (const s of [-1, 1]) {
      oval(head, moss, s * 0.297, 0.544, 0.121, 0.349, 0.327, 0.313);
      oval(head, rice, s * 0.297, 0.563, 0.244, 0.25, 0.25, 0.15);
      oval(head, ink, s * 0.297, 0.573, 0.313, 0.114, 0.143, 0.045);
    }
  }
  batch(head);
  batch(root);
  return { root, head, eyes, arms, legs };
}

export function makeShop(scene: T.Scene) {
  const shop = group(scene),
    street = group(scene);
  scene.background = new T.Color('#9fbfcb');
  scene.fog = new T.FogExp2('#a1bcce', 0.043);
  scene.add(new T.HemisphereLight('#fff0dd', '#eac1ac', 1.84));
  const key = new T.DirectionalLight('#ffebc4', 1.63);
  key.position.set(5, 8, 4);
  scene.add(key);
  const lamp = new T.PointLight('#ffad51', 6, 4);
  lamp.position.set(0, 2.2, 0.7);
  scene.add(lamp);
  box(street, '#626c7a', 0, -0.17, 2, 35, 0.22, 35);
  for (let i = -8; i <= 8; i++)
    for (let j = 0; j <= 8; j++)
      box(
        street,
        ['#898996', '#96929b', '#8d909b'][(i + 9 + j * 2) % 3],
        i * 0.84 + (j % 2) * 0.42,
        -0.044,
        j * 0.81,
        0.823,
        0.083,
        0.794,
      );
  for (let i = -4; i <= 4; i++) {
    box(street, '#ceb476', i * 1.6, -0.016, 6.8, 1.584, 0.055, 0.42);
    for (let j = -4; j <= 4; j++) box(street, '#f6d99b', i * 1.6 + j * 0.16, 0.014, 6.8, 0.055, 0.018, 0.295);
  }
  box(shop, dark, 0, 1, -1.81, 7, 5, 0.17);
  for (let i = -12; i <= 12; i++) box(shop, i % 3 ? oak : '#803c29', i * 0.27, 1.53, -1.694, 0.255, 3.5, 0.1);
  box(shop, '#ffcd83', 0, 1.67, -1.6, 5.9, 1.54, 0.09);
  for (let i = -10; i <= 10; i++) box(shop, dark, 0.29 * i, 1.65, -1.49, 0.036, 1.65, 0.07);
  for (const y of [1.03, 1.8, 2.37]) box(shop, dark, 0, y, -1.49, 6, 0.055, 0.07);
  for (let n = -2; n <= 2; n++) {
    const x = n * 1.22;
    box(shop, ink, x, 2.748, 0.195, 1.18, 0.89, 0.054);
    sign(shop, ['✿', 'う', 'ど', 'ん', '✿'][n + 2], x, 2.728, 0.229, 0.92, 0.74, '#271f2c', '#ffe1a8');
  }
  box(shop, oak, 0, 3.32, 0, 7.4, 0.29, 1.02);
  for (let i = -17; i <= 17; i++) drum(shop, '#374354', i * 0.222, 3.62, -0.51, 0.232, 2.9).rotation.x = 1.32;
  box(shop, dark, 0, 0.5, -0.08, 4.82, 1, 0.54);
  for (let i = -15; i <= 15; i++) box(shop, oak, i * 0.153, 0.48, 0.207, 0.133, 0.95, 0.07);
  box(shop, cedar, 0, 1.04, 0, 5, 0.148, 0.793);
  for (const s of [-1, 1]) {
    box(shop, dark, s * 3.13, 1.55, 0, 0.22, 3.3, 0.33);
    const x = s * 1.95;
    drum(shop, dark, x, 2.58, 0.62, 0.042, 1.65);
    oval(shop, red, x, 2.105, 0.62, 0.554, 0.89, 0.554);
    for (const y of [1.69, 2.51]) drum(shop, ink, x, y, 0.62, 0.31, 0.106);
    for (let j = -3; j <= 3; j++)
      drum(shop, '#ff9159', x, 2.105 + 0.087 * j, 0.62, 0.561 - j * j * 0.009, 0.015);
    sign(shop, '麺', x, 2.1, 0.909, 0.286, 0.28, red, rice);
    drum(shop, cedar, s * 1.116, 1.227, 0, 0.18, 0.23);
    for (let k = -2; k <= 2; k++)
      box(shop, rice, s * 1.116 + k * 0.025, 1.403, 0, 0.021, 0.25, 0.02).rotation.z = -k * 0.055;
    for (const n of [1, 2]) {
      const sx = s * n * 0.94;
      drum(shop, dark, sx, 0.318, 0.926, 0.177, 0.636);
      drum(shop, red, sx, 0.65, 0.926, 0.57, 0.148);
    }
    const px = s * 2.86;
    shape(shop, bowl, '#ae6252', px, 0.302, 0.959, 0.67, 0.6, 0.67);
    for (let i = 0; i < 14; i++) {
      const a = i * 2.4;
      oval(
        shop,
        i % 2 ? '#39896a' : '#759d56',
        px + 0.26 * Math.cos(a),
        0.7 + 0.04 * i,
        0.976 + 0.24 * Math.sin(a),
        0.32,
        0.57,
        0.27,
      ).rotation.z = Math.sin(a);
    }
    for (let j = 0; j < 3; j++) {
      box(shop, rice, s * (0.91 + j * 0.39), 1.904, -1.295, 0.336, 0.843, 0.06);
      sign(shop, ['そば', '天ぷら', 'うどん'][j], s * (0.91 + j * 0.39), 2, -1.258, 0.316, 0.268, rice, dark);
    }
  }
  const tray = group(scene, 0, 1.116, 0.14);
  shape(tray, bowl, '#264854', 0, 0.126, 0, 0.64, 0.254, 0.64);
  drum(tray, rice, 0, 0.25, 0, 0.636, 0.025);
  drum(tray, '#dc8832', 0, 0.268, 0, 0.556, 0.014);
  for (let i = 0; i < 6; i++)
    oval(tray, moss, 0.13 * Math.cos(i), 0.281, 0.18 * Math.sin(i), 0.068, 0.024, 0.047);
  oval(tray, rice, 0.11, 0.293, 0.028, 0.214, 0.039, 0.162);
  oval(tray, '#ffbd24', 0.119, 0.316, 0.024, 0.1, 0.04, 0.096);
  batch(street);
  batch(shop);
  batch(tray);
  const host = person(scene, true),
    player = person(scene, false);
  host.root.position.set(0, 0, -0.541);
  player.root.position.set(-0.65, 0, 3.65);
  player.root.rotation.y = Math.PI;
  player.root.scale.setScalar(0.72);
  const shadow = new T.Mesh(
    cylinder,
    new T.MeshBasicMaterial({ transparent: true, opacity: 0.29, color: 0x191326 }),
  );
  shadow.scale.set(1.03, 0.006, 0.653);
  scene.add(shadow);
  return { host, player, shadow, tray, shop };
}

export { group, box, drum, oval, batch, sign, person };
