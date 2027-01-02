import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { __test } from '../js/app.js';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, '..');

function createRafHarness() {
  let nextId = 1;
  const pending = new Map();
  const scheduled = [];
  const canceled = [];

  const raf = (cb) => {
    const id = nextId++;
    pending.set(id, cb);
    scheduled.push(id);
    return id;
  };

  const cancelRaf = (id) => {
    if (pending.has(id)) {
      pending.delete(id);
      canceled.push(id);
    }
  };

  const flushNext = () => {
    const entries = [...pending.entries()];
    pending.clear();
    for (const [, cb] of entries) {
      cb();
    }
    return entries.length;
  };

  return { raf, cancelRaf, pending, scheduled, canceled, flushNext };
}

function createFakeElement(name, ops) {
  const classes = new Set();
  const attrs = new Map();
  const listeners = new Map();
  const styleProps = new Map();

  const el = {
    name,
    dataset: new Proxy({}, {
      set(target, prop, value) {
        ops?.push(`${name}.dataset.${String(prop)}=${value}`);
        target[prop] = String(value);
        return true;
      },
      deleteProperty(target, prop) {
        ops?.push(`${name}.dataset.delete.${String(prop)}`);
        delete target[prop];
        return true;
      },
    }),
    classList: {
      add(...names) {
        for (const n of names) {
          ops?.push(`${name}.classList.add(${n})`);
          classes.add(n);
        }
      },
      remove(...names) {
        for (const n of names) {
          ops?.push(`${name}.classList.remove(${n})`);
          classes.delete(n);
        }
      },
      contains(n) {
        return classes.has(n);
      },
      toggle(n, force) {
        if (force === undefined) {
          if (classes.has(n)) classes.delete(n);
          else classes.add(n);
        } else if (force) {
          classes.add(n);
        } else {
          classes.delete(n);
        }
      },
    },
    style: {
      setProperty(prop, value) {
        ops?.push(`${name}.style.${prop}=${value}`);
        styleProps.set(prop, value);
      },
      getPropertyValue(prop) {
        return styleProps.get(prop) ?? '';
      },
    },
    _innerHTML: '',
    get innerHTML() {
      return this._innerHTML;
    },
    set innerHTML(val) {
      ops?.push(`${name}.innerHTML`);
      this._innerHTML = val;
    },
    removeAttribute(attr) {
      ops?.push(`${name}.removeAttribute(${attr})`);
      attrs.delete(attr);
      if (attr.startsWith('data-')) {
        const camel = attr.slice(5).replace(/-([a-z])/g, (_, c) => c.toUpperCase());
        delete this.dataset[camel];
      }
    },
    replaceChildren() {
      ops?.push(`${name}.replaceChildren()`);
      this._innerHTML = '';
    },
    addEventListener(type, fn, options) {
      if (!listeners.has(type)) listeners.set(type, []);
      listeners.get(type).push({ fn, options });
    },
    dispatch(type, event = {}) {
      for (const { fn } of listeners.get(type) ?? []) {
        fn(event);
      }
    },
    getListeners(type) {
      return listeners.get(type) ?? [];
    },
  };

  Object.defineProperty(el, 'offsetWidth', {
    get() {
      throw new Error(`Forced synchronous layout: ${name}.offsetWidth was read`);
    },
  });

  return el;
}

