import * as T from 'three';
import { makeShop } from './ramen';
import { bridge } from '../contracts/protocol.mjs';
import { frameWindow } from './frame-window.mjs';

import { buildTown, lighting, ids, type Place } from './town';
import { journey, places, project } from './harumachi.mjs';
const hud = document.querySelector<HTMLElement>('#hud')!;
const choose = document.querySelector<HTMLButtonElement>('#choose')!;
const dest = document.querySelector<HTMLElement>('#dest')!;
const local = document.querySelector<HTMLButtonElement>('#local')!;
let path: { x: number; z: number }[] = [];
let destination: Place | null = null;
let near: Place | null = null;
const native = (
  window as Window & { Bunly?: { postMessage: (raw: string) => void; onmessage: (e: MessageEvent) => void } }
).Bunly;
const stick = document.querySelector<HTMLElement>('#stick')!;
let festival = false,
  guest = false,
  focused = false,
  served = false,
  reduced = false,
  lost = false;
const move = new T.Vector2(),
  goal = new T.Vector3();
let walking = false,
  yaw = 0,
  stickId = -1;
function stop() {
  path = [];
  destination = null;
  choose.textContent = 'Đi đến';
  move.set(0, 0);
  walking = false;
  stickId = -1;
  stick.firstElementChild!.removeAttribute('style');
}
const destinations = new Map<string, HTMLButtonElement>();
function command(type: string) {
  if (type.startsWith('go:')) {
    if (!focused) destinations.get(type.slice(3))?.click();
    return;
  }
  if (type === 'focusNpc' || type === 'focusGuest' || type === 'resumeWalk') {
    stop();
    guest = type === 'focusGuest';
    focused = guest || type === 'focusNpc';
    stick.hidden = focused;
    hud.hidden = focused;
    dest.hidden = true;
    local.hidden = !focused || !!native;
    local.textContent = 'Quay lại';
  } else if (type === 'reaction') served = true;
  else if (type === 'festival') festival = true;
  else reduced = type === 'reduce';
}
const port = bridge(location.hash.slice(1), (raw: string) => native?.postMessage(raw), command);
if (native) native.onmessage = (e) => port.accept(e.data);
function fail() {
  lost = true;
  port.emit('rendererLost');
}
try {
  start();
} catch (e) {
  fail();
  if (!native) throw e;
}

