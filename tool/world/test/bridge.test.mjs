import test from 'node:test';
import assert from 'node:assert/strict';
import { bridge } from '../contracts/protocol.mjs';
import { frameWindow } from '../src/frame-window.mjs';

test('each minute counts only contiguous movement, including long frames', () => {
  const sample = frameWindow();
  sample(0, true);
  sample(200, true);
  sample(210, false);
  sample(100000, true);
  for (let i = 1; i < 2990; i++) assert.equal(sample(100000 + i * 20, true), undefined);
  const stats = sample(159800, true);
  assert.deepEqual(stats, { frames: 2991, p95: 20, max: 200 });
  assert.equal(sample(159820, true), undefined);
});

test('only ordered commands in the active session change the scene', () => {
  const events = [],
    sent = [];
  const port = bridge(
    'abc',
    (s) => sent.push(JSON.parse(s)),
    (x) => events.push(x),
  );
  const one = { v: 1, session: 'abc', type: 'focusNpc', seq: 1 };
  for (const variant of [{ v: 2 }, { session: 'old' }, { seq: 2 }, { type: 'award' }])
    port.accept(JSON.stringify({ ...one, ...variant }));
  for (const raw of ['{', 'null', ' '.repeat(257), JSON.stringify(one), JSON.stringify(one)])
    port.accept(raw);
  port.accept(JSON.stringify({ ...one, seq: 2, type: 'resumeWalk' }));
  assert.deepEqual(events, ['focusNpc', 'resumeWalk']);
  port.emit('ready');
  port.emit('award');
  port.emit('interactionRequested');
  assert.deepEqual(sent, [
    { ...one, type: 'ready' },
    { ...one, type: 'interactionRequested', seq: 2 },
  ]);
});

test('Only known locations cross the Android boundary without learner text', () => {
  const sent = [];
  const port = bridge(
    'town',
    (s) => sent.push(JSON.parse(s)),
    () => {},
  );
  for (const id of ['__proto__', 'sample text', 'street', 'shrine']) port.location(id);
  assert.deepEqual(
    sent.map((e) => [e.seq, e.type, e.place]),
    [
      [1, 'location', 'street'],
      [2, 'location', 'shrine'],
    ],
  );
});

test('Time simulation stays inside a day and cannot submit progress', () => {
  const sent = [];
  const port = bridge(
    'abc',
    (s) => sent.push(JSON.parse(s)),
    () => {},
  );
  for (const hour of [-1, 24, 3.7, null, '6']) port.clock(hour, 0);
  port.clock(9, 3);
  for (const shift of [0, 6, 12, 18]) port.clock((21 + shift) % 24, shift);
  assert.deepEqual(
    sent.map((e) => [e.seq, e.hour, e.offset]),
    [
      [1, 21, 0],
      [2, 3, 6],
      [3, 9, 12],
      [4, 15, 18],
    ],
  );
});
test('Journal navigation rejects unknown locations and accepts a valid destination', () => {
  const events = [];
  const port = bridge(
    'town',
    () => {},
    (x) => events.push(x),
  );
  for (const type of ['go:unknown', 'go:__proto__', 'go:station']) {
    port.accept(JSON.stringify({ v: 1, session: 'town', type, seq: 1 }));
  }
  assert.deepEqual(events, ['go:station']);
});