test('triggerTempUpdatePop batches class removal, avoids offsetWidth, and cancels pending frames on rapid re-trigger', () => {
  const { state, triggerTempUpdatePop } = __test;
  const rafHarness = createRafHarness();
  const ops = [];

  const activeTemp = createFakeElement('activeTemp', ops);
  const atmo1 = createFakeElement('atmo1', ops);
  const atmo2 = createFakeElement('atmo2', ops);
  activeTemp.classList.add('is-updating');
  atmo1.classList.add('is-updating');
  atmo2.classList.add('is-updating');
  ops.length = 0;

  const prevDoc = globalThis.document;
  const prevRaf = globalThis.requestAnimationFrame;
  const prevCancelRaf = globalThis.cancelAnimationFrame;
  const prevSlideEls = state.slideEls;
  const prevSelectedDayIndex = state.selectedDayIndex;

  try {
    globalThis.document = {
      querySelectorAll(selector) {
        assert.equal(selector, '.atmo-value');
        return [atmo1, atmo2];
      },
    };
    globalThis.requestAnimationFrame = rafHarness.raf;
    globalThis.cancelAnimationFrame = rafHarness.cancelRaf;
    state.selectedDayIndex = 0;
    state.slideEls = [{ _refs: { temp: activeTemp } }];
    state.tempUpdateTimer = null;
    state.tempUpdateRaf = null;

    // First click
    triggerTempUpdatePop();
    assert.deepEqual(ops, [
      'activeTemp.classList.remove(is-updating)',
      'atmo1.classList.remove(is-updating)',
      'atmo2.classList.remove(is-updating)',
    ]);
    assert.equal(rafHarness.pending.size, 1);

    // Rapid second click before rAF runs should cancel first frame and schedule a new one
    ops.length = 0;
    triggerTempUpdatePop();
    assert.equal(rafHarness.canceled.length, 1);
    assert.equal(rafHarness.pending.size, 1);

    // Flush single activation frame
    ops.length = 0;
    rafHarness.flushNext();
    assert.deepEqual(ops, [
      'activeTemp.classList.add(is-updating)',
      'atmo1.classList.add(is-updating)',
      'atmo2.classList.add(is-updating)',
    ]);
    assert.equal(state.tempUpdateRaf, null);
    assert.ok(state.tempUpdateTimer !== null);
  } finally {
    clearTimeout(state.tempUpdateTimer);
    state.tempUpdateTimer = null;
    state.tempUpdateRaf = null;
    state.slideEls = prevSlideEls;
    state.selectedDayIndex = prevSelectedDayIndex;
    globalThis.document = prevDoc;
    globalThis.requestAnimationFrame = prevRaf;
    globalThis.cancelAnimationFrame = prevCancelRaf;
  }
});

test('transitionSlideStage batches setup writes before one activation frame and cancels pending frame on rapid switch', () => {
  const { state, transitionSlideStage } = __test;
  const rafHarness = createRafHarness();
  const ops = [];

  const slide = createFakeElement('slide', ops);
  slide.dataset.renderedStage = 'amanecer';
  slide._refs = {
    bgPrev: createFakeElement('bgPrev', ops),
    emblemPrev: createFakeElement('emblemPrev', ops),
    bgCurr: createFakeElement('bgCurr', ops),
    emblemCurr: createFakeElement('emblemCurr', ops),
  };
  ops.length = 0;

  const prevRaf = globalThis.requestAnimationFrame;
  const prevCancelRaf = globalThis.cancelAnimationFrame;

  try {
    globalThis.requestAnimationFrame = rafHarness.raf;
    globalThis.cancelAnimationFrame = rafHarness.cancelRaf;

    transitionSlideStage(slide, 0, 'tormenta');

    // Before rAF flushes: no is-exiting added and no data-reveal set yet
    assert.equal(slide._refs.bgPrev.classList.contains('is-exiting'), false);
    assert.equal(slide._refs.emblemPrev.classList.contains('is-exiting'), false);
    assert.equal(slide._refs.bgCurr.dataset.reveal, undefined);
    assert.equal(slide.dataset.renderedStage, 'tormenta');
    assert.ok(state.slideStageRafs.has(slide));

    const firstStageRaf = state.slideStageRafs.get(slide);

    // Rapid second stage switch before rAF runs cancels the first stage transition frame
    transitionSlideStage(slide, 0, 'nieve');
    assert.ok(rafHarness.canceled.includes(firstStageRaf));
    assert.equal(slide.dataset.renderedStage, 'nieve');

    // Flush animation frames: activates bgPrev, emblemPrev, and bgCurr.dataset.reveal together
    ops.length = 0;
    rafHarness.flushNext();
    assert.equal(slide._refs.bgPrev.classList.contains('is-exiting'), true);
    assert.equal(slide._refs.emblemPrev.classList.contains('is-exiting'), true);
    assert.equal(slide._refs.bgCurr.dataset.reveal, 'nieve');
    assert.equal(state.slideStageRafs.has(slide), false);
    assert.ok(state.slideStageTimers.has(slide));

    // Immediate transition cancels any pending stage frame
    transitionSlideStage(slide, 0, 'lluvia');
    const pendingRaf = state.slideStageRafs.get(slide);
    assert.ok(pendingRaf !== undefined);
    transitionSlideStage(slide, 0, 'noche', { immediate: true });
    assert.ok(rafHarness.canceled.includes(pendingRaf));
    assert.equal(state.slideStageRafs.has(slide), false);
  } finally {
    clearTimeout(state.slideStageTimers.get(slide));
    clearTimeout(state.slideEnterTimers.get(slide));
    state.slideStageTimers.delete(slide);
    state.slideEnterTimers.delete(slide);
    state.slideStageRafs.delete(slide);
    globalThis.requestAnimationFrame = prevRaf;
    globalThis.cancelAnimationFrame = prevCancelRaf;
  }
});