function start() {
  const renderer = new T.WebGLRenderer({ antialias: false, alpha: false, powerPreference: 'low-power' });
  const canvas = renderer.domElement;
  document.body.appendChild(canvas);
  canvas.addEventListener('webglcontextlost', fail);
  const scene = new T.Scene(),
    camera = new T.PerspectiveCamera(60, 1, 0.05, 32);
  const { player, host, shadow, tray, shop } = makeShop(scene);
  const shopBounds = new T.Box3().setFromObject(shop).expandByScalar(0.25);
  const pos = player.root.position;
  const { people, reveal } = buildTown(scene);
  let offset = Number(new URLSearchParams(location.search).get('offset')) || 0;
  const clockButton = document.createElement('button');
  let hour = 0;
  function clock() {
    const now = new Date();
    hour = (now.getHours() + offset) % 24;
    lighting(scene, hour);
    clockButton.textContent =
      (offset ? 'Xem thử' : 'Giờ thực') +
      ' · ' +
      String(hour).padStart(2, '0') +
      ':' +
      String(now.getMinutes()).padStart(2, '0') +
      '  ↻';
    if (ready) port.clock(hour, offset);
  }
  setInterval(clock, 60000);
  choose.onclick = () => {
    if (walking) stop();
    else dest.hidden = !dest.hidden;
  };
  local.onclick = () => command('resumeWalk');
  for (const id of ids) {
    const button = document.createElement('button');
    button.textContent = places[id].title;
    const jp = document.createElement('small');
    jp.textContent = places[id].jp;
    button.append(jp);
    button.onclick = () => {
      stop();
      dest.hidden = true;
      path = journey(pos.x, pos.z, id);
      destination = id;
      choose.textContent = 'Dừng';
      walking = true;
      goal.set(path[0].x, 0, path[0].z);
      path.shift();
    };
    destinations.set(id, button);
    dest.append(button);
  }

  clockButton.onclick = () => {
    offset = (offset + 6) % 24;
    clock();
  };
  dest.append(clockButton);
  let autoYaw = false;
  const angle = (id: Place) =>
    id === 'home' ? Math.PI / 2 : id === 'shrine' ? -Math.PI / 2 : id === 'station' ? Math.PI : 0;
  let targetYaw = 0;
  const initial = ids.find((id) => id === new URLSearchParams(location.search).get('place')) ?? 'ramen';
  near = initial;
  pos.set(places[initial].x, 0, places[initial].z);
  yaw = angle(initial);
  player.root.rotation.y = yaw + Math.PI;

  const resize = () => {
    camera.aspect = innerWidth / Math.max(innerHeight, 1);
    camera.updateProjectionMatrix();
    renderer.setSize(innerWidth, Math.max(1, innerHeight));
  };
  resize();
  window.addEventListener('resize', resize);
  const rain = new Float32Array(180 * 3);
  for (let i = 0; i < rain.length; i += 3) {
    rain[i] = Math.random() * 11 - 5.5;
    rain[i + 1] = Math.random() * 6;
    rain[i + 2] = 1 + Math.random() * 7;
  }
  const geo = new T.BufferGeometry();
  geo.setAttribute('position', new T.BufferAttribute(rain, 3));
  const drops = new T.Points(
    geo,
    new T.PointsMaterial({ color: 0xcbeaff, size: 0.026, opacity: 0.57, transparent: true }),
  );
  scene.add(drops);
  const petals = new T.Points(geo, new T.PointsMaterial({ color: 0xffb4cb, size: 0.085 }));
  petals.position.z = 6.5;
  scene.add(petals);
  const ray = new T.Raycaster();
  const tap = new T.Vector2();
  const ground = new T.Plane(new T.Vector3(0, 1, 0), 0);
  let drag = 0,
    startX = 0,
    startY = 0;
  canvas.onpointerdown = (e) => {
    if (focused || !e.isPrimary) return;
    canvas.setPointerCapture(e.pointerId);
    startX = e.clientX;
    startY = e.clientY;
    drag = yaw;
    dest.hidden = true;
  };
  canvas.onpointermove = (e) => {
    if (!focused && canvas.hasPointerCapture(e.pointerId)) {
      autoYaw = false;
      yaw = drag + (startX - e.clientX) * 0.008;
    }
  };
  canvas.onpointerup = (e) => {
    if (
      focused ||
      !canvas.hasPointerCapture(e.pointerId) ||
      Math.hypot(startX - e.clientX, startY - e.clientY) > 9
    )
      return;
    tap.set((2 * e.clientX) / innerWidth - 1, 1 - (2 * e.clientY) / innerHeight);
    ray.setFromCamera(tap, camera);
    if (near) {
      const resident = people.find((p) => p.id === near && ray.intersectObject(p.actor.root, true).length);
      if (resident || (near === 'ramen' && ray.intersectObject(host.root, true).length)) {
        const second = resident && places[near].residents[1] === resident.name;
        if (native) port.emit(second ? 'guestRequested' : 'interactionRequested');
        else command(second ? 'focusGuest' : 'focusNpc');
        return;
      }
    }
    if (ray.ray.intersectPlane(ground, goal)) {
      stop();
      const q = project(goal.x, goal.z)!;
      goal.set(q.x, 0, q.z);
      walking = true;
    }
  };
  function steer(e: PointerEvent) {
    const rect = stick.getBoundingClientRect();
    move.set(e.clientX - rect.left - 46, e.clientY - rect.top - 46).clampLength(0, 31);
    (stick.firstElementChild as HTMLElement).style.transform = 'translate(' + move.x + 'px,' + move.y + 'px)';
    move.divideScalar(31);
  }
  stick.onpointerdown = (e) => {
    if (stickId !== -1) return;
    stop();
    autoYaw = false;
    stickId = e.pointerId;
    stick.setPointerCapture(stickId);
    steer(e);
  };
  stick.onpointermove = (e) => {
    if (e.pointerId === stickId) steer(e);
  };
  stick.onlostpointercapture = (e) => {
    if (e.pointerId === stickId) stop();
  };
  window.addEventListener('blur', stop);
  const sample = frameWindow();
  document.addEventListener('visibilitychange', () => {
    stop();
    sample(performance.now(), false);
  });
  let last = 0,
    phase = 0,
    slow = 0,
    light = false,
    ready = false;
  const step = new T.Vector3(),
    target = new T.Vector3(),
    look = new T.Vector3();
  function draw(now: number) {
    if (lost) return;
    const ms = now - last,
      dt = Math.min(ms * 0.001, 0.05),
      t = now * 0.001;
    last = now;
    if (ms > 37 && ms < 250) slow++;
    else slow = Math.max(0, slow - 1);
    if (slow > 40 && !light) {
      light = true;
      renderer.setPixelRatio(0.78);
      resize();
    }
    petals.visible = festival && (!focused || near === 'plaza');
    drops.visible = !festival && !light && !reduced && !focused;
    if (drops.visible || (petals.visible && !light && !reduced)) {
      petals.position.x = Math.sin(t * 0.7) * 0.7;
      for (let i = 1; i < rain.length; i += 3) rain[i] = (rain[i] + 6 - (festival ? 1 : 5) * dt) % 6;
      geo.attributes.position.needsUpdate = true;
    }
    step.set(move.x, 0, move.y).applyAxisAngle(T.Object3D.DEFAULT_UP, yaw);
    if (walking) {
      step.subVectors(goal, pos);
      if (step.length() < 0.075) {
        pos.copy(goal);
        const next = path.shift();
        if (next) goal.set(next.x, 0, next.z);
        else {
          if (destination) {
            targetYaw = angle(destination);
            player.root.rotation.y = targetYaw + Math.PI;
            autoYaw = true;
          }
          stop();
        }
        step.setScalar(0);
      } else {
        step.normalize();
        if (destination) {
          targetYaw =
            path.length === 0 && pos.distanceTo(goal) < 2.5
              ? angle(destination)
              : Math.atan2(-step.x, -step.z);
          autoYaw = true;
        }
      }
    }
    if (autoYaw) {
      const diff = targetYaw - yaw;
      yaw += Math.atan2(Math.sin(diff), Math.cos(diff)) * (reduced ? 1 : 1 - Math.exp(-6 * dt));
    }
    const previousX = pos.x,
      previousZ = pos.z;
    if (step.length() > 0.05) {
      const stride = walking ? Math.min(pos.distanceTo(goal), dt * 4.4) : dt * 2.85;
      const point = project(pos.x + step.x * stride, pos.z + step.z * stride)!;
      pos.set(point.x, 0, point.z);
      if (walking && Math.hypot(previousX - pos.x, previousZ - pos.z) < 0.00001) stop();
    }
    const here = ids.find((id) => Math.hypot(pos.x - places[id].x, pos.z - places[id].z) < 2.25) ?? null;
    if (ready && !focused && near !== here) {
      near = here;
      port.location(near ?? 'street');
    }
    for (const { actor, id, name } of people) {
      const v = actor.root.position;
      const dist = pos.distanceTo(v);
      actor.root.visible = dist < (light ? 6 : 11) && (!focused || near === id);
      if (!actor.root.visible) continue;
      actor.root.rotation.y = Math.atan2(pos.x - v.x, pos.z - v.z);
      actor.arms[1].rotation.x = dist < 3 && !reduced && !light ? -0.95 + 0.24 * Math.sin(t * 5) : 0;
      const reading = name === 'Jun' || (name === 'Hana' && hour >= 18);
      const eating = name === 'Haru' && hour >= 11 && hour < 15;
      const animate = !reduced && !light && !focused && dist > 2.55;
      actor.head.rotation.x = animate && (reading || eating) ? 0.25 + 0.07 * Math.sin(t * 2) : 0;
      actor.arms[0].rotation.x =
        animate && (reading || eating) ? -1.08 - (eating ? 0.52 * Math.sin(t * 3) : 0) : 0;
      if (animate && reading) actor.arms[1].rotation.x = -1.08;
      actor.eyes.scale.y = !light && !reduced && (t + v.x + 15) % 4 < 0.12 ? 0.1 : 1;
    }
    const moving = Math.hypot(pos.x - previousX, pos.z - previousZ) > 0.0001;
    const stats = sample(now, moving && !focused && !document.hidden);
    if (stats) port.report(stats);
    if (moving) {
      phase += dt * 10;
      player.root.rotation.y = Math.atan2(step.x, step.z);
    }

    shadow.position.set(pos.x, 0.014, pos.z);
    const swing = moving && !reduced ? Math.sin(phase) * 0.52 : 0;
    player.legs.forEach((limb, i) => {
      limb.rotation.x = i ? swing : -swing;
      player.arms[i].rotation.x = -limb.rotation.x;
    });
    host.head.rotation.y = focused ? 0 : Math.atan2(pos.x, pos.z + 1) * 0.68;
    host.head.rotation.x = reduced ? 0 : 0.055 * Math.sin(t * 2) + (served ? 0.09 : 0);
    host.eyes.scale.y = !reduced && t % 4.1 < 0.13 ? 0.12 : 1;
    host.arms[1].rotation.x = served ? -1.15 : focused ? -0.78 : 0;

    const distance = Math.max(3.15, Math.min(5.1, 2.65 / camera.aspect));
    if (focused && near && (near !== 'ramen' || guest)) {
      const name = places[near].residents[guest ? 1 : 0] ?? places[near].residents[0];
      const npc = people.find((p) => p.name === name)!.actor.root;
      look.copy(npc.position);
      look.y = 1.12;
      target.set(Math.sin(npc.rotation.y) * 2.35, 0.44, Math.cos(npc.rotation.y) * 2.35).add(look);
    } else if (focused) {
      target.set(0.12, 1.89, Math.max(1.94, Math.min(2.8, 1.33 / camera.aspect)));
      look.set(0, 1.42, -0.54);
    } else {
      target.set(pos.x + distance * Math.sin(yaw), 3.65, pos.z + distance * Math.cos(yaw));
      look.set(pos.x, 1.48, pos.z);
    }
    camera.position.lerp(target, reduced || !ready ? 1 : 1 - Math.exp(-dt * 9));
    camera.lookAt(look);
    player.root.visible = !focused;
    reveal(camera.position, look);
    shop.visible = focused || !shopBounds.containsPoint(camera.position);
    host.root.visible = shop.visible;
    tray.visible = served && shop.visible;
    renderer.render(scene, camera);
    if (!ready) {
      ready = true;
      port.emit('ready');
      clock();
      port.location(near ?? 'street');
    }
    requestAnimationFrame(draw);
  }
  requestAnimationFrame(draw);
}
