import {
  STAGES,
  resolveStage,
  resolveDayStage,
  describeWmoCode,
  buildEditorialBrief,
  buildDayEditorialBrief,
  renderStageAtmosphere,
  renderStageEmblem,
  renderMiniIcon,
  convertTemp,
  formatTemp,
  formatWindDir,
  formatVisibility,
  formatUvLevel,
  formatClockTime,
} from './stages.js';

import {
  fetchWeather,
  searchCities,
  reverseGeocode,
} from './weather-api.js';

import {
  DEFAULT_CITY,
  QUICK_CITIES,
  WEATHER_CACHE_FRESH_MS,
  loadSavedLocation,
  saveLocation,
  loadCachedWeather,
  saveCachedWeather,
  isNearLocation,
  loadRecents,
  addRecentCity,
  loadUnit,
  saveUnit,
  formatLocationSubtitle,
  requestBrowserPosition,
} from './location.js';

const state = {
  location: null,
  weather: null,
  unit: loadUnit(),
  stageOverride: 'live',
  selectedDayIndex: 0,
  visualDayIndex: 0,
  pendingDayIndex: null,
  pendingScrollOrigin: null,
  pendingStartedAt: 0,
  lastAnnouncedDayIndex: 0,
  renderedDaysSig: '',
  slideEls: [],
  markerEls: [],
  dailyRowEls: [],
  hourlyItemEls: [],
  hourlyEmptyEl: null,
  slideStageTimers: new Map(),
  slideEnterTimers: new Map(),
  trackScrollRaf: null,
  trackSettleTimer: null,
  trackResizeObserver: null,
  isProgrammaticSnap: false,
  recents: loadRecents(),
  isComposing: false,
  isLoading: true,
  retryLocation: null,
  locationRequestSeq: 0,
  weatherAbort: null,
  searchAbort: null,
  searchTimer: null,
  lastGeoFailedReason: null,
  banner: null,
  lastBannerAnnouncement: '',
  hasRenderedOnce: false,
  motionPaused: false,
  isPageHidden: false,
  isPosterOffscreen: false,
  posterVisibilityObserver: null,
  scrollObserver: null,
  observedScrollReveals: new WeakSet(),
  hourlyHintsObserver: null,
  hourlyHintsFirst: null,
  hourlyHintsLast: null,
  hourlyScrollRaf: null,
  hourlyResizeObserver: null,
  tempUpdateTimer: null,
  deferredInstallPrompt: null,
};

const els = {};

function cacheElements() {
  els.metaThemeColor = document.getElementById('meta-theme-color');
  els.poster = document.getElementById('mood-poster');
  els.posterTrack = document.getElementById('poster-track');
  els.posterLoader = document.getElementById('poster-loader');
  els.posterLoaderSpinner = document.getElementById('poster-loader-spinner');
  els.posterLoaderMsg = document.getElementById('poster-loader-msg');
  els.loaderCityTrigger = document.getElementById('loader-city-trigger');
  els.loaderRetryBtn = document.getElementById('loader-retry-btn');
  els.posterCityTrigger = document.getElementById('poster-city-trigger');
  els.posterCityName = document.getElementById('poster-city-name');
  els.posterGpsTrigger = document.getElementById('poster-gps-trigger');
  els.posterMotionToggleBtn = document.getElementById('poster-motion-toggle-btn');
  els.posterMotionToggleLabel = document.getElementById('poster-motion-toggle-label');
  els.moodtimeMarkBtn = document.getElementById('moodtime-mark-btn');
  els.stageHeading = document.getElementById('stage-heading');
  els.posterScrollCueLabel = document.getElementById('poster-scroll-cue-label');

  els.posterDayNav = document.getElementById('poster-day-nav');
  els.dayPrevBtn = document.getElementById('day-prev-btn');
  els.dayNextBtn = document.getElementById('day-next-btn');
  els.dayNavLabel = document.getElementById('day-nav-label');
  els.dayNavDate = document.getElementById('day-nav-date');
  els.posterDayMarkers = document.getElementById('poster-day-markers');

  els.desktopCityTrigger = document.getElementById('desktop-city-trigger');
  els.workspaceCityName = document.getElementById('workspace-city-name');
  els.workspaceCitySub = document.getElementById('workspace-city-sub');
  els.desktopGpsTrigger = document.getElementById('desktop-gps-trigger');
  els.installAppBtn = document.getElementById('install-app-btn');
  els.posterInstallBtn = document.getElementById('poster-install-btn');
  els.unitToggleBtn = document.getElementById('unit-toggle-btn');
  els.unitToggleLabel = document.getElementById('unit-toggle-label');
  els.refreshBtn = document.getElementById('refresh-btn');

  els.statusBanner = document.getElementById('status-banner');
  els.statusBannerMsg = document.getElementById('status-banner-msg');
  els.statusBannerActions = document.getElementById('status-banner-actions');

  els.briefStageTag = document.getElementById('brief-stage-tag');
  els.briefUpdated = document.getElementById('brief-updated');
  els.backToTodayBtn = document.getElementById('back-to-today-btn');
  els.editorialBrief = document.getElementById('editorial-brief');
  els.dailyQuoteText = document.getElementById('moodtime-quote-text');
  els.dailyQuoteAuthor = document.getElementById('moodtime-quote-author');
  els.stagesSwitcherHint = document.getElementById('stages-switcher-hint');
  els.stageSwitcherRow = document.getElementById('stage-switcher-row');
  els.motionToggleBtn = document.getElementById('motion-toggle-btn');
  els.motionToggleLabel = document.getElementById('motion-toggle-label');

  els.hourlyHeading = document.getElementById('hourly-heading');
  if (els.hourlyHeading) {
    let strongEl = els.hourlyHeading.querySelector('strong');
    let prefixNode = els.hourlyHeading.firstChild;
    if (!strongEl || !prefixNode || prefixNode.nodeType !== Node.TEXT_NODE) {
      prefixNode = document.createTextNode('próximas ');
      strongEl = strongEl || document.createElement('strong');
      if (!strongEl.textContent) strongEl.textContent = 'horas';
      els.hourlyHeading.replaceChildren(prefixNode, strongEl);
    }
    els.hourlyHeadingPrefix = prefixNode;
    els.hourlyHeadingStrong = strongEl;
  }
  els.hourlyMeta = document.getElementById('hourly-meta');
  els.hourlyPrevBtn = document.getElementById('hourly-prev-btn');
  els.hourlyNextBtn = document.getElementById('hourly-next-btn');
  els.hourlyList = document.getElementById('hourly-list');
  els.dailyList = document.getElementById('daily-list');

  els.atmosphereCoords = document.getElementById('atmosphere-coords');
  els.atmoFeels = document.getElementById('atmo-feels');
  els.atmoFeelsDetail = document.getElementById('atmo-feels-detail');
  els.atmoWind = document.getElementById('atmo-wind');
  els.atmoWindDetail = document.getElementById('atmo-wind-detail');
  els.atmoHumidity = document.getElementById('atmo-humidity');
  els.atmoHumidityDetail = document.getElementById('atmo-humidity-detail');
  els.atmoUv = document.getElementById('atmo-uv');
  els.atmoUvDetail = document.getElementById('atmo-uv-detail');
  els.atmoVisibility = document.getElementById('atmo-visibility');
  els.atmoVisibilityDetail = document.getElementById('atmo-visibility-detail');
  els.atmoSun = document.getElementById('atmo-sun');
  els.atmoPressureDetail = document.getElementById('atmo-pressure-detail');

  els.cityDialog = document.getElementById('city-dialog');
  els.cityDialogClose = document.getElementById('city-dialog-close');
  els.dialogGpsBtn = document.getElementById('dialog-gps-btn');
  els.dialogGpsNote = document.getElementById('dialog-gps-note');
  els.citySearchInput = document.getElementById('city-search-input');
  els.citySearchStatus = document.getElementById('city-search-status');
  els.cityResultsWrap = document.getElementById('city-results-wrap');
  els.cityResultsList = document.getElementById('city-results-list');
  els.cityRecentsWrap = document.getElementById('city-recents-wrap');
  els.cityRecentsList = document.getElementById('city-recents-list');
  els.cityQuickList = document.getElementById('city-quick-list');

  els.srAnnouncer = document.getElementById('sr-announcer');
  els.srAlert = document.getElementById('sr-alert');
}

function announcePolite(message) {
  if (!els.srAnnouncer) return;
  els.srAnnouncer.textContent = '';
  requestAnimationFrame(() => {
    els.srAnnouncer.textContent = message;
  });
}

function announceAlert(message) {
  if (!els.srAlert) return;
  els.srAlert.textContent = '';
  requestAnimationFrame(() => {
    els.srAlert.textContent = message;
  });
}

let supportsDisplayTransition;
function canTransitionDisplay() {
  if (supportsDisplayTransition !== undefined) return supportsDisplayTransition;
  if (!window.CSS?.supports?.('transition-behavior', 'allow-discrete') || !document.body) {
    return false;
  }
  const probe = document.createElement('div');
  probe.style.cssText = 'transition: display 1s allow-discrete !important; display: block;';
  document.body.appendChild(probe);
  getComputedStyle(probe).display;
  probe.style.display = 'none';
  supportsDisplayTransition = getComputedStyle(probe).display === 'block';
  probe.remove();
  return supportsDisplayTransition;
}

function supportsTopLayerExit() {
  return Boolean(window.CSS?.supports?.('overlay', 'auto') && canTransitionDisplay());
}

function setBanner(banner) {
  state.banner = banner;
  renderBanner();
}

async function hideStatusBanner() {
  state.lastBannerAnnouncement = '';
  if (els.statusBanner.hidden) return;
  if (!canTransitionDisplay()) {
    els.statusBanner.setAttribute('data-closing', '');
    const animations = els.statusBanner.getAnimations();
    if (animations.length > 0) {
      await Promise.race([
        Promise.allSettled(animations.map((a) => a.finished)),
        new Promise((r) => setTimeout(r, 400)),
      ]);
    }
    if (!els.statusBanner.hasAttribute('data-closing')) return;
    els.statusBanner.removeAttribute('data-closing');
  }
  els.statusBanner.hidden = true;
  els.statusBannerMsg.textContent = '';
  els.statusBannerActions.replaceChildren();
}

function renderBanner() {
  const banner = state.banner;
  if (!banner) {
    hideStatusBanner();
    return;
  }

  const wasHidden = els.statusBanner.hidden;
  const message = banner.message || '';
  const tone = banner.tone || 'info';

  els.statusBanner.removeAttribute('data-closing');
  els.statusBanner.hidden = false;
  els.statusBanner.dataset.tone = tone;
  els.statusBannerMsg.textContent = message;
  els.statusBannerActions.replaceChildren();

  for (const act of banner.actions || []) {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'glass-pill';
    btn.textContent = act.label;
    btn.addEventListener('click', act.onClick);
    els.statusBannerActions.appendChild(btn);
  }

  if (message && (wasHidden || message !== state.lastBannerAnnouncement)) {
    state.lastBannerAnnouncement = message;
    if (tone === 'error') {
      announceAlert(message);
    } else if (wasHidden) {
      announcePolite(message);
    }
  }
}

function setPosterLoading(isLoading, { message, state: loaderState = 'loading', instant = false } = {}) {
  state.isLoading = isLoading;
  if (els.poster) {
    els.poster.dataset.loading = String(isLoading);
    els.poster.setAttribute('aria-busy', String(isLoading));
    if (instant && !isLoading) {
      els.poster.dataset.instant = 'true';
      requestAnimationFrame(() => {
        requestAnimationFrame(() => {
          if (els.poster) delete els.poster.dataset.instant;
        });
      });
    } else if (isLoading) {
      delete els.poster.dataset.instant;
    }
  }

  if (els.posterDayNav) {
    els.posterDayNav.hidden = isLoading || !state.weather?.daily || state.weather.daily.length <= 1;
  }

  if (els.posterLoader) {
    els.posterLoader.inert = !isLoading;
    els.posterLoader.setAttribute('aria-hidden', String(!isLoading));
    els.posterLoader.dataset.state = loaderState;
  }
  if (message && els.posterLoaderMsg) {
    els.posterLoaderMsg.textContent = message;
  }
  if (els.posterLoaderSpinner) {
    els.posterLoaderSpinner.hidden = loaderState === 'error';
  }
  if (els.loaderRetryBtn) {
    els.loaderRetryBtn.hidden = loaderState !== 'error';
  }
}

