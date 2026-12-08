const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ConsoleAccess, DURATION, SEQUENCE, STORAGE_KEY } = require('../server/console-access.js');

function fixture() {
  let now = 100000;
  const values = new Map();
  const storage = { getItem: k => values.get(k), setItem: (k, v) => values.set(k, v), removeItem: k => values.delete(k) };
  const access = new ConsoleAccess(storage, () => now);
  const enter = (keys = SEQUENCE, options = {}) => keys.map(k => access.press(k, { mainScreen: true, ...options }));
  return { access, storage, enter, time: t => { now = t; }, now: () => now };
}
test('hidden at boot; exact code unlocks and consumes final A', () => {
  const f = fixture();
  assert.equal(f.access.isUnlocked(), false);
  assert.deepEqual(f.enter(), [...Array(9).fill(false), true]);
  assert.equal(f.access.isUnlocked(), true);
});
test('wrong keys, repeats and code outside the main screen do not unlock', () => {
  const f = fixture();
  f.enter([...SEQUENCE.slice(0, 5), 'Enter', ...SEQUENCE.slice(5)]);
  assert.equal(f.access.isUnlocked(), false);
  f.enter(SEQUENCE, { repeat: true });
  f.enter(SEQUENCE, { mainScreen: false });
  assert.equal(f.access.isUnlocked(), false);
  f.enter(SEQUENCE.slice(0, 4));
  f.access.press('ArrowDown', { mainScreen: false });
  f.enter(SEQUENCE.slice(4));
  assert.equal(f.access.isUnlocked(), false);
});
test('held Up is not a second Up; overlapping prefixes and uppercase B/A work', () => {
  const f = fixture();
  f.enter(['ArrowUp']);
  f.enter(['ArrowUp'], { repeat: true });
  f.enter(SEQUENCE.slice(2));
  assert.equal(f.access.isUnlocked(), false);
  f.enter(['ArrowUp', ...SEQUENCE.slice(0, 8), 'B', 'A']);
  assert.equal(f.access.isUnlocked(), true);
});
test('deadline is fixed, survives reload, expires at 5 minutes and needs a new code', () => {
  const f = fixture(); f.enter();
  const deadline = f.now() + 5 * 60 * 1000;
  f.time(deadline - 1); f.enter();
  assert.equal(f.access.deadline, deadline, 're-entering code must not extend the window');
  const reloaded = new ConsoleAccess(f.storage, f.now);
  assert.equal(reloaded.isUnlocked(), true);
  f.time(deadline);
  assert.equal(reloaded.isUnlocked(), false);
  assert.equal(f.storage.getItem(STORAGE_KEY), undefined);
  assert.equal(new ConsoleAccess(f.storage, f.now).isUnlocked(), false);
  f.enter();
  assert.equal(f.access.deadline, deadline + DURATION);
});
test('waking after a long suspension cannot preserve an expired unlock', () => {
  const f = fixture(); f.enter(); f.time(f.now() + DURATION * 2);
  assert.equal(f.access.isUnlocked(), false);
});
test('unavailable or malformed browser storage does not break the menu', () => {
  const storage = { getItem() { throw Error(); }, setItem() { throw Error(); }, removeItem() { throw Error(); } };
  const access = new ConsoleAccess(storage);
  SEQUENCE.forEach(k => access.press(k, { mainScreen: true }));
  assert.equal(access.isUnlocked(), true);
  const f = fixture(); f.storage.setItem(STORAGE_KEY, 'Infinity');
  assert.equal(new ConsoleAccess(f.storage, f.now).isUnlocked(), false);
});