test('hourly scroll updates coalesce into one animation frame with zero synchronous layout reads', () => {
  const { state, els, initHourlyScrollHints, scheduleHourlyScrollControlsUpdate } = __test;
  const rafHarness = createRafHarness();
  let geometryReads = 0;

  const prevRaf = globalThis.requestAnimationFrame;
  const prevCancelRaf = globalThis.cancelAnimationFrame;
  const prevHourlyList = els.hourlyList;
  const prevHourlyPrevBtn = els.hourlyPrevBtn;
  const prevHourlyNextBtn = els.hourlyNextBtn;

  try {
    globalThis.requestAnimationFrame = rafHarness.raf;
    globalThis.cancelAnimationFrame = rafHarness.cancelRaf;
    state.hourlyScrollRaf = null;

    els.hourlyPrevBtn = { disabled: false };
    els.hourlyNextBtn = { disabled: false };
    els.hourlyList = {
      get scrollWidth() {
        geometryReads += 1;
        return 1200;
      },
      get clientWidth() {
        geometryReads += 1;
        return 400;
      },
      get scrollLeft() {
        geometryReads += 1;
        return 0;
      },
    };

    // Simulate renderHourly -> initHourlyScrollHints + renderSelectedDayWorkspace -> scheduleHourlyScrollControlsUpdate
    initHourlyScrollHints();
    scheduleHourlyScrollControlsUpdate();
    scheduleHourlyScrollControlsUpdate();

    assert.equal(geometryReads, 0, 'no synchronous geometry reads before rAF');
    assert.equal(rafHarness.scheduled.length, 1, 'multiple updates must deduplicate into one rAF');

    rafHarness.flushNext();
    assert.equal(state.hourlyScrollRaf, null);
    assert.equal(els.hourlyPrevBtn.disabled, true);
    assert.equal(els.hourlyNextBtn.disabled, false);
    assert.ok(geometryReads > 0);
  } finally {
    state.hourlyScrollRaf = null;
    els.hourlyList = prevHourlyList;
    els.hourlyPrevBtn = prevHourlyPrevBtn;
    els.hourlyNextBtn = prevHourlyNextBtn;
    globalThis.requestAnimationFrame = prevRaf;
    globalThis.cancelAnimationFrame = prevCancelRaf;
  }
});