function getStageIdForDay(dayIndex) {
  if (
    dayIndex === state.selectedDayIndex
    && state.stageOverride
    && state.stageOverride !== 'live'
    && STAGES[state.stageOverride]
  ) {
    return state.stageOverride;
  }
  if (!state.weather) return 'loading';
  const day = state.weather.daily?.[dayIndex];
  if (dayIndex === 0) {
    return resolveStage({
      weatherCode: state.weather.current.weatherCode,
      isDay: state.weather.current.isDay,
      localTimeIso: state.weather.current.timeIso,
      sunriseIso: day?.sunriseIso,
      sunsetIso: day?.sunsetIso,
      windSpeed: state.weather.current.windSpeed,
      windGusts: state.weather.current.windGusts,
    });
  }
  return resolveDayStage(day);
}

function getActiveStageId() {
  return getStageIdForDay(state.selectedDayIndex);
}

function replaySlideEntrance(slide) {
  clearTimeout(state.slideEnterTimers.get(slide));
  slide.classList.remove('is-stage-entering');
  requestAnimationFrame(() => {
    slide.classList.add('is-stage-entering');
    const timer = setTimeout(() => {
      slide.classList.remove('is-stage-entering');
    }, 650);
    state.slideEnterTimers.set(slide, timer);
  });
}

function transitionSlideStage(slide, dayIndex, nextStageId, { immediate = false } = {}) {
  const refs = slide._refs;
  const prevStageId = slide.dataset.renderedStage || null;
  clearTimeout(state.slideStageTimers.get(slide));

  const currSlot = `day-${dayIndex}-curr`;
  const prevSlot = `day-${dayIndex}-prev`;

  if (immediate || !prevStageId || prevStageId === nextStageId || !STAGES[prevStageId]) {
    refs.bgPrev.classList.remove('is-exiting');
    refs.bgPrev.replaceChildren();
    refs.emblemPrev.classList.remove('is-exiting');
    refs.emblemPrev.replaceChildren();
    refs.bgCurr.removeAttribute('data-reveal');
    refs.bgCurr.dataset.stage = nextStageId;
    refs.bgCurr.innerHTML = renderStageAtmosphere(nextStageId, currSlot);
    refs.emblemCurr.innerHTML = renderStageEmblem(nextStageId, currSlot);
    slide.dataset.renderedStage = nextStageId;
    return;
  }

  // Outgoing stage buffer (only when switching between two distinct real stages on the visible card)
  refs.bgPrev.dataset.stage = prevStageId;
  refs.bgPrev.innerHTML = renderStageAtmosphere(prevStageId, prevSlot);
  refs.bgPrev.classList.remove('is-exiting');
  void refs.bgPrev.offsetWidth;
  refs.bgPrev.classList.add('is-exiting');

  refs.emblemPrev.innerHTML = renderStageEmblem(prevStageId, prevSlot);
  refs.emblemPrev.classList.remove('is-exiting');
  void refs.emblemPrev.offsetWidth;
  refs.emblemPrev.classList.add('is-exiting');

  refs.bgCurr.removeAttribute('data-reveal');
  refs.bgCurr.dataset.stage = nextStageId;
  refs.bgCurr.innerHTML = renderStageAtmosphere(nextStageId, currSlot);
  void refs.bgCurr.offsetWidth;
  refs.bgCurr.dataset.reveal = nextStageId;

  refs.emblemCurr.innerHTML = renderStageEmblem(nextStageId, currSlot);
  slide.dataset.renderedStage = nextStageId;
  replaySlideEntrance(slide);

  const timer = setTimeout(() => {
    refs.bgPrev.classList.remove('is-exiting');
    refs.bgPrev.replaceChildren();
    refs.emblemPrev.classList.remove('is-exiting');
    refs.emblemPrev.replaceChildren();
    refs.bgCurr.removeAttribute('data-reveal');
  }, 860);
  state.slideStageTimers.set(slide, timer);
}

function syncSlideInteractivity(slide, isActive) {
  if (isActive) {
    slide.inert = false;
    slide.removeAttribute('aria-hidden');
    return;
  }

  const activeEl = document.activeElement;
  if (activeEl && activeEl !== els.posterTrack && slide.contains(activeEl)) {
    els.posterTrack?.focus({ preventScroll: true });
  }
  slide.inert = true;
  slide.setAttribute('aria-hidden', 'true');
}

function createPosterSlideElement(dayIndex, { isActive = dayIndex === state.visualDayIndex } = {}) {
  const slide = document.createElement('article');
  slide.className = 'poster-slide';
  slide.setAttribute('role', 'group');
  slide.setAttribute('aria-roledescription', 'slide');
  slide.dataset.dayIndex = String(dayIndex);
  slide.dataset.stage = 'loading';
  slide.dataset.ink = 'light';
  slide.dataset.layout = 'centered';
  const dist = Math.abs(dayIndex - state.visualDayIndex);
  slide.dataset.slideState = isActive ? 'active' : dist === 1 ? 'adjacent' : 'idle';
  syncSlideInteractivity(slide, isActive);

  const stageLayers = document.createElement('div');
  stageLayers.className = 'poster-stage-layers';
  stageLayers.setAttribute('aria-hidden', 'true');

  const bgPrev = document.createElement('div');
  bgPrev.className = 'poster-stage-layer poster-stage-layer--prev';
  bgPrev.dataset.stage = 'loading';

  const bgCurr = document.createElement('div');
  bgCurr.className = 'poster-stage-layer poster-stage-layer--curr';
  bgCurr.dataset.stage = 'loading';

  stageLayers.append(bgPrev, bgCurr);

  const grain = document.createElement('div');
  grain.className = 'poster-grain';
  grain.setAttribute('aria-hidden', 'true');

  const emblemStage = document.createElement('div');
  emblemStage.className = 'poster-emblem-stage';
  emblemStage.setAttribute('aria-hidden', 'true');

  const emblemPrev = document.createElement('div');
  emblemPrev.className = 'poster-emblem-slot poster-emblem-slot--prev';

  const emblemCurr = document.createElement('div');
  emblemCurr.className = 'poster-emblem-slot poster-emblem-slot--curr';

  emblemStage.append(emblemPrev, emblemCurr);

  const stageBlock = document.createElement('div');
  stageBlock.className = 'poster-stage-block';

  const titleEl = document.createElement('h2');
  titleEl.className = 'poster-stage-title';

  const kicker = document.createElement('span');
  kicker.className = 'poster-stage-kicker';

  const stageIndex = document.createElement('span');
  stageIndex.className = 'stage-index';

  const dayTag = document.createElement('span');
  dayTag.className = 'poster-day-tag';
  const dayLiveDot = document.createElement('span');
  dayLiveDot.className = 'day-live-dot';
  dayLiveDot.setAttribute('aria-hidden', 'true');
  dayLiveDot.hidden = true;
  const dayTagLabel = document.createElement('span');
  dayTag.append(dayLiveDot, dayTagLabel);

  kicker.append(stageIndex, dayTag);

  const stageLine1 = document.createElement('span');
  stageLine1.className = 'stage-line stage-line--1';

  const stageLine2 = document.createElement('span');
  stageLine2.className = 'stage-line stage-line--2';

  titleEl.append(kicker, stageLine1, stageLine2);

  const metaRow = document.createElement('div');
  metaRow.className = 'poster-meta-row';

  const hexBtn = document.createElement('button');
  hexBtn.type = 'button';
  hexBtn.className = 'poster-hex-btn';
  hexBtn.dataset.copyHex = '';
  const stageHex = document.createElement('span');
  const hexSrOnly = document.createElement('span');
  hexSrOnly.className = 'sr-only';
  hexSrOnly.textContent = ', copiar código hexadecimal de la etapa';
  hexBtn.append(stageHex, hexSrOnly);

  const contrastBadge = document.createElement('span');
  contrastBadge.className = 'poster-contrast-badge';
  const contrastDot = document.createElement('span');
  contrastDot.className = 'contrast-dot';
  contrastDot.setAttribute('aria-hidden', 'true');
  const stageContrast = document.createElement('span');
  contrastBadge.append(contrastDot, stageContrast);

  metaRow.append(hexBtn, contrastBadge);
  stageBlock.append(titleEl, metaRow);

  const readout = document.createElement('div');
  readout.className = 'poster-readout';

  const tempBlock = document.createElement('div');
  tempBlock.className = 'poster-temp-block';

  const temp = document.createElement('span');
  temp.className = 'poster-temp';
  const tempMax = document.createElement('span');
  tempMax.className = 'poster-temp-max';
  const tempMin = document.createElement('span');
  tempMin.className = 'poster-temp-min';
  tempMin.hidden = true;
  temp.append(tempMax, tempMin);

  const condition = document.createElement('p');
  condition.className = 'poster-condition';

  tempBlock.append(temp, condition);

  const metrics = document.createElement('dl');
  metrics.className = 'poster-metrics';

  const m1Wrap = document.createElement('div');
  m1Wrap.className = 'poster-metric-item';
  const m1Label = document.createElement('dt');
  const m1Value = document.createElement('dd');
  m1Wrap.append(m1Label, m1Value);

  const m2Wrap = document.createElement('div');
  m2Wrap.className = 'poster-metric-item';
  const m2Label = document.createElement('dt');
  const m2Value = document.createElement('dd');
  m2Wrap.append(m2Label, m2Value);

  metrics.append(m1Wrap, m2Wrap);
  readout.append(tempBlock, metrics);

  slide.append(stageLayers, grain, emblemStage, stageBlock, readout);

  slide._refs = {
    bgPrev,
    bgCurr,
    emblemPrev,
    emblemCurr,
    stageIndex,
    dayTag,
    dayLiveDot,
    dayTagLabel,
    stageLine1,
    stageLine2,
    hexBtn,
    stageHex,
    stageContrast,
    temp,
    tempMax,
    tempMin,
    condition,
    m1Label,
    m1Value,
    m2Label,
    m2Value,
  };

  return slide;
}

function ensurePosterPool(daily) {
  if (!els.posterTrack || !els.posterDayMarkers) return;
  const sig = daily.map((d) => d.dateIso).join('|');
  if (sig === state.renderedDaysSig && state.slideEls.length === daily.length) {
    return;
  }

  for (const timer of state.slideStageTimers.values()) clearTimeout(timer);
  for (const timer of state.slideEnterTimers.values()) clearTimeout(timer);
  state.slideStageTimers.clear();
  state.slideEnterTimers.clear();

  const slideFrag = document.createDocumentFragment();
  const markerFrag = document.createDocumentFragment();
  const slides = [];
  const markers = [];

  for (let i = 0; i < daily.length; i += 1) {
    const day = daily[i];
    const slide = createPosterSlideElement(i, { isActive: i === state.visualDayIndex });
    slides.push(slide);
    slideFrag.appendChild(slide);

    const marker = document.createElement('button');
    marker.type = 'button';
    marker.className = 'poster-day-marker';
    marker.dataset.dayMarker = String(i);
    const labelText = day.fullDayLabel || day.dayLabel || `Día ${i + 1}`;
    const dateText = day.dateLabel ? `, ${day.dateLabel}` : '';
    marker.setAttribute('aria-label', `Ir a ${labelText}${dateText}`);
    markers.push(marker);
    markerFrag.appendChild(marker);
  }

  const activeEl = document.activeElement;
  if (activeEl && activeEl !== els.posterTrack && els.posterTrack.contains(activeEl)) {
    els.posterTrack.focus({ preventScroll: true });
  }

  state.slideEls = slides;
  state.markerEls = markers;
  state.renderedDaysSig = sig;
  els.posterTrack.replaceChildren(slideFrag);
  els.posterDayMarkers.replaceChildren(markerFrag);
}

function updateSlideStates() {
  for (let i = 0; i < state.slideEls.length; i += 1) {
    const slide = state.slideEls[i];
    const dist = Math.abs(i - state.visualDayIndex);
    slide.dataset.slideState = dist === 0 ? 'active' : dist === 1 ? 'adjacent' : 'idle';
    syncSlideInteractivity(slide, dist === 0);
  }
}

