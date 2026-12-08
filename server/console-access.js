/* Main-menu Konami unlock. The stored deadline survives a menu reload, never
 * slides with activity, and is checked again after a suspended tab wakes up. */
(function (root) {
  'use strict';
  const SEQUENCE = ['ArrowUp', 'ArrowUp', 'ArrowDown', 'ArrowDown',
    'ArrowLeft', 'ArrowRight', 'ArrowLeft', 'ArrowRight', 'b', 'a'];
  const DURATION = 30 * 60 * 1000;
  const STORAGE_KEY = 'arcade.consoleDeadline';
  class ConsoleAccess {
    constructor(storage, now = Date.now) {
      this.storage = storage;
      this.now = now;
      this.keys = [];
      this.deadline = 0;
      try { this.deadline = Number(storage?.getItem(STORAGE_KEY)) || 0; } catch {}
      // Reject malformed state; a reload must not create a fresh window.
      if (!Number.isFinite(this.deadline) || this.deadline > now() + DURATION) this.deadline = 0;
      this.isUnlocked();
    }
    resetSequence() { this.keys = []; }
    isUnlocked() {
      if (this.deadline <= this.now()) {
        this.deadline = 0;
        try { this.storage?.removeItem(STORAGE_KEY); } catch {}
      }
      return this.deadline > 0;
    }
    press(key, { mainScreen = false, repeat = false } = {}) {
      if (!mainScreen) { this.resetSequence(); return false; }
      if (repeat) return false;
      key = key.length === 1 ? key.toLowerCase() : key;
      this.keys.push(key);
      // Retain the longest suffix that could still begin the sequence.
      while (this.keys.length && !this.keys.every((k, i) => k === SEQUENCE[i])) this.keys.shift();
      if (this.keys.length !== SEQUENCE.length) return false;
      this.resetSequence();
      if (!this.isUnlocked()) {
        this.deadline = this.now() + DURATION;
        try { this.storage?.setItem(STORAGE_KEY, String(this.deadline)); } catch {}
      }
      return true; // Consume the final A, including while already unlocked.
    }
  }
  if (typeof module !== 'undefined' && module.exports) module.exports = { ConsoleAccess, DURATION, SEQUENCE, STORAGE_KEY };
  else root.ConsoleAccess = ConsoleAccess;
})(globalThis);