test('initPosterParallax caches poster rect, invalidates on scroll, refreshes on ResizeObserver, and guards offscreen hover', () => {
  const { state, els, initPosterParallax } = __test;
  const rafHarness = createRafHarness();
  const windowListeners = new Map();
  let rectReads = 0;
  let currentRect = { left: 0, top: 0, width: 400, height: 600 };
  let resizeCallback = null;

  const poster = createFakeElement('poster');
  poster.getBoundingClientRect = () => {
    rectReads += 1;
    return currentRect;
  };

  class FakeResizeObserver {
    constructor(cb) {
      resizeCallback = cb;
    }
    observe() {}
    disconnect() {}
  }

  const prevWindow = globalThis.window;
  const prevResizeObserver = globalThis.ResizeObserver;
  const prevRaf = globalThis.requestAnimationFrame;
  const prevCancelRaf = globalThis.cancelAnimationFrame;
  const prevPoster = els.poster;

  try {
    globalThis.window = {
      matchMedia: () => ({ matches: true }),
      addEventListener(type, fn, options) {
        if (!windowListeners.has(type)) windowListeners.set(type, []);
        windowListeners.get(type).push({ fn, options });
      },
    };
    globalThis.ResizeObserver = FakeResizeObserver;
    globalThis.requestAnimationFrame = rafHarness.raf;
    globalThis.cancelAnimationFrame = rafHarness.cancelRaf;

    els.poster = poster;
    state.motionPaused = false;
    state.isPosterOffscreen = false;

    initPosterParallax();

    // Scroll listener must be passive
    const scrollEntries = windowListeners.get('scroll') ?? [];
    assert.equal(scrollEntries.length, 1);
    assert.equal(scrollEntries[0].options?.passive, true);

    // pointerenter measures once, then 30 pointermoves do 0 additional rect reads
    poster.dispatch('pointerenter');
    assert.equal(rectReads, 1);

    for (let i = 0; i < 30; i += 1) {
      poster.dispatch('pointermove', { clientX: 50 + i * 10, clientY: 100 + i * 5 });
      rafHarness.flushNext();
    }
    assert.equal(rectReads, 1, '30 pointermove events must reuse cached rect');

    // Scroll invalidates cache -> next pointermove lazily re-measures once
    scrollEntries[0].fn();
    poster.dispatch('pointermove', { clientX: 200, clientY: 300 });
    assert.equal(rectReads, 2);
    poster.dispatch('pointermove', { clientX: 210, clientY: 310 });
    assert.equal(rectReads, 2);
    rafHarness.flushNext();

    // ResizeObserver refreshes cached rect
    currentRect = { left: 10, top: 20, width: 500, height: 700 };
    resizeCallback();
    assert.equal(rectReads, 3);

    // Offscreen guard prevents pointermove and commit from measuring or writing styles
    state.isPosterOffscreen = true;
    scrollEntries[0].fn();
    poster.dispatch('pointermove', { clientX: 250, clientY: 350 });
    assert.equal(rectReads, 3, 'offscreen pointermove must return early without measuring');
    assert.equal(rafHarness.pending.size, 0, 'offscreen pointermove must not schedule rAF');

    // Commit guard when poster becomes offscreen after rAF was queued
    state.isPosterOffscreen = false;
    poster.dispatch('pointermove', { clientX: 10, clientY: 20 });
    assert.equal(rafHarness.pending.size, 1);
    const prevPx = poster.style.getPropertyValue('--poster-px');
    state.isPosterOffscreen = true;
    rafHarness.flushNext();
    assert.equal(poster.style.getPropertyValue('--poster-px'), prevPx, 'offscreen commit must return early');
  } finally {
    state.isPosterOffscreen = false;
    state.motionPaused = false;
    state.posterParallaxResizeObserver = null;
    els.poster = prevPoster;
    globalThis.window = prevWindow;
    globalThis.ResizeObserver = prevResizeObserver;
    globalThis.requestAnimationFrame = prevRaf;
    globalThis.cancelAnimationFrame = prevCancelRaf;
  }
});

test('js/app.js contains zero forced offsetWidth reflows and attaches window resize only as ResizeObserver fallback', () => {
  const appJs = fs.readFileSync(path.join(REPO_ROOT, 'js/app.js'), 'utf8');
  assert.doesNotMatch(appJs, /\boffsetWidth\b/, 'js/app.js must not read offsetWidth to force layout');
  assert.match(
    appJs,
    /if\s*\(els\.hourlyList\s*&&\s*typeof ResizeObserver\s*!==\s*'undefined'\)\s*\{[\s\S]*?new ResizeObserver\(scheduleHourlyScrollControlsUpdate\)[\s\S]*?\}\s*else\s*\{\s*window\.addEventListener\('resize',\s*scheduleHourlyScrollControlsUpdate,\s*\{\s*passive:\s*true\s*\}\);/,
    'bindEvents must only attach window resize fallback when ResizeObserver is unavailable',
  );
  assert.match(
    appJs,
    /for\s*\(const rafId of state\.slideStageRafs\.values\(\)\)\s*cancelAnimationFrame\(rafId\);/,
    'ensurePosterPool must cancel pending slideStageRafs when rebuilding the slide pool',
  );
});