function populateSlideMetrics(refs, stageId, values) {
  if (stageId === 'lluvia' || stageId === 'tormenta') {
    refs.m1Label.textContent = 'Lluvia';
    refs.m1Value.textContent = values.rainStr;
    refs.m2Label.textContent = 'Viento';
    refs.m2Value.textContent = values.windStr;
  } else if (stageId === 'nieve') {
    refs.m1Label.textContent = 'Precipitación';
    refs.m1Value.textContent = values.rainStr;
    refs.m2Label.textContent = values.feelsLabel;
    refs.m2Value.textContent = values.feelsStr;
  } else if (stageId === 'viento') {
    refs.m1Label.textContent = 'Viento';
    refs.m1Value.textContent = values.windStr;
    refs.m2Label.textContent = 'Ráfagas';
    refs.m2Value.textContent = values.gustStr;
  } else if (stageId === 'despejado') {
    refs.m1Label.textContent = 'Humedad';
    refs.m1Value.textContent = values.humStr;
    refs.m2Label.textContent = 'Visibilidad';
    refs.m2Value.textContent = values.vis.label;
  } else if (stageId === 'niebla') {
    refs.m1Label.textContent = 'Visibilidad';
    refs.m1Value.textContent = values.vis.detail;
    refs.m2Label.textContent = 'Humedad';
    refs.m2Value.textContent = values.humStr;
  } else {
    refs.m1Label.textContent = 'Viento';
    refs.m1Value.textContent = values.windStr;
    refs.m2Label.textContent = 'Humedad';
    refs.m2Value.textContent = values.humStr;
  }
}

function updatePosterSlide(slide, dayIndex, { immediate = false } = {}) {
  const weather = state.weather;
  const day = weather?.daily?.[dayIndex];
  if (!weather || !day) return;

  const refs = slide._refs;
  const stageId = getStageIdForDay(dayIndex);
  const stage = STAGES[stageId] || STAGES.amanecer;
  const isPreview = dayIndex === state.selectedDayIndex && state.stageOverride !== 'live';
  const dayCount = weather.daily.length;
  const dayTitle = day.fullDayLabel || day.dayLabel || `Día ${dayIndex + 1}`;
  const dayDate = day.dateLabel ? `, ${day.dateLabel}` : '';

  slide.dataset.stage = stage.id;
  slide.dataset.ink = stage.ink;
  slide.dataset.layout = stage.layout;
  slide.setAttribute('aria-label', `${dayIndex + 1} de ${dayCount}: ${dayTitle}${dayDate} — ${stage.titleLine1} ${stage.titleLine2}`);

  const dist = Math.abs(dayIndex - state.visualDayIndex);
  slide.dataset.slideState = dist === 0 ? 'active' : dist === 1 ? 'adjacent' : 'idle';
  syncSlideInteractivity(slide, dist === 0);

  if (slide.dataset.renderedStage !== stage.id) {
    transitionSlideStage(slide, dayIndex, stage.id, { immediate: immediate || dist > 0 });
  }

  refs.stageIndex.textContent = `${stage.index} /`;
  refs.stageLine1.textContent = stage.titleLine1;
  refs.stageLine2.textContent = stage.titleLine2;
  if (!refs.hexBtn.classList.contains('is-copied')) {
    refs.stageHex.textContent = stage.hex;
  }
  refs.stageContrast.textContent = stage.contrast;

  if (dayIndex === 0) {
    if (isPreview) {
      refs.dayLiveDot.hidden = true;
      refs.dayTagLabel.textContent = 'HOY · VISTA PREVIA';
    } else {
      refs.dayLiveDot.hidden = false;
      refs.dayTagLabel.textContent = day.dateLabel ? `HOY · ${day.dateLabel.toUpperCase()}` : 'HOY · EN VIVO';
    }

    const { current } = weather;
    const condLabel = describeWmoCode(current.weatherCode, current.isDay);
    const localClock = formatClockTime(current.timeIso);
    refs.temp.classList.remove('poster-temp--range');
    refs.temp.removeAttribute('aria-label');
    refs.tempMax.textContent = formatTemp(current.temp, state.unit);
    refs.tempMin.hidden = true;
    refs.tempMin.textContent = '';
    refs.condition.textContent = `${condLabel} · ${localClock} h`;

    populateSlideMetrics(refs, stage.id, {
      rainStr: `${Math.round(current.precipProbability ?? day.precipProbMax ?? 0)}%`,
      windStr: `${Math.round(current.windSpeed ?? 0)} km/h`,
      gustStr: `${Math.round(current.windGusts ?? current.windSpeed ?? 0)} km/h`,
      humStr: `${Math.round(current.humidity ?? 0)}%`,
      vis: formatVisibility(current.visibilityMeters),
      feelsLabel: 'Térmica',
      feelsStr: formatTemp(current.feelsLike, state.unit),
    });
    return;
  }

  refs.dayLiveDot.hidden = true;
  refs.dayTagLabel.textContent = isPreview
    ? `${dayTitle.toUpperCase()} · VISTA PREVIA`
    : `${dayTitle.toUpperCase()}${day.dateLabel ? ` · ${day.dateLabel.toUpperCase()}` : ''}`;

  const maxVal = convertTemp(day.tempMax, state.unit);
  const minVal = convertTemp(day.tempMin, state.unit);
  refs.temp.classList.add('poster-temp--range');
  refs.temp.setAttribute(
    'aria-label',
    `Máxima ${maxVal !== null ? `${maxVal} grados` : 'sin dato'}, mínima ${minVal !== null ? `${minVal} grados` : 'sin dato'}`,
  );

  refs.tempMax.textContent = maxVal !== null ? `${maxVal}°` : '--°';
  refs.tempMin.hidden = false;
  refs.tempMin.textContent = minVal !== null ? ` / ${minVal}°${state.unit}` : ` / --°${state.unit}`;

  refs.condition.textContent = describeWmoCode(day.weatherCode, 1);

  const windVal = Number(day.windMax);
  const gustVal = Number(day.windGustsMax ?? day.windMax);
  const humVal = Number(day.humidityAvg);
  const feelsVal = Number.isFinite(Number(day.feelsLikeMax)) ? day.feelsLikeMax : day.tempMax;

  populateSlideMetrics(refs, stage.id, {
    rainStr: `${Math.round(day.precipProbMax ?? 0)}%`,
    windStr: Number.isFinite(windVal) ? `${Math.round(windVal)} km/h` : '—',
    gustStr: Number.isFinite(gustVal) ? `${Math.round(gustVal)} km/h` : '—',
    humStr: Number.isFinite(humVal) ? `${Math.round(humVal)}%` : '—',
    vis: formatVisibility(day.visibilityMeters),
    feelsLabel: 'Máx. térmica',
    feelsStr: formatTemp(feelsVal, state.unit),
  });
}

function updateAllSlides({ immediate = false } = {}) {
  for (let i = 0; i < state.slideEls.length; i += 1) {
    updatePosterSlide(state.slideEls[i], i, { immediate });
  }
}

function syncMotionState({ announce = false } = {}) {
  const paused = Boolean(state.motionPaused);
  const mode = paused ? 'paused' : 'running';
  const labelText = paused ? 'Animar' : 'Pausar';

  document.documentElement.dataset.motion = mode;

  if (els.poster) {
    els.poster.dataset.motion = mode;
    if (paused) {
      els.poster.style.setProperty('--poster-px', '0');
      els.poster.style.setProperty('--poster-py', '0');
    }
  }

  const toggles = [
    { btn: els.motionToggleBtn, label: els.motionToggleLabel },
    { btn: els.posterMotionToggleBtn, label: els.posterMotionToggleLabel },
  ];

  for (const { btn, label } of toggles) {
    if (!btn) continue;
    btn.dataset.paused = String(paused);
    btn.setAttribute('aria-pressed', String(paused));
    if (label) {
      label.textContent = labelText;
    }
  }

  if (announce) {
    announcePolite(paused ? 'Animaciones pausadas' : 'Animaciones activadas');
  }
}

function syncPosterChromeToDay(dayIndex) {
  const weather = state.weather;
  const day = weather?.daily?.[dayIndex];
  const stageId = getStageIdForDay(dayIndex);
  const stage = STAGES[stageId] || STAGES.amanecer;

  if (els.poster) {
    els.poster.dataset.stage = stage.id;
    els.poster.dataset.ink = stage.ink;
    els.poster.dataset.layout = stage.layout;
    els.poster.dataset.motion = state.motionPaused ? 'paused' : 'running';
    els.poster.setAttribute('aria-description', stage.ariaDesc);
  }

  if (els.metaThemeColor) {
    els.metaThemeColor.setAttribute('content', stage.themeColor);
  }

  if (day) {
    const dayLabel = day.fullDayLabel || day.dayLabel || 'Hoy';
    if (els.stageHeading && state.location) {
      els.stageHeading.textContent = `${state.location.name} · ${dayLabel} · ${stage.titleLine1} ${stage.titleLine2}`;
    }
    if (els.dayNavLabel) {
      els.dayNavLabel.textContent = dayLabel;
    }
    if (els.dayNavDate) {
      els.dayNavDate.textContent = day.dateLabel || '';
    }
    if (els.posterScrollCueLabel) {
      els.posterScrollCueLabel.textContent = dayIndex === 0
        ? 'Pronóstico completo'
        : `Desglose · ${day.dayLabel}`;
    }
  }

  for (let i = 0; i < state.markerEls.length; i += 1) {
    const marker = state.markerEls[i];
    if (i === dayIndex) {
      marker.setAttribute('aria-current', 'true');
    } else {
      marker.removeAttribute('aria-current');
    }
  }
}

function updateDayNavControls(targetIdx) {
  const dayCount = state.weather?.daily?.length || 0;
  if (!els.dayPrevBtn || !els.dayNextBtn) return;

  const atStart = targetIdx <= 0;
  const atEnd = dayCount === 0 || targetIdx >= dayCount - 1;

  if (atStart && document.activeElement === els.dayPrevBtn && !atEnd) {
    els.dayNextBtn.focus();
  } else if (atEnd && document.activeElement === els.dayNextBtn && !atStart) {
    els.dayPrevBtn.focus();
  }

  els.dayPrevBtn.disabled = atStart;
  els.dayNextBtn.disabled = atEnd;
}

function updateStageSwitcherChips() {
  if (!els.stageSwitcherRow) return;
  for (const btn of els.stageSwitcherRow.querySelectorAll('[data-stage-pick]')) {
    const active = btn.dataset.stagePick === state.stageOverride;
    btn.classList.toggle('is-active', active);
    btn.setAttribute('aria-pressed', String(active));
  }
  const stage = STAGES[getActiveStageId()];
  if (els.stagesSwitcherHint && stage) {
    if (state.stageOverride !== 'live') {
      els.stagesSwitcherHint.textContent = `Vista previa: Etapa ${stage.index} (${stage.shortLabel})`;
    } else if (state.selectedDayIndex > 0) {
      const day = state.weather?.daily?.[state.selectedDayIndex];
      const dayName = day?.fullDayLabel || day?.dayLabel || `Día ${state.selectedDayIndex + 1}`;
      els.stagesSwitcherHint.textContent = day?.dateLabel
        ? `Sincronizado a ${dayName} (${day.dateLabel})`
        : `Sincronizado a ${dayName}`;
    } else {
      els.stagesSwitcherHint.textContent = 'Sincronizado al clima real';
    }
  }
}

function updateDocumentTitle() {
  const loc = state.location;
  const weather = state.weather;
  if (!loc) {
    document.title = 'Moodtime · Estados del Tiempo · BRUSAN';
    return;
  }
  if (!weather) {
    document.title = `${loc.name} · Moodtime · BRUSAN`;
    return;
  }
  const dayIdx = state.selectedDayIndex;
  const day = weather.daily?.[dayIdx];
  if (dayIdx === 0 || !day) {
    const heroTemp = formatTemp(weather.current.temp, state.unit);
    document.title = `${heroTemp} · ${loc.name} · Moodtime · BRUSAN`;
  } else {
    const maxTemp = formatTemp(day.tempMax, state.unit);
    document.title = `${day.dayLabel} ${maxTemp} · ${loc.name} · Moodtime · BRUSAN`;
  }
}

function announceSelectedDay(dayIndex) {
  const weather = state.weather;
  const day = weather?.daily?.[dayIndex];
  if (!weather || !day) return;
  state.lastAnnouncedDayIndex = dayIndex;

  const title = day.fullDayLabel || day.dayLabel;
  const datePart = day.dateLabel ? ` ${day.dateLabel}` : '';
  if (dayIndex === 0) {
    announcePolite(
      `Mostrando Hoy${datePart}: ${formatTemp(weather.current.temp, state.unit)}, ${describeWmoCode(weather.current.weatherCode, weather.current.isDay)}.`,
    );
  } else {
    announcePolite(
      `Mostrando ${title}${datePart}: ${describeWmoCode(day.weatherCode, 1)}, mínima ${formatTemp(day.tempMin, state.unit)}, máxima ${formatTemp(day.tempMax, state.unit)}.`,
    );
  }
}

function syncDailySelectedRow() {
  if (!els.dailyList) return;
  const count = els.dailyList.children.length;
  for (let i = 0; i < count; i += 1) {
    const row = state.dailyRowEls[i] || els.dailyList.children[i];
    if (!row) continue;
    const btn = row._refs?.btn || row.querySelector('[data-daily-pick]');
    const selected = i === state.selectedDayIndex;
    row.classList.toggle('is-selected', selected);
    if (btn) {
      if (selected) {
        btn.setAttribute('aria-current', 'true');
      } else {
        btn.removeAttribute('aria-current');
      }
    }
  }
}

function renderSelectedDayWorkspace() {
  const loc = state.location;
  const weather = state.weather;
  if (!weather || !loc) return;

  const dayIdx = state.selectedDayIndex;
  const day = weather.daily?.[dayIdx] || weather.daily?.[0];
  const stage = STAGES[getStageIdForDay(dayIdx)] || STAGES.amanecer;
  const isPreview = state.stageOverride !== 'live';
  const { current, hourly, meta } = weather;

  updateStageSwitcherChips();

  // Editorial Brief + Back-to-today control
  if (dayIdx === 0) {
    const localClock = formatClockTime(current.timeIso);
    els.briefStageTag.textContent = isPreview
      ? `ETAPA ${stage.index} · VISTA PREVIA`
      : `ETAPA ${stage.index} · EN VIVO`;
    els.briefUpdated.textContent = `Hora local ${localClock} (${meta.timezoneAbbreviation || 'auto'})`;
    if (els.backToTodayBtn) els.backToTodayBtn.hidden = true;
    els.editorialBrief.textContent = buildEditorialBrief(current, day, state.unit);
  } else {
    const dayUpper = (day.fullDayLabel || day.dayLabel || '').toUpperCase();
    const dateUpper = (day.dateLabel || '').toUpperCase();
    els.briefStageTag.textContent = isPreview
      ? `ETAPA ${stage.index} · ${dayUpper} · VISTA PREVIA`
      : `ETAPA ${stage.index} · ${dayUpper}${dateUpper ? ` · ${dateUpper}` : ''}`;
    els.briefUpdated.textContent = day.dateLabel ? `Pronóstico · ${day.dateLabel}` : 'Pronóstico diario';
    if (els.backToTodayBtn) els.backToTodayBtn.hidden = false;
    els.editorialBrief.textContent = buildDayEditorialBrief(day, state.unit);
  }

  // Hourly Timeline for selected day
  if (els.hourlyHeadingPrefix && els.hourlyHeadingStrong) {
    if (dayIdx === 0) {
      els.hourlyHeadingPrefix.nodeValue = 'próximas ';
      els.hourlyHeadingStrong.textContent = 'horas';
    } else {
      els.hourlyHeadingPrefix.nodeValue = 'horas de ';
      els.hourlyHeadingStrong.textContent = (day.fullDayLabel || day.dayLabel || 'día').toLowerCase();
    }
  }

  const targetHourly = dayIdx === 0
    ? hourly
    : (Array.isArray(day?.hourly) ? day.hourly : []);
  if (dayIdx === 0) {
    els.hourlyMeta.textContent = `Próximas ${targetHourly.length}h`;
  } else {
    els.hourlyMeta.textContent = targetHourly.length > 0
      ? `${day.dateLabel || day.dayLabel} · ${targetHourly.length}h`
      : (day.dateLabel || 'Sin detalle horario');
  }
  renderHourly(targetHourly);
  if (els.hourlyList) {
    els.hourlyList.scrollLeft = 0;
    updateHourlyScrollControls();
  }

  // Highlight selected day in 7-day forecast list
  syncDailySelectedRow();

  // Atmosphere Grid for selected day
  if (dayIdx === 0) {
    const condLabel = describeWmoCode(current.weatherCode, current.isDay);
    const windStr = `${Math.round(current.windSpeed ?? 0)} km/h`;
    const humStr = `${Math.round(current.humidity ?? 0)}%`;
    const rainStr = `${Math.round(current.precipProbability ?? day?.precipProbMax ?? 0)}%`;
    const vis = formatVisibility(current.visibilityMeters);

    els.atmosphereCoords.textContent = `${loc.lat.toFixed(2)}°, ${loc.lon.toFixed(2)}°`;
    els.atmoFeels.textContent = formatTemp(current.feelsLike, state.unit);
    els.atmoFeelsDetail.textContent = day
      ? `Mín ${formatTemp(day.tempMin, state.unit)} · Máx ${formatTemp(day.tempMax, state.unit)}`
      : condLabel;

    els.atmoWind.textContent = `${windStr} ${formatWindDir(current.windDirection)}`;
    els.atmoWindDetail.textContent = `Ráfagas hasta ${Math.round(current.windGusts ?? current.windSpeed ?? 0)} km/h`;

    els.atmoHumidity.textContent = humStr;
    els.atmoHumidityDetail.textContent = `Nubosidad ${Math.round(current.cloudCover ?? 0)}% · Lluvia ${rainStr}`;

    const uvInfo = formatUvLevel(current.uvIndex);
    els.atmoUv.textContent = `${uvInfo.value} · ${uvInfo.label}`;
    els.atmoUvDetail.textContent = day?.uvMax != null ? `Pico diario UV ${Math.round(day.uvMax)}` : 'Sin pico diario';

    els.atmoVisibility.textContent = vis.label;
    els.atmoVisibilityDetail.textContent = `Alcance ${vis.detail}`;

    const rise = day ? formatClockTime(day.sunriseIso) : '--:--';
    const set = day ? formatClockTime(day.sunsetIso) : '--:--';
    els.atmoSun.textContent = `${rise} / ${set}`;
    els.atmoPressureDetail.textContent = `Presión ${Math.round(current.pressure ?? 0)} hPa`;
    return;
  }

  const dayName = day.fullDayLabel || day.dayLabel;
  els.atmosphereCoords.textContent = `${dayName}${day.dateLabel ? ` ${day.dateLabel}` : ''} · ${loc.lat.toFixed(2)}°, ${loc.lon.toFixed(2)}°`;

  const hasFeelsRange = Number.isFinite(Number(day.feelsLikeMin)) && Number.isFinite(Number(day.feelsLikeMax));
  const feelsMinVal = hasFeelsRange ? day.feelsLikeMin : day.tempMin;
  const feelsMaxVal = hasFeelsRange ? day.feelsLikeMax : day.tempMax;
  const minConverted = convertTemp(feelsMinVal, state.unit);
  els.atmoFeels.textContent = `${minConverted !== null ? `${minConverted}°` : '--°'} / ${formatTemp(feelsMaxVal, state.unit)}`;
  els.atmoFeelsDetail.textContent = `Real ${formatTemp(day.tempMin, state.unit)} · Máx ${formatTemp(day.tempMax, state.unit)}`;

  const windDir = formatWindDir(day.windDirection);
  const windMaxStr = Number.isFinite(Number(day.windMax)) ? `${Math.round(day.windMax)} km/h` : '—';
  els.atmoWind.textContent = windDir !== '—' && windMaxStr !== '—' ? `${windMaxStr} ${windDir}` : windMaxStr;
  const gustMax = day.windGustsMax ?? day.windMax;
  els.atmoWindDetail.textContent = Number.isFinite(Number(gustMax))
    ? `Ráfagas hasta ${Math.round(gustMax)} km/h`
    : 'Sin dato de ráfagas';

  els.atmoHumidity.textContent = Number.isFinite(Number(day.humidityAvg)) ? `${Math.round(day.humidityAvg)}%` : '—';
  const cloudPart = Number.isFinite(Number(day.cloudCoverAvg)) ? `Nubosidad ${Math.round(day.cloudCoverAvg)}%` : 'Promedio diario';
  const rainProb = Math.round(day.precipProbMax ?? 0);
  const precipPart = Number.isFinite(Number(day.precipSum)) && day.precipSum >= 0.1
    ? ` · ${Number(day.precipSum).toFixed(1)} mm`
    : '';
  els.atmoHumidityDetail.textContent = `${cloudPart} · Lluvia ${rainProb}%${precipPart}`;

  const uvInfo = formatUvLevel(day.uvMax);
  els.atmoUv.textContent = `${uvInfo.value} · ${uvInfo.label}`;
  els.atmoUvDetail.textContent = day.uvMax != null ? `Pico diario UV ${Math.round(day.uvMax)}` : 'Sin pico diario';

  const vis = formatVisibility(day.visibilityMeters);
  els.atmoVisibility.textContent = vis.label;
  els.atmoVisibilityDetail.textContent = vis.detail !== 'Sin dato' ? `Alcance ${vis.detail}` : 'Sin dato horario';

  const rise = formatClockTime(day.sunriseIso);
  const set = formatClockTime(day.sunsetIso);
  els.atmoSun.textContent = `${rise} / ${set}`;
  els.atmoPressureDetail.textContent = Number.isFinite(Number(day.pressureAvg))
    ? `Presión media ${Math.round(day.pressureAvg)} hPa`
    : 'Ciclo solar del día';
}

function getNearestTrackIndex() {
  const slides = state.slideEls;
  if (!els.posterTrack || slides.length === 0) return 0;
  const scrollLeft = els.posterTrack.scrollLeft;
  let bestIdx = 0;
  let bestDist = Infinity;
  for (let i = 0; i < slides.length; i += 1) {
    const dist = Math.abs(slides[i].offsetLeft - scrollLeft);
    if (dist < bestDist) {
      bestDist = dist;
      bestIdx = i;
    }
  }
  return bestIdx;
}

function markTrackScrolling() {
  if (!els.posterTrack) return;
  els.posterTrack.dataset.trackScrolling = 'true';
}

function clearTrackScrolling() {
  if (!els.posterTrack) return;
  delete els.posterTrack.dataset.trackScrolling;
}

function syncPosterAutoPause() {
  if (!els.poster) return;
  if (state.isPageHidden || state.isPosterOffscreen) {
    els.poster.dataset.autoPaused = 'true';
  } else {
    delete els.poster.dataset.autoPaused;
  }
}

function initPosterVisibilityPause() {
  if (!els.poster) return;
  state.isPageHidden = Boolean(document.hidden);
  state.isPosterOffscreen = false;

  document.addEventListener('visibilitychange', () => {
    state.isPageHidden = Boolean(document.hidden);
    syncPosterAutoPause();
  });

  if (typeof IntersectionObserver !== 'undefined') {
    state.posterVisibilityObserver = new IntersectionObserver(
      (entries) => {
        const entry = entries[entries.length - 1];
        if (!entry) return;
        state.isPosterOffscreen = !entry.isIntersecting;
        syncPosterAutoPause();
      },
      { threshold: 0 },
    );
    state.posterVisibilityObserver.observe(els.poster);
  }

  syncPosterAutoPause();
}

function scrollTrackToDay(dayIndex, { instant = false } = {}) {
  const targetSlide = state.slideEls[dayIndex];
  if (!els.posterTrack || !targetSlide) return;

  const targetLeft = targetSlide.offsetLeft;
  const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  const delta = Math.abs(els.posterTrack.scrollLeft - targetLeft);

  if (delta <= 1) {
    state.pendingDayIndex = null;
    state.pendingScrollOrigin = null;
    clearTrackScrolling();
    return;
  }

  if (instant || reducedMotion) {
    state.pendingDayIndex = null;
    state.pendingScrollOrigin = null;
    state.isProgrammaticSnap = true;
    clearTrackScrolling();
    els.posterTrack.scrollTo({ left: targetLeft, behavior: 'auto' });
    requestAnimationFrame(() => {
      state.isProgrammaticSnap = false;
    });
    return;
  }

  state.pendingDayIndex = dayIndex;
  state.pendingScrollOrigin = els.posterTrack.scrollLeft;
  state.pendingStartedAt = performance.now();
  markTrackScrolling();
  els.posterTrack.scrollTo({ left: targetLeft, behavior: 'smooth' });
}

function selectDay(index, { announce = true, instant = false } = {}) {
  const dayCount = state.weather?.daily?.length || 0;
  if (dayCount === 0) return;

  const targetIdx = Math.max(0, Math.min(dayCount - 1, index));
  const dayChanged = targetIdx !== state.selectedDayIndex;
  const shouldClearOverride = dayChanged && state.stageOverride !== 'live';

  state.selectedDayIndex = targetIdx;
  state.visualDayIndex = targetIdx;

  if (shouldClearOverride) {
    state.stageOverride = 'live';
    updateAllSlides({ immediate: true });
  } else {
    updateSlideStates();
  }

  syncPosterChromeToDay(targetIdx);
  updateDayNavControls(targetIdx);
  renderSelectedDayWorkspace();
  updateDocumentTitle();
  scrollTrackToDay(targetIdx, { instant });

  if (announce && (dayChanged || targetIdx !== state.lastAnnouncedDayIndex)) {
    announceSelectedDay(targetIdx);
  }
}

function handleTrackSettled() {
  if (state.isProgrammaticSnap || !els.posterTrack || state.slideEls.length === 0) return;

  if (
    state.pendingDayIndex !== null
    && state.pendingScrollOrigin !== null
    && performance.now() - state.pendingStartedAt < 120
    && Math.abs(els.posterTrack.scrollLeft - state.pendingScrollOrigin) <= 1
  ) {
    return;
  }

  const settledIdx = getNearestTrackIndex();
  clearTimeout(state.trackSettleTimer);
  state.trackSettleTimer = null;
  clearTrackScrolling();
  state.pendingDayIndex = null;
  state.pendingScrollOrigin = null;

  if (settledIdx !== state.visualDayIndex) {
    state.visualDayIndex = settledIdx;
    updateSlideStates();
    syncPosterChromeToDay(settledIdx);
  } else {
    updateSlideStates();
  }

  if (settledIdx !== state.selectedDayIndex) {
    state.selectedDayIndex = settledIdx;
    if (state.stageOverride !== 'live') {
      state.stageOverride = 'live';
      updateAllSlides({ immediate: true });
    }
    updateDayNavControls(settledIdx);
    renderSelectedDayWorkspace();
    updateDocumentTitle();
    announceSelectedDay(settledIdx);
  } else {
    updateDayNavControls(settledIdx);
    if (settledIdx !== state.lastAnnouncedDayIndex) {
      announceSelectedDay(settledIdx);
    }
  }
}

function initPosterCarousel() {
  if (!els.posterTrack) return;

  const supportsScrollEnd = 'onscrollend' in window;

  const onTrackGestureStart = (e) => {
    if (e.target instanceof Element && e.target.closest('button, a, input')) return;
    clearTimeout(state.trackSettleTimer);
    state.trackSettleTimer = null;
    markTrackScrolling();
  };

  const onTrackGestureEnd = () => {
    if (els.posterTrack?.dataset.trackScrolling !== 'true') return;
    clearTimeout(state.trackSettleTimer);
    state.trackSettleTimer = setTimeout(handleTrackSettled, 180);
  };

  els.posterTrack.addEventListener('pointerdown', onTrackGestureStart, { passive: true });
  els.posterTrack.addEventListener('touchstart', onTrackGestureStart, { passive: true });
  els.posterTrack.addEventListener('pointerup', onTrackGestureEnd, { passive: true });
  els.posterTrack.addEventListener('pointercancel', onTrackGestureEnd, { passive: true });
  els.posterTrack.addEventListener('touchend', onTrackGestureEnd, { passive: true });
  els.posterTrack.addEventListener('touchcancel', onTrackGestureEnd, { passive: true });

  els.posterTrack.addEventListener('scroll', () => {
    if (state.isProgrammaticSnap) return;

    markTrackScrolling();
    clearTimeout(state.trackSettleTimer);
    state.trackSettleTimer = null;

    if (state.pendingDayIndex === null) {
      if (state.trackScrollRaf === null) {
        state.trackScrollRaf = requestAnimationFrame(() => {
          state.trackScrollRaf = null;
          if (state.pendingDayIndex !== null || state.isProgrammaticSnap) return;
          const nearestIdx = getNearestTrackIndex();
          if (nearestIdx !== state.visualDayIndex) {
            state.visualDayIndex = nearestIdx;
            updateSlideStates();
            syncPosterChromeToDay(nearestIdx);
          }
        });
      }
    }

    if (!supportsScrollEnd) {
      state.trackSettleTimer = setTimeout(handleTrackSettled, 140);
    }
  }, { passive: true });

  if (supportsScrollEnd) {
    els.posterTrack.addEventListener('scrollend', handleTrackSettled);
  }

  els.posterTrack.addEventListener('keydown', (e) => {
    if (e.target !== els.posterTrack) return;
    const dayCount = state.weather?.daily?.length || 0;
    if (dayCount <= 1) return;

    const baseIdx = state.pendingDayIndex ?? state.selectedDayIndex;
    if (e.key === 'ArrowRight') {
      e.preventDefault();
      selectDay(baseIdx + 1);
    } else if (e.key === 'ArrowLeft') {
      e.preventDefault();
      selectDay(baseIdx - 1);
    } else if (e.key === 'Home') {
      e.preventDefault();
      selectDay(0);
    } else if (e.key === 'End') {
      e.preventDefault();
      selectDay(dayCount - 1);
    }
  });

  if (typeof ResizeObserver !== 'undefined') {
    let prevWidth = els.posterTrack.clientWidth;
    state.trackResizeObserver = new ResizeObserver(() => {
      const width = els.posterTrack.clientWidth;
      if (!width || width === prevWidth) return;
      prevWidth = width;
      const targetSlide = state.slideEls[state.selectedDayIndex];
      if (!targetSlide) return;
      state.isProgrammaticSnap = true;
      state.pendingDayIndex = null;
      state.pendingScrollOrigin = null;
      els.posterTrack.scrollTo({ left: targetSlide.offsetLeft, behavior: 'auto' });
      requestAnimationFrame(() => {
        state.isProgrammaticSnap = false;
      });
    });
    state.trackResizeObserver.observe(els.posterTrack);

    const bottomBar = els.poster?.querySelector('.poster-bottom-bar');
    if (bottomBar) {
      const bottomObserver = new ResizeObserver((entries) => {
        for (const entry of entries) {
          const height = Math.ceil(entry.borderBoxSize?.[0]?.blockSize ?? entry.contentRect.height);
          if (height > 0) {
            els.poster.style.setProperty('--poster-bottom-reserve', `${height}px`);
          }
        }
      });
      bottomObserver.observe(bottomBar);
    }
  }
}

function renderAll({ immediate = false } = {}) {
  const loc = state.location;
  const weather = state.weather;

  // Location labels
  if (loc) {
    els.posterCityName.textContent = loc.name;
    els.workspaceCityName.textContent = loc.name;
    const sub = formatLocationSubtitle(loc);
    const modeTag = loc.mode === 'geo' ? 'Ubicación actual' : loc.mode === 'fallback' ? 'Referencia' : 'Ciudad elegida';
    els.workspaceCitySub.textContent = sub ? `${sub} · ${modeTag}` : modeTag;
  } else {
    els.posterCityName.textContent = 'Ubicación';
    els.workspaceCityName.textContent = 'Ubicación';
    els.workspaceCitySub.textContent = 'Detectando…';
  }

  // Unit toggle
  els.unitToggleLabel.textContent = `°${state.unit}`;

  if (!weather) {
    updateStageSwitcherChips();
    updateDocumentTitle();
    return;
  }

  const daily = Array.isArray(weather.daily) ? weather.daily : [];
  const maxDayIndex = Math.max(0, daily.length - 1);
  if (state.selectedDayIndex > maxDayIndex) state.selectedDayIndex = 0;
  if (state.visualDayIndex > maxDayIndex) state.visualDayIndex = state.selectedDayIndex;

  if (state.isLoading) {
    setPosterLoading(false, { instant: immediate });
  } else if (els.posterDayNav) {
    els.posterDayNav.hidden = daily.length <= 1;
  }

  ensurePosterPool(daily);
  updateAllSlides({ immediate });
  syncPosterChromeToDay(state.visualDayIndex);
  updateDayNavControls(state.selectedDayIndex);
  scrollTrackToDay(state.selectedDayIndex, { instant: true });

  // 7-Day Forecast list (preserved in full; selection state synced inside)
  renderDaily(daily, weather.weekMin, weather.weekMax);

  // Selected-day Editorial Brief, Hourly Timeline, and 6-Cell Atmosphere Grid
  renderSelectedDayWorkspace();
  updateDocumentTitle();

  state.hasRenderedOnce = true;
}

function updateHourlyScrollControls() {
  const list = els.hourlyList;
  if (!list) return;
  const maxScroll = Math.max(0, list.scrollWidth - list.clientWidth);
  const atStart = list.scrollLeft <= 2;
  const atEnd = maxScroll <= 2 || list.scrollLeft >= maxScroll - 2;
  if (els.hourlyPrevBtn) {
    els.hourlyPrevBtn.disabled = atStart;
  }
  if (els.hourlyNextBtn) {
    els.hourlyNextBtn.disabled = atEnd;
  }
}

function scheduleHourlyScrollControlsUpdate() {
  if (state.hourlyScrollRaf !== null) return;
  state.hourlyScrollRaf = requestAnimationFrame(() => {
    state.hourlyScrollRaf = null;
    updateHourlyScrollControls();
  });
}

function scrollHourlyBy(direction) {
  const list = els.hourlyList;
  if (!list) return;
  const step = Math.max(1, Math.round(list.clientWidth * 0.8));
  const prefersReduced = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  list.scrollBy({
    left: direction * step,
    behavior: prefersReduced ? 'auto' : 'smooth',
  });
}

function syncMiniIcon(iconWrap, weatherCode, isDay) {
  const iconKey = `${weatherCode}:${isDay}`;
  if (iconWrap.dataset.iconKey === iconKey) return;
  iconWrap.dataset.iconKey = iconKey;
  iconWrap.innerHTML = renderMiniIcon(weatherCode, isDay);
}

function initHourlyScrollHints() {
  if (!els.hourlyList) return;
  updateHourlyScrollControls();
  requestAnimationFrame(updateHourlyScrollControls);

  if (typeof IntersectionObserver === 'undefined') return;
  if (typeof CSS !== 'undefined' && CSS.supports('animation-timeline', 'scroll(self inline)')) return;

  const first = els.hourlyList.firstElementChild;
  const last = els.hourlyList.lastElementChild;
  if (!first || !last || first === last) {
    if (state.hourlyHintsObserver) {
      state.hourlyHintsObserver.disconnect();
    }
    state.hourlyHintsFirst = null;
    state.hourlyHintsLast = null;
    els.hourlyList.classList.remove('more-start', 'more-end');
    return;
  }

  if (!state.hourlyHintsObserver) {
    state.hourlyHintsObserver = new IntersectionObserver(
      (entries) => {
        for (const { target, intersectionRatio } of entries) {
          if (target === state.hourlyHintsFirst) {
            els.hourlyList.classList.toggle('more-start', intersectionRatio < 1);
          } else if (target === state.hourlyHintsLast) {
            els.hourlyList.classList.toggle('more-end', intersectionRatio < 1);
          }
        }
      },
      { root: els.hourlyList, threshold: 1, rootMargin: '1px' },
    );
  }

  if (first !== state.hourlyHintsFirst) {
    if (state.hourlyHintsFirst && state.hourlyHintsFirst !== last) {
      state.hourlyHintsObserver.unobserve(state.hourlyHintsFirst);
    }
    state.hourlyHintsFirst = first;
    state.hourlyHintsObserver.observe(first);
  }

  if (last !== state.hourlyHintsLast) {
    if (state.hourlyHintsLast && state.hourlyHintsLast !== first) {
      state.hourlyHintsObserver.unobserve(state.hourlyHintsLast);
    }
    state.hourlyHintsLast = last;
    state.hourlyHintsObserver.observe(last);
  }
}

function createHourlyItemElement() {
  const itemEl = document.createElement('div');
  itemEl.className = 'hourly-item';

  const timeEl = document.createElement('span');
  timeEl.className = 'hourly-time';

  const iconWrap = document.createElement('span');

  const condSr = document.createElement('span');
  condSr.className = 'visually-hidden';

  const tempEl = document.createElement('strong');
  tempEl.className = 'hourly-temp';

  const rainEl = document.createElement('span');
  rainEl.className = 'hourly-rain';

  itemEl.append(timeEl, iconWrap, condSr, tempEl, rainEl);
  itemEl._refs = {
    timeEl,
    iconWrap,
    condSr,
    tempEl,
    rainEl,
  };
  return itemEl;
}

function ensureHourlyEmptyElement() {
  if (state.hourlyEmptyEl) return state.hourlyEmptyEl;
  const itemEl = document.createElement('div');
  itemEl.className = 'hourly-item';
  const timeEl = document.createElement('span');
  timeEl.className = 'hourly-time';
  timeEl.textContent = 'Sin detalle';
  const noteEl = document.createElement('span');
  noteEl.className = 'hourly-rain';
  noteEl.textContent = 'Actualizá para ver horas';
  itemEl.append(timeEl, noteEl);
  state.hourlyEmptyEl = itemEl;
  return itemEl;
}

function renderHourly(hourly) {
  if (!Array.isArray(hourly) || hourly.length === 0) {
    const emptyEl = ensureHourlyEmptyElement();
    if (els.hourlyList.firstElementChild !== emptyEl || els.hourlyList.childElementCount !== 1) {
      els.hourlyList.replaceChildren(emptyEl);
    }
    initHourlyScrollHints();
    return;
  }

  if (state.hourlyEmptyEl && state.hourlyEmptyEl.parentNode === els.hourlyList) {
    state.hourlyEmptyEl.remove();
  }

  const count = hourly.length;
  while (state.hourlyItemEls.length < count) {
    state.hourlyItemEls.push(createHourlyItemElement());
  }

  for (let i = 0; i < count; i += 1) {
    const item = hourly[i];
    const itemEl = state.hourlyItemEls[i];
    const refs = itemEl._refs;

    itemEl.classList.toggle('is-now', Boolean(item.isNow));
    refs.timeEl.textContent = item.hourLabel;
    syncMiniIcon(refs.iconWrap, item.weatherCode, item.isDay);
    refs.condSr.textContent = describeWmoCode(item.weatherCode, item.isDay);
    refs.tempEl.textContent = `${convertTemp(item.temp, state.unit)}°`;
    refs.rainEl.textContent = item.precipProb >= 15 ? `${item.precipProb}%` : '';
  }

  while (els.hourlyList.children.length > count) {
    els.hourlyList.lastElementChild.remove();
  }

  if (els.hourlyList.children.length < count) {
    const frag = document.createDocumentFragment();
    for (let i = els.hourlyList.children.length; i < count; i += 1) {
      frag.appendChild(state.hourlyItemEls[i]);
    }
    els.hourlyList.appendChild(frag);
  }

  initHourlyScrollHints();
}

function createDailyRowElement() {
  const li = document.createElement('li');
  li.className = 'daily-row scroll-reveal';

  const btn = document.createElement('button');
  btn.type = 'button';
  btn.className = 'daily-row-btn';

  const dayCol = document.createElement('div');
  dayCol.className = 'daily-day';
  const dayStrong = document.createElement('strong');
  const daySpan = document.createElement('span');
  dayCol.append(dayStrong, daySpan);

  const iconWrap = document.createElement('span');

  const condEl = document.createElement('span');
  condEl.className = 'daily-cond';

  const rangeGroup = document.createElement('div');
  rangeGroup.className = 'daily-range-group';

  const minEl = document.createElement('span');
  minEl.className = 'daily-min';

  const track = document.createElement('div');
  track.className = 'daily-bar-track';
  track.setAttribute('aria-hidden', 'true');

  const fill = document.createElement('span');
  fill.className = 'daily-bar-fill';
  track.appendChild(fill);

  const maxEl = document.createElement('strong');
  maxEl.className = 'daily-max';

  rangeGroup.append(minEl, track, maxEl);
  btn.append(dayCol, iconWrap, condEl, rangeGroup);
  li.appendChild(btn);

  li._refs = {
    btn,
    dayStrong,
    daySpan,
    iconWrap,
    condEl,
    minEl,
    fill,
    maxEl,
  };
  return li;
}

function renderDaily(daily, weekMin, weekMax) {
  const span = Math.max(1, (weekMax ?? 30) - (weekMin ?? 0));
  const count = daily.length;

  while (state.dailyRowEls.length < count) {
    state.dailyRowEls.push(createDailyRowElement());
  }

  for (let i = 0; i < count; i += 1) {
    const day = daily[i];
    const selected = i === state.selectedDayIndex;
    const li = state.dailyRowEls[i];
    const refs = li._refs;

    li.classList.toggle('is-selected', selected);
    refs.btn.dataset.dailyPick = String(i);
    if (selected) {
      refs.btn.setAttribute('aria-current', 'true');
    } else {
      refs.btn.removeAttribute('aria-current');
    }

    refs.dayStrong.textContent = day.dayLabel;
    refs.daySpan.textContent = day.dateLabel;
    syncMiniIcon(refs.iconWrap, day.weatherCode, 1);

    const condText = describeWmoCode(day.weatherCode, 1);
    refs.condEl.textContent = day.precipProbMax >= 25 ? `${condText} · ${day.precipProbMax}%` : condText;

    refs.minEl.textContent = `${convertTemp(day.tempMin, state.unit)}°`;

    const startPct = Math.max(0, Math.min(100, (((day.tempMin ?? weekMin) - weekMin) / span) * 100));
    const widthPct = Math.max(8, Math.min(100 - startPct, (((day.tempMax ?? weekMax) - (day.tempMin ?? weekMin)) / span) * 100));
    refs.fill.style.setProperty('--bar-start', `${startPct.toFixed(1)}%`);
    refs.fill.style.setProperty('--bar-width', `${widthPct.toFixed(1)}%`);

    refs.maxEl.textContent = `${convertTemp(day.tempMax, state.unit)}°`;
  }

  while (els.dailyList.children.length > count) {
    const removed = els.dailyList.lastElementChild;
    if (state.scrollObserver && removed) {
      state.scrollObserver.unobserve(removed);
      state.observedScrollReveals.delete(removed);
    }
    removed?.remove();
  }

  if (els.dailyList.children.length < count) {
    const frag = document.createDocumentFragment();
    for (let i = els.dailyList.children.length; i < count; i += 1) {
      frag.appendChild(state.dailyRowEls[i]);
    }
    els.dailyList.appendChild(frag);
    observeScrollReveals(els.dailyList);
  }
}

function applyResolvedWeather(
  loc,
  weather,
  { announce = false, clearBannerOnOk = false, immediate = false, skipCacheWrite = false } = {},
) {
  state.location = loc;
  state.weather = weather;
  const maxDayIndex = Math.max(0, (weather?.daily?.length || 1) - 1);
  if (state.selectedDayIndex > maxDayIndex) {
    state.selectedDayIndex = 0;
    state.visualDayIndex = 0;
  }
  if (!skipCacheWrite) {
    saveCachedWeather(loc, weather);
  }
  if (clearBannerOnOk) {
    setBanner(null);
  }
  setPosterLoading(false, { instant: immediate });
  renderAll({ immediate });
  if (announce) {
    announcePolite(`Clima actualizado para ${loc.name}: ${formatTemp(weather.current.temp, state.unit)}, ${describeWmoCode(weather.current.weatherCode, weather.current.isDay)}.`);
  }
}

function handleWeatherFetchError(loc, err, { silent = false, retryFn = null } = {}) {
  if (err?.name === 'AbortError') return;

  if (!state.weather) {
    const offlineCached = loc ? loadCachedWeather(loc, { maxAgeMs: Infinity }) : null;
    if (offlineCached) {
      applyResolvedWeather(loc, offlineCached, {
        announce: false,
        clearBannerOnOk: false,
        immediate: false,
        skipCacheWrite: true,
      });
      setBanner({
        tone: 'info',
        message: `Sin conexión. Mostrando el último pronóstico guardado para ${loc.name}.`,
        actions: retryFn ? [{ label: 'Reintentar', onClick: retryFn }] : [],
      });
      return;
    }

    const placeMsg = loc?.name ? `para ${loc.name}` : 'en este momento';
    setPosterLoading(true, {
      message: `No pudimos cargar el pronóstico ${placeMsg}. Revisá tu conexión e intentá de nuevo.`,
      state: 'error',
    });
  } else if (silent) {
    return;
  }

  const labelPlace = loc?.name || 'tu ubicación';
  setBanner({
    tone: 'error',
    message: `No pudimos cargar el pronóstico para ${labelPlace}. Revisá tu conexión e intentá de nuevo.`,
    actions: [
      ...(retryFn ? [{ label: 'Reintentar', onClick: retryFn }] : []),
      {
        label: 'Elegir ciudad',
        onClick: () => openCityDialog(),
      },
    ],
  });
}

async function fetchGeoWeatherAndLabel(pos, { signal, fallbackLoc = null, requestSeq } = {}) {
  if (fallbackLoc && isNearLocation(fallbackLoc, pos)) {
    const reusedLoc = {
      ...fallbackLoc,
      lat: pos.lat,
      lon: pos.lon,
      mode: 'geo',
    };
    const weather = await fetchWeather(pos.lat, pos.lon, { signal });
    return { loc: reusedLoc, weather };
  }

  const weatherPromise = fetchWeather(pos.lat, pos.lon, { signal });
  const geocodePromise = reverseGeocode(pos.lat, pos.lon)
    .then((resolved) => ({ ...resolved, mode: 'geo' }))
    .catch(() => null);

  const weather = await weatherPromise;
  const resolvedFast = await Promise.race([
    geocodePromise,
    new Promise((resolve) => setTimeout(() => resolve(undefined), 250)),
  ]);

  if (resolvedFast) {
    return { loc: resolvedFast, weather };
  }

  const fallbackGeoLoc = {
    mode: 'geo',
    name: 'Tu ubicación',
    region: '',
    country: '',
    countryCode: '',
    lat: pos.lat,
    lon: pos.lon,
    timezone: weather?.meta?.timezone || '',
  };

  if (resolvedFast === undefined) {
    geocodePromise.then((lateLoc) => {
      if (!lateLoc || signal?.aborted || state.locationRequestSeq !== requestSeq) return;
      state.location = lateLoc;
      state.retryLocation = lateLoc;
      saveLocation(lateLoc);
      saveCachedWeather(lateLoc, weather);
      renderAll({ immediate: true });
    });
  }

  return { loc: fallbackGeoLoc, weather };
}

async function loadWeatherForLocation(
  loc,
  { announce = false, clearBannerOnOk = false, silent = false } = {},
) {
  const requestSeq = ++state.locationRequestSeq;
  state.location = loc;
  state.retryLocation = loc;
  if (state.weatherAbort) state.weatherAbort.abort();
  state.weatherAbort = new AbortController();

  if (!state.weather) {
    setPosterLoading(true, {
      message: `Consultando clima en ${loc.name}…`,
      state: 'loading',
    });
  }

  if (!silent) {
    els.refreshBtn?.classList.add('is-refreshing');
  }
  if (!state.weather || !state.hasRenderedOnce) {
    renderAll();
  }

  try {
    const weather = await fetchWeather(loc.lat, loc.lon, { signal: state.weatherAbort.signal });
    if (state.locationRequestSeq !== requestSeq) return;
    applyResolvedWeather(loc, weather, { announce, clearBannerOnOk });
  } catch (err) {
    if (state.locationRequestSeq !== requestSeq) return;
    handleWeatherFetchError(loc, err, {
      silent,
      retryFn: () => loadWeatherForLocation(loc, { announce: true, clearBannerOnOk: true }),
    });
  } finally {
    if (state.locationRequestSeq === requestSeq) {
      els.refreshBtn?.classList.remove('is-refreshing');
    }
  }
}

function setGpsLocating(locating) {
  els.posterGpsTrigger?.classList.toggle('is-locating', locating);
  els.desktopGpsTrigger?.classList.toggle('is-locating', locating);
}

async function detectUserLocation({ triggeredByUser = false } = {}) {
  const requestSeq = ++state.locationRequestSeq;
  setGpsLocating(true);
  if (triggeredByUser) {
    els.dialogGpsNote.textContent = 'Solicitando permiso de ubicación…';
  }
  if (!state.isLoading || triggeredByUser) {
    setBanner({
      tone: 'info',
      message: 'Detectando tu ubicación actual… Podés elegir una ciudad manualmente en cualquier momento.',
      actions: [
        {
          label: 'Elegir ciudad',
          onClick: () => openCityDialog(),
        },
      ],
    });
  } else {
    setPosterLoading(true, {
      message: 'Detectando tu ubicación…',
      state: 'loading',
    });
  }

  let pos;
  try {
    pos = await requestBrowserPosition({
      timeout: triggeredByUser ? 9000 : 7000,
      maximumAge: 300000,
    });
  } finally {
    setGpsLocating(false);
  }

  if (state.locationRequestSeq !== requestSeq) return;

  if (!pos.ok) {
    state.lastGeoFailedReason = pos.reason;
    const saved = loadSavedLocation();
    const fallbackLoc = saved || DEFAULT_CITY;

    const reasonText = pos.reason === 'denied'
      ? `Permiso de ubicación denegado · Mostrando ${fallbackLoc.name}`
      : pos.reason === 'unsupported'
        ? `Tu navegador no soporta geolocalización · Mostrando ${fallbackLoc.name}`
        : `No pudimos detectar tu ubicación · Mostrando ${fallbackLoc.name}`;

    if (triggeredByUser) {
      els.dialogGpsNote.textContent = pos.reason === 'denied'
        ? 'El navegador bloqueó el acceso a la ubicación. Podés habilitarlo o buscar una ciudad abajo.'
        : 'No se pudo obtener la posición GPS. Buscá tu ciudad abajo.';
    }

    setBanner({
      tone: 'info',
      message: reasonText,
      actions: [
        {
          label: 'Elegir ciudad',
          onClick: () => openCityDialog(),
        },
        ...(pos.reason !== 'unsupported'
          ? [{ label: 'Reintentar GPS', onClick: () => detectUserLocation({ triggeredByUser: true }) }]
          : []),
      ],
    });

    await loadWeatherForLocation(fallbackLoc, { announce: true, clearBannerOnOk: false });
    return;
  }

  if (state.isLoading) {
    setPosterLoading(true, {
      message: 'Consultando el tiempo…',
      state: 'loading',
    });
  }

  if (state.weatherAbort) state.weatherAbort.abort();
  state.weatherAbort = new AbortController();
  els.refreshBtn?.classList.add('is-refreshing');

  const savedNearCandidate = loadSavedLocation();
  try {
    const { loc: geoLoc, weather } = await fetchGeoWeatherAndLabel(pos, {
      signal: state.weatherAbort.signal,
      fallbackLoc: savedNearCandidate,
      requestSeq,
    });
    if (state.locationRequestSeq !== requestSeq) return;

    state.retryLocation = geoLoc;
    if (!savedNearCandidate || !isNearLocation(savedNearCandidate, geoLoc)) {
      state.selectedDayIndex = 0;
      state.visualDayIndex = 0;
      state.stageOverride = 'live';
    }
    saveLocation(geoLoc);
    if (triggeredByUser) {
      els.dialogGpsNote.textContent = `Ubicación detectada: ${geoLoc.name}`;
      closeCityDialog();
    }
    applyResolvedWeather(geoLoc, weather, { announce: true, clearBannerOnOk: true });
  } catch (err) {
    if (state.locationRequestSeq !== requestSeq) return;
    const offlineFallback = savedNearCandidate && isNearLocation(savedNearCandidate, pos)
      ? savedNearCandidate
      : { name: 'tu ubicación', lat: pos.lat, lon: pos.lon };
    state.retryLocation = null;
    handleWeatherFetchError(offlineFallback, err, {
      silent: false,
      retryFn: () => detectUserLocation({ triggeredByUser: true }),
    });
  } finally {
    if (state.locationRequestSeq === requestSeq) {
      els.refreshBtn?.classList.remove('is-refreshing');
    }
  }
}

async function refreshGeoInBackground(savedLoc) {
  const bootSeq = state.locationRequestSeq;
  const pos = await requestBrowserPosition({ timeout: 5000, maximumAge: 600000 });
  if (!pos.ok || state.locationRequestSeq !== bootSeq) return;
  if (isNearLocation(savedLoc, pos)) return;

  const requestSeq = ++state.locationRequestSeq;
  if (state.weatherAbort) state.weatherAbort.abort();
  state.weatherAbort = new AbortController();

  try {
    const { loc: geoLoc, weather } = await fetchGeoWeatherAndLabel(pos, {
      signal: state.weatherAbort.signal,
      fallbackLoc: savedLoc,
      requestSeq,
    });
    if (state.locationRequestSeq !== requestSeq) return;
    state.retryLocation = geoLoc;
    state.selectedDayIndex = 0;
    state.visualDayIndex = 0;
    state.stageOverride = 'live';
    saveLocation(geoLoc);
    applyResolvedWeather(geoLoc, weather, { announce: false, clearBannerOnOk: true });
  } catch {
    // Silent background update failure preserves already-loaded forecast
  }
}

function selectManualCity(city) {
  const manualLoc = {
    mode: 'manual',
    name: city.name,
    region: city.region || '',
    country: city.country || '',
    countryCode: city.countryCode || '',
    lat: Number(city.lat),
    lon: Number(city.lon),
    timezone: city.timezone || '',
  };
  saveLocation(manualLoc);
  state.recents = addRecentCity(manualLoc);
  state.stageOverride = 'live';
  state.selectedDayIndex = 0;
  state.visualDayIndex = 0;
  renderCityLists();
  closeCityDialog();
  loadWeatherForLocation(manualLoc, { announce: true, clearBannerOnOk: true });
}

function createCityListItem(city) {
  const li = document.createElement('li');
  const btn = document.createElement('button');
  btn.type = 'button';
  btn.className = 'city-option-btn';

  const main = document.createElement('span');
  main.className = 'city-option-main';

  const title = document.createElement('strong');
  title.textContent = city.name;

  const sub = document.createElement('span');
  sub.textContent = [city.region, city.country].filter((v) => v && v !== city.name).join(' · ') || 'Ciudad';

  main.append(title, sub);

  const code = document.createElement('span');
  code.className = 'city-option-code';
  code.textContent = city.countryCode || '';

  btn.append(main, code);
  btn.addEventListener('click', () => selectManualCity(city));
  li.appendChild(btn);
  return li;
}

function renderCityLists() {
  // Recents
  if (state.recents.length > 0) {
    els.cityRecentsWrap.hidden = false;
    const frag = document.createDocumentFragment();
    for (const city of state.recents) {
      frag.appendChild(createCityListItem(city));
    }
    els.cityRecentsList.replaceChildren(frag);
  } else {
    els.cityRecentsWrap.hidden = true;
    els.cityRecentsList.replaceChildren();
  }

  // Quick cities
  const quickFrag = document.createDocumentFragment();
  for (const city of QUICK_CITIES) {
    quickFrag.appendChild(createCityListItem(city));
  }
  els.cityQuickList.replaceChildren(quickFrag);
}

async function runCitySearch(query) {
  const trimmed = query.trim();
  if (trimmed.length < 2) {
    els.cityResultsWrap.hidden = true;
    els.cityResultsList.replaceChildren();
    els.citySearchStatus.textContent = '';
    return;
  }

  if (state.searchAbort) state.searchAbort.abort();
  state.searchAbort = new AbortController();
  els.citySearchStatus.textContent = 'Buscando…';

  try {
    const results = await searchCities(trimmed, { signal: state.searchAbort.signal });
    els.cityResultsWrap.hidden = false;

    if (results.length === 0) {
      els.citySearchStatus.textContent = 'Sin coincidencias';
      const emptyLi = document.createElement('li');
      emptyLi.className = 'city-empty-note';
      emptyLi.textContent = `Sin coincidencias para "${trimmed}".`;
      els.cityResultsList.replaceChildren(emptyLi);
      return;
    }

    els.citySearchStatus.textContent = results.length === 1
      ? '1 resultado'
      : `${results.length} resultados`;

    const frag = document.createDocumentFragment();
    for (const city of results) {
      frag.appendChild(createCityListItem(city));
    }
    els.cityResultsList.replaceChildren(frag);
  } catch (err) {
    if (err?.name === 'AbortError') return;
    els.citySearchStatus.textContent = 'Error de red';
  }
}

function openCityDialog() {
  renderCityLists();
  els.dialogGpsNote.textContent = '';
  els.cityDialog.removeAttribute('data-closing');
  if (!els.cityDialog.open) {
    els.cityDialog.showModal();
  }
  els.citySearchInput.focus();
}

async function closeCityDialog() {
  if (!els.cityDialog.open) return;
  if (!supportsTopLayerExit()) {
    els.cityDialog.setAttribute('data-closing', '');
    const animations = els.cityDialog.getAnimations({ subtree: true });
    if (animations.length > 0) {
      await Promise.race([
        Promise.allSettled(animations.map((a) => a.finished)),
        new Promise((r) => setTimeout(r, 400)),
      ]);
    }
    if (!els.cityDialog.hasAttribute('data-closing')) return;
    els.cityDialog.removeAttribute('data-closing');
  }
  if (els.cityDialog.open) {
    els.cityDialog.close();
  }
}

function installClosedByFallback(dialog) {
  if ('closedBy' in HTMLDialogElement.prototype) return;
  const outside = (e) => {
    const r = dialog.getBoundingClientRect();
    return e.clientX < r.left || e.clientX > r.right || e.clientY < r.top || e.clientY > r.bottom;
  };
  let pressedOutside = false;
  dialog.addEventListener('pointerdown', (e) => {
    pressedOutside = outside(e);
  });
  dialog.addEventListener('pointerup', (e) => {
    if (pressedOutside && outside(e)) {
      closeCityDialog();
    }
  });
}

function triggerTempUpdatePop() {
  clearTimeout(state.tempUpdateTimer);
  const activeTemp = state.slideEls[state.selectedDayIndex]?._refs?.temp;
  const targets = [activeTemp, ...document.querySelectorAll('.atmo-value')].filter(Boolean);
  for (const el of targets) {
    el.classList.remove('is-updating');
    void el.offsetWidth;
    el.classList.add('is-updating');
  }
  state.tempUpdateTimer = setTimeout(() => {
    for (const el of targets) {
      el.classList.remove('is-updating');
    }
  }, 360);
}

function bindEvents() {
  els.posterCityTrigger.addEventListener('click', openCityDialog);
  els.desktopCityTrigger.addEventListener('click', openCityDialog);
  els.loaderCityTrigger?.addEventListener('click', openCityDialog);
  els.loaderRetryBtn?.addEventListener('click', () => {
    if (state.retryLocation) {
      loadWeatherForLocation(state.retryLocation, { announce: true, clearBannerOnOk: true });
    } else {
      detectUserLocation({ triggeredByUser: true });
    }
  });
  els.cityDialogClose.addEventListener('click', closeCityDialog);

  const desktopSwitcherMedia = window.matchMedia('(min-width: 960px) and (min-height: 541px)');
  desktopSwitcherMedia.addEventListener?.('change', (e) => {
    if (!e.matches && state.stageOverride !== 'live') {
      state.stageOverride = 'live';
      renderAll();
    }
  });

  els.cityDialog.addEventListener('cancel', (e) => {
    if (!supportsTopLayerExit()) {
      e.preventDefault();
      closeCityDialog();
    }
  });

  els.cityDialog.addEventListener('close', () => {
    els.cityDialog.removeAttribute('data-closing');
    els.cityDialog.returnValue = '';
  });

  installClosedByFallback(els.cityDialog);

  els.posterGpsTrigger.addEventListener('click', () => detectUserLocation({ triggeredByUser: true }));
  els.desktopGpsTrigger.addEventListener('click', () => detectUserLocation({ triggeredByUser: true }));
  els.dialogGpsBtn.addEventListener('click', () => detectUserLocation({ triggeredByUser: true }));

  els.dayPrevBtn?.addEventListener('click', () => {
    const baseIdx = state.pendingDayIndex ?? state.selectedDayIndex;
    selectDay(baseIdx - 1);
  });

  els.dayNextBtn?.addEventListener('click', () => {
    const baseIdx = state.pendingDayIndex ?? state.selectedDayIndex;
    selectDay(baseIdx + 1);
  });

  els.posterDayMarkers?.addEventListener('click', (e) => {
    const marker = e.target.closest('[data-day-marker]');
    if (!marker) return;
    const idx = Number(marker.dataset.dayMarker);
    if (Number.isFinite(idx)) {
      selectDay(idx);
    }
  });

  els.dailyList?.addEventListener('click', (e) => {
    const btn = e.target.closest('[data-daily-pick]');
    if (!btn) return;
    const idx = Number(btn.dataset.dailyPick);
    if (Number.isFinite(idx)) {
      selectDay(idx);
    }
  });

  els.backToTodayBtn?.addEventListener('click', () => {
    selectDay(0);
  });

  els.hourlyPrevBtn?.addEventListener('click', () => scrollHourlyBy(-1));
  els.hourlyNextBtn?.addEventListener('click', () => scrollHourlyBy(1));
  els.hourlyList?.addEventListener('scroll', scheduleHourlyScrollControlsUpdate, { passive: true });
  els.hourlyList?.addEventListener('scrollend', updateHourlyScrollControls, { passive: true });
  window.addEventListener('resize', scheduleHourlyScrollControlsUpdate, { passive: true });
  if (els.hourlyList && typeof ResizeObserver !== 'undefined') {
    state.hourlyResizeObserver = new ResizeObserver(scheduleHourlyScrollControlsUpdate);
    state.hourlyResizeObserver.observe(els.hourlyList);
  }

  els.unitToggleBtn.addEventListener('click', () => {
    state.unit = state.unit === 'C' ? 'F' : 'C';
    saveUnit(state.unit);
    renderAll();
    triggerTempUpdatePop();
    announcePolite(`Unidad cambiada a grados ${state.unit === 'C' ? 'Celsius' : 'Fahrenheit'}`);
  });

  if (els.moodtimeMarkBtn) {
    els.moodtimeMarkBtn.addEventListener('click', () => {
      if (state.selectedDayIndex !== 0) {
        selectDay(0, { announce: true });
      } else if (state.stageOverride !== 'live') {
        state.stageOverride = 'live';
        renderAll();
        const active = STAGES[getActiveStageId()];
        if (active) {
          announcePolite(`Volviste a etapa en vivo ${active.index}: ${active.titleLine1} ${active.titleLine2}`);
        }
      }
      window.scrollTo({ top: 0, behavior: window.matchMedia('(prefers-reduced-motion: reduce)').matches ? 'auto' : 'smooth' });
    });
  }

  els.refreshBtn.addEventListener('click', () => {
    if (state.location) {
      loadWeatherForLocation(state.location, { announce: true, clearBannerOnOk: true });
    }
  });

  els.stageSwitcherRow.addEventListener('click', (e) => {
    const btn = e.target.closest('[data-stage-pick]');
    if (!btn) return;
    const nextStage = btn.dataset.stagePick;
    if (!nextStage || nextStage === state.stageOverride) return;
    state.stageOverride = nextStage;
    renderAll();
    const active = STAGES[getActiveStageId()];
    if (active) {
      announcePolite(`Etapa visual ${active.index}: ${active.titleLine1} ${active.titleLine2}`);
    }
  });

  const handleMotionToggle = () => {
    state.motionPaused = !state.motionPaused;
    syncMotionState({ announce: true });
  };

  if (els.motionToggleBtn) {
    els.motionToggleBtn.addEventListener('click', handleMotionToggle);
  }
  if (els.posterMotionToggleBtn) {
    els.posterMotionToggleBtn.addEventListener('click', handleMotionToggle);
  }

  const hexResetTimers = new WeakMap();
  els.posterTrack?.addEventListener('click', async (e) => {
    const hexBtn = e.target.closest('[data-copy-hex]');
    if (!hexBtn) return;
    const slide = hexBtn.closest('.poster-slide');
    const dayIdx = Number(slide?.dataset.dayIndex ?? state.selectedDayIndex);
    const active = STAGES[getStageIdForDay(dayIdx)];
    const hexSpan = slide?._refs?.stageHex || hexBtn.querySelector('span');
    const hex = active?.hex || hexSpan?.textContent || '';
    if (!hex) return;
    try {
      await navigator.clipboard.writeText(hex);
      clearTimeout(hexResetTimers.get(hexBtn));
      if (hexSpan) hexSpan.textContent = `Copiado ${hex}`;
      hexBtn.classList.add('is-copied');
      announcePolite(`Color ${hex} copiado al portapapeles`);
      const timer = setTimeout(() => {
        hexBtn.classList.remove('is-copied');
        const current = STAGES[getStageIdForDay(dayIdx)];
        if (current && hexSpan) hexSpan.textContent = current.hex;
      }, 1500);
      hexResetTimers.set(hexBtn, timer);
    } catch {
      announcePolite(`Hexadecimal de la etapa: ${hex}`);
    }
  });

  // IME-safe city search input
  els.citySearchInput.addEventListener('compositionstart', () => {
    state.isComposing = true;
  });
  els.citySearchInput.addEventListener('compositionend', (e) => {
    state.isComposing = false;
    clearTimeout(state.searchTimer);
    state.searchTimer = setTimeout(() => runCitySearch(e.target.value), 160);
  });
  els.citySearchInput.addEventListener('input', (e) => {
    if (state.isComposing || e.isComposing) return;
    clearTimeout(state.searchTimer);
    state.searchTimer = setTimeout(() => runCitySearch(e.target.value), 240);
  });
}

function initScrollRevealFallback() {
  const supportsScrollDriven =
    typeof CSS !== 'undefined'
    && CSS.supports('(animation-timeline: view()) and (animation-range: entry)');
  const wantsMotion = window.matchMedia('(prefers-reduced-motion: no-preference)').matches;

  if (supportsScrollDriven || !wantsMotion || typeof IntersectionObserver === 'undefined') {
    return;
  }

  document.documentElement.classList.add('js-scroll-fallback');
  state.scrollObserver = new IntersectionObserver(
    (entries) => {
      for (const entry of entries) {
        if (entry.isIntersecting) {
          entry.target.classList.add('is-revealed');
          state.scrollObserver.unobserve(entry.target);
          state.observedScrollReveals.delete(entry.target);
        }
      }
    },
    { threshold: 0.08, rootMargin: '0px 0px -24px 0px' },
  );

  observeScrollReveals(document);
}

function observeScrollReveals(root = document) {
  if (!state.scrollObserver) return;
  for (const el of root.querySelectorAll('.scroll-reveal:not(.is-revealed)')) {
    if (state.observedScrollReveals.has(el)) continue;
    state.observedScrollReveals.add(el);
    state.scrollObserver.observe(el);
  }
}

function registerServiceWorker() {
  if (!('serviceWorker' in navigator)) return;
  const swUrl = new URL('../sw.js', import.meta.url);
  const scopeUrl = new URL('../', import.meta.url);
  window.addEventListener('load', () => {
    navigator.serviceWorker
      .register(swUrl.href, { scope: scopeUrl.pathname, updateViaCache: 'none' })
      .catch((err) => {
        console.warn('No se pudo registrar el Service Worker de Moodtime:', err);
      });
  });
}

function initInstallFlow() {
  const installButtons = [els.posterInstallBtn, els.installAppBtn].filter(Boolean);
  if (installButtons.length === 0) return;

  const standaloneMedia = window.matchMedia('(display-mode: standalone)');
  const isRunningStandalone = () =>
    standaloneMedia.matches || window.navigator.standalone === true;

  const setInstallButtonsHidden = (hidden) => {
    for (const btn of installButtons) {
      btn.hidden = hidden;
    }
  };

  const setInstallButtonsBusy = (busy) => {
    for (const btn of installButtons) {
      if (busy) {
        btn.setAttribute('aria-disabled', 'true');
      } else {
        btn.removeAttribute('aria-disabled');
      }
    }
  };

  const supportsWebInstall =
    typeof Navigator !== 'undefined' && typeof Navigator.prototype.install === 'function';

  if (isRunningStandalone()) {
    setInstallButtonsHidden(true);
    return;
  }

  if (supportsWebInstall) {
    setInstallButtonsHidden(false);
  }

  window.addEventListener('beforeinstallprompt', (event) => {
    event.preventDefault();
    state.deferredInstallPrompt = event;
    if (!isRunningStandalone() && !supportsWebInstall) {
      setInstallButtonsHidden(false);
    }
  });

  window.addEventListener('appinstalled', () => {
    state.deferredInstallPrompt = null;
    setInstallButtonsHidden(true);
    announcePolite('Moodtime se instaló en tu dispositivo.');
  });

  standaloneMedia.addEventListener?.('change', (event) => {
    if (event.matches) {
      state.deferredInstallPrompt = null;
      setInstallButtonsHidden(true);
    }
  });

  const handleInstallClick = async (event) => {
    const btn = event.currentTarget;
    if (btn.getAttribute('aria-disabled') === 'true') return;
    setInstallButtonsBusy(true);

    try {
      if (supportsWebInstall) {
        await navigator.install();
        announcePolite('Moodtime se instaló o abrió como aplicación.');
        setInstallButtonsHidden(true);
      } else if (state.deferredInstallPrompt) {
        const promptEvent = state.deferredInstallPrompt;
        state.deferredInstallPrompt = null;
        await promptEvent.prompt();
        const { outcome } = await promptEvent.userChoice;
        announcePolite(
          outcome === 'accepted'
            ? 'Moodtime se instaló en tu dispositivo.'
            : 'Instalación cancelada.',
        );
        if (!state.deferredInstallPrompt) {
          setInstallButtonsHidden(true);
        }
      }
    } catch (error) {
      if (error?.name === 'AbortError') {
        announcePolite('Instalación cancelada o no disponible en este momento.');
      } else {
        announcePolite('No se pudo iniciar la instalación.');
        console.error(error);
      }
    } finally {
      setInstallButtonsBusy(false);
    }
  };

  for (const btn of installButtons) {
    btn.addEventListener('click', handleInstallClick);
  }
}

function initPosterParallax() {
  if (!els.poster) return;
  const finePointer = window.matchMedia('(hover: hover) and (pointer: fine)');
  const wantsMotion = window.matchMedia('(prefers-reduced-motion: no-preference)');
  if (!finePointer.matches || !wantsMotion.matches) return;

  let rafId = null;
  let targetX = 0;
  let targetY = 0;

  const commit = () => {
    rafId = null;
    if (state.motionPaused) return;
    els.poster.style.setProperty('--poster-px', targetX.toFixed(3));
    els.poster.style.setProperty('--poster-py', targetY.toFixed(3));
  };

  els.poster.addEventListener('pointermove', (e) => {
    if (state.motionPaused) return;
    const rect = els.poster.getBoundingClientRect();
    if (!rect.width || !rect.height) return;
    targetX = Math.max(-1, Math.min(1, ((e.clientX - rect.left) / rect.width - 0.5) * 2));
    targetY = Math.max(-1, Math.min(1, ((e.clientY - rect.top) / rect.height - 0.5) * 2));
    if (rafId === null) {
      rafId = requestAnimationFrame(commit);
    }
  });

  els.poster.addEventListener('pointerleave', () => {
    targetX = 0;
    targetY = 0;
    if (rafId !== null) {
      cancelAnimationFrame(rafId);
      rafId = null;
    }
    els.poster.style.setProperty('--poster-px', '0');
    els.poster.style.setProperty('--poster-py', '0');
  });
}

async function initDailyQuote() {
  if (!els.dailyQuoteText || !els.dailyQuoteAuthor) return;
  try {
    const host = window.location.hostname.toLowerCase();
    const isBrusanHost = host === 'brusan.ar' || host.endsWith('.brusan-web.pages.dev');
    const quotesUrl = isBrusanHost
      ? '/assets/data/daily-quotes.json'
      : 'https://brusan.ar/assets/data/daily-quotes.json';
    const res = await fetch(quotesUrl, { cache: 'no-cache' });
    if (!res.ok) return;
    const payload = await res.json();
    const quotes = Array.isArray(payload?.quotes) ? payload.quotes : [];
    if (!quotes.length) return;
    const now = new Date();
    const dayIndex = Math.floor(Date.UTC(now.getFullYear(), now.getMonth(), now.getDate()) / 86400000);
    const entry = quotes[((dayIndex % quotes.length) + quotes.length) % quotes.length];
    if (entry?.es) {
      els.dailyQuoteText.textContent = `“${entry.es}”`;
    }
    if (entry?.author) {
      els.dailyQuoteAuthor.textContent = `— ${entry.author}`;
    }
  } catch {
    // Keep pre-rendered fallback quote
  }
}

function init() {
  cacheElements();
  syncMotionState();
  bindEvents();
  initPosterCarousel();
  initPosterVisibilityPause();
  initDailyQuote();
  initPosterParallax();
  initInstallFlow();
  registerServiceWorker();
  initScrollRevealFallback();
  renderCityLists();

  state.stageOverride = 'live';

  const saved = loadSavedLocation();
  if (saved) {
    const cachedWeather = loadCachedWeather(saved, { maxAgeMs: WEATHER_CACHE_FRESH_MS });
    if (cachedWeather) {
      applyResolvedWeather(saved, cachedWeather, {
        announce: false,
        clearBannerOnOk: true,
        immediate: true,
        skipCacheWrite: true,
      });
      loadWeatherForLocation(saved, { announce: false, clearBannerOnOk: true, silent: true });
    } else {
      setPosterLoading(true, {
        message: `Actualizando ${saved.name}…`,
        state: 'loading',
      });
      loadWeatherForLocation(saved, { announce: false, clearBannerOnOk: true });
    }

    if (saved.mode === 'geo') {
      refreshGeoInBackground(saved);
    }
    return;
  }

  // Brand-new first visit: show neutral Carbón splash while requesting location permission
  setPosterLoading(true, {
    message: 'Detectando tu ubicación…',
    state: 'loading',
  });
  detectUserLocation({ triggeredByUser: false });
}

document.addEventListener('DOMContentLoaded', init);
