import {
  STAGES,
  resolveStage,
  describeWmoCode,
  buildEditorialBrief,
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
  hasRenderedOnce: false,
  motionPaused: false,
  activeStageId: null,
  stageEnterTimer: null,
  stageTransitionTimer: null,
  scrollObserver: null,
  hourlyHintsObserver: null,
  tempUpdateTimer: null,
  deferredInstallPrompt: null,
};

const els = {};

function cacheElements() {
  els.metaThemeColor = document.getElementById('meta-theme-color');
  els.poster = document.getElementById('mood-poster');
  els.posterBgPrev = document.getElementById('poster-bg-prev');
  els.posterBgCurr = document.getElementById('poster-bg-curr');
  els.posterLoader = document.getElementById('poster-loader');
  els.posterLoaderSpinner = document.getElementById('poster-loader-spinner');
  els.posterLoaderMsg = document.getElementById('poster-loader-msg');
  els.loaderCityTrigger = document.getElementById('loader-city-trigger');
  els.loaderRetryBtn = document.getElementById('loader-retry-btn');
  els.posterCityTrigger = document.getElementById('poster-city-trigger');
  els.posterCityName = document.getElementById('poster-city-name');
  els.posterGpsTrigger = document.getElementById('poster-gps-trigger');
  els.moodtimeMarkBtn = document.getElementById('moodtime-mark-btn');
  els.posterEmblemPrev = document.getElementById('poster-emblem-prev');
  els.posterEmblem = document.getElementById('poster-emblem');
  els.stageHeading = document.getElementById('stage-heading');
  els.stageIndex = document.getElementById('stage-index');
  els.stageLine1 = document.getElementById('stage-line-1');
  els.stageLine2 = document.getElementById('stage-line-2');
  els.posterHexBtn = document.getElementById('poster-hex-btn');
  els.stageHex = document.getElementById('stage-hex');
  els.stageContrastText = document.getElementById('stage-contrast-text');
  els.posterTemp = document.getElementById('poster-temp');
  els.posterCondition = document.getElementById('poster-condition');
  els.metric1Label = document.getElementById('metric-1-label');
  els.metric1Value = document.getElementById('metric-1-value');
  els.metric2Label = document.getElementById('metric-2-label');
  els.metric2Value = document.getElementById('metric-2-value');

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
  els.editorialBrief = document.getElementById('editorial-brief');
  els.dailyQuoteText = document.getElementById('moodtime-quote-text');
  els.dailyQuoteAuthor = document.getElementById('moodtime-quote-author');
  els.stagesSwitcherHint = document.getElementById('stages-switcher-hint');
  els.stageSwitcherRow = document.getElementById('stage-switcher-row');
  els.motionToggleBtn = document.getElementById('motion-toggle-btn');
  els.motionToggleLabel = document.getElementById('motion-toggle-label');

  els.hourlyMeta = document.getElementById('hourly-meta');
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

  els.statusBanner.removeAttribute('data-closing');
  els.statusBanner.hidden = false;
  els.statusBanner.dataset.tone = banner.tone || 'info';
  els.statusBannerMsg.textContent = banner.message;
  els.statusBannerActions.replaceChildren();

  for (const act of banner.actions || []) {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'glass-pill';
    btn.textContent = act.label;
    btn.addEventListener('click', act.onClick);
    els.statusBannerActions.appendChild(btn);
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

function replayStageEntrance() {
  clearTimeout(state.stageEnterTimer);
  els.poster.classList.remove('is-stage-entering');
  requestAnimationFrame(() => {
    els.poster.classList.add('is-stage-entering');
    state.stageEnterTimer = setTimeout(() => {
      els.poster.classList.remove('is-stage-entering');
    }, 650);
  });
}

function transitionPosterStage(nextStageId, { immediate = false } = {}) {
  const prevStageId = state.activeStageId;
  clearTimeout(state.stageTransitionTimer);

  if (immediate) {
    els.posterBgPrev.classList.remove('is-exiting');
    els.posterBgPrev.replaceChildren();
    els.posterEmblemPrev.classList.remove('is-exiting');
    els.posterEmblemPrev.replaceChildren();
    els.posterBgCurr.removeAttribute('data-reveal');
    els.posterBgCurr.dataset.stage = nextStageId;
    els.posterBgCurr.innerHTML = renderStageAtmosphere(nextStageId, 'curr');
    els.posterEmblem.innerHTML = renderStageEmblem(nextStageId, 'curr');
    state.activeStageId = nextStageId;
    return;
  }

  // Outgoing stage buffer (only when switching between two distinct real stages)
  if (prevStageId && prevStageId !== nextStageId && STAGES[prevStageId]) {
    els.posterBgPrev.dataset.stage = prevStageId;
    els.posterBgPrev.innerHTML = renderStageAtmosphere(prevStageId, 'prev');
    els.posterBgPrev.classList.remove('is-exiting');
    void els.posterBgPrev.offsetWidth;
    els.posterBgPrev.classList.add('is-exiting');

    els.posterEmblemPrev.innerHTML = renderStageEmblem(prevStageId, 'prev');
    els.posterEmblemPrev.classList.remove('is-exiting');
    void els.posterEmblemPrev.offsetWidth;
    els.posterEmblemPrev.classList.add('is-exiting');
  } else {
    els.posterBgPrev.classList.remove('is-exiting');
    els.posterBgPrev.replaceChildren();
    els.posterEmblemPrev.classList.remove('is-exiting');
    els.posterEmblemPrev.replaceChildren();
  }

  // Incoming full-container stage canvas + reveal transition
  els.posterBgCurr.removeAttribute('data-reveal');
  els.posterBgCurr.dataset.stage = nextStageId;
  els.posterBgCurr.innerHTML = renderStageAtmosphere(nextStageId, 'curr');
  void els.posterBgCurr.offsetWidth;
  els.posterBgCurr.dataset.reveal = nextStageId;

  els.posterEmblem.innerHTML = renderStageEmblem(nextStageId, 'curr');
  state.activeStageId = nextStageId;
  replayStageEntrance();

  state.stageTransitionTimer = setTimeout(() => {
    els.posterBgPrev.classList.remove('is-exiting');
    els.posterBgPrev.replaceChildren();
    els.posterEmblemPrev.classList.remove('is-exiting');
    els.posterEmblemPrev.replaceChildren();
    els.posterBgCurr.removeAttribute('data-reveal');
  }, 860);
}

function getActiveStageId() {
  if (state.stageOverride && state.stageOverride !== 'live' && STAGES[state.stageOverride]) {
    return state.stageOverride;
  }
  if (!state.weather) return 'loading';
  const today = state.weather.daily?.[0];
  return resolveStage({
    weatherCode: state.weather.current.weatherCode,
    isDay: state.weather.current.isDay,
    localTimeIso: state.weather.current.timeIso,
    sunriseIso: today?.sunriseIso,
    sunsetIso: today?.sunsetIso,
    windSpeed: state.weather.current.windSpeed,
    windGusts: state.weather.current.windGusts,
  });
}

function renderAll({ immediate = false } = {}) {
  const loc = state.location;
  const weather = state.weather;
  const stageId = getActiveStageId();
  const isPreview = state.stageOverride !== 'live';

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

  // Update stage chips
  for (const btn of els.stageSwitcherRow.querySelectorAll('[data-stage-pick]')) {
    const active = btn.dataset.stagePick === state.stageOverride;
    btn.classList.toggle('is-active', active);
    btn.setAttribute('aria-pressed', String(active));
  }

  if (stageId === 'loading') {
    document.title = loc ? `${loc.name} · Moodtime · BRUSAN` : 'Moodtime · Estados del Tiempo · BRUSAN';
    return;
  }

  const stage = STAGES[stageId] || STAGES.amanecer;
  if (state.isLoading) {
    setPosterLoading(false, { instant: immediate });
  }

  // Poster Stage Identity
  const stageChanged = state.activeStageId !== stage.id;
  els.poster.dataset.stage = stage.id;
  els.poster.dataset.ink = stage.ink;
  els.poster.dataset.layout = stage.layout;
  els.poster.dataset.motion = state.motionPaused ? 'paused' : 'running';
  els.poster.setAttribute('aria-description', stage.ariaDesc);

  if (els.metaThemeColor) {
    els.metaThemeColor.setAttribute('content', stage.themeColor);
  }

  if (stageChanged) {
    transitionPosterStage(stage.id, { immediate });
  }

  els.stageIndex.textContent = `${stage.index} /`;
  els.stageLine1.textContent = stage.titleLine1;
  els.stageLine2.textContent = stage.titleLine2;
  els.stageHex.textContent = stage.hex;
  els.stageContrastText.textContent = stage.contrast;

  if (isPreview) {
    els.stagesSwitcherHint.textContent = `Vista previa: Etapa ${stage.index} (${stage.shortLabel})`;
    els.briefStageTag.textContent = `ETAPA ${stage.index} · VISTA PREVIA`;
  } else {
    els.stagesSwitcherHint.textContent = 'Sincronizado al clima real';
    els.briefStageTag.textContent = `ETAPA ${stage.index} · EN VIVO`;
  }

  if (!weather) {
    els.posterTemp.textContent = `--°${state.unit}`;
    els.posterCondition.textContent = 'Cargando datos…';
    document.title = loc ? `${loc.name} · Moodtime · BRUSAN` : 'Moodtime · Estados del Tiempo · BRUSAN';
    return;
  }

  const { current, daily, hourly, weekMin, weekMax, meta } = weather;
  const today = daily[0];
  const condLabel = describeWmoCode(current.weatherCode, current.isDay);
  const localClock = formatClockTime(current.timeIso);
  const heroTemp = formatTemp(current.temp, state.unit);

  els.posterTemp.textContent = heroTemp;
  els.posterCondition.textContent = `${condLabel} · ${localClock} h`;
  document.title = `${heroTemp} · ${loc.name} · Moodtime · BRUSAN`;

  // Poster bottom metrics adapted per weather stage
  const vis = formatVisibility(current.visibilityMeters);
  const windStr = `${Math.round(current.windSpeed ?? 0)} km/h`;
  const gustStr = `${Math.round(current.windGusts ?? current.windSpeed ?? 0)} km/h`;
  const humStr = `${Math.round(current.humidity ?? 0)}%`;
  const rainStr = `${Math.round(current.precipProbability ?? today?.precipProbMax ?? 0)}%`;
  const feelsStr = formatTemp(current.feelsLike, state.unit);

  if (stage.id === 'lluvia' || stage.id === 'tormenta') {
    els.metric1Label.textContent = 'Lluvia';
    els.metric1Value.textContent = rainStr;
    els.metric2Label.textContent = 'Viento';
    els.metric2Value.textContent = windStr;
  } else if (stage.id === 'nieve') {
    els.metric1Label.textContent = 'Precipitación';
    els.metric1Value.textContent = rainStr;
    els.metric2Label.textContent = 'Térmica';
    els.metric2Value.textContent = feelsStr;
  } else if (stage.id === 'viento') {
    els.metric1Label.textContent = 'Viento';
    els.metric1Value.textContent = windStr;
    els.metric2Label.textContent = 'Ráfagas';
    els.metric2Value.textContent = gustStr;
  } else if (stage.id === 'despejado') {
    els.metric1Label.textContent = 'Humedad';
    els.metric1Value.textContent = humStr;
    els.metric2Label.textContent = 'Visibilidad';
    els.metric2Value.textContent = vis.label;
  } else if (stage.id === 'niebla') {
    els.metric1Label.textContent = 'Visibilidad';
    els.metric1Value.textContent = vis.detail;
    els.metric2Label.textContent = 'Humedad';
    els.metric2Value.textContent = humStr;
  } else {
    els.metric1Label.textContent = 'Viento';
    els.metric1Value.textContent = windStr;
    els.metric2Label.textContent = 'Humedad';
    els.metric2Value.textContent = humStr;
  }

  // Editorial Brief
  els.briefUpdated.textContent = `Hora local ${localClock} (${meta.timezoneAbbreviation || 'auto'})`;
  els.editorialBrief.textContent = buildEditorialBrief(current, today, state.unit);

  // 24h Hourly Timeline
  els.hourlyMeta.textContent = `Próximas ${hourly.length}h`;
  renderHourly(hourly);

  // 7-Day Forecast
  renderDaily(daily, weekMin, weekMax);

  // Atmosphere Grid
  els.atmosphereCoords.textContent = `${loc.lat.toFixed(2)}°, ${loc.lon.toFixed(2)}°`;
  els.atmoFeels.textContent = formatTemp(current.feelsLike, state.unit);
  els.atmoFeelsDetail.textContent = today
    ? `Mín ${formatTemp(today.tempMin, state.unit)} · Máx ${formatTemp(today.tempMax, state.unit)}`
    : condLabel;

  els.atmoWind.textContent = `${windStr} ${formatWindDir(current.windDirection)}`;
  els.atmoWindDetail.textContent = `Ráfagas hasta ${Math.round(current.windGusts ?? current.windSpeed ?? 0)} km/h`;

  els.atmoHumidity.textContent = humStr;
  els.atmoHumidityDetail.textContent = `Nubosidad ${Math.round(current.cloudCover ?? 0)}% · Lluvia ${rainStr}`;

  const uvInfo = formatUvLevel(current.uvIndex);
  els.atmoUv.textContent = `${uvInfo.value} · ${uvInfo.label}`;
  els.atmoUvDetail.textContent = today?.uvMax != null ? `Pico diario UV ${Math.round(today.uvMax)}` : 'Sin pico diario';

  els.atmoVisibility.textContent = vis.label;
  els.atmoVisibilityDetail.textContent = `Alcance ${vis.detail}`;

  const rise = today ? formatClockTime(today.sunriseIso) : '--:--';
  const set = today ? formatClockTime(today.sunsetIso) : '--:--';
  els.atmoSun.textContent = `${rise} / ${set}`;
  els.atmoPressureDetail.textContent = `Presión ${Math.round(current.pressure ?? 0)} hPa`;

  state.hasRenderedOnce = true;
}

function initHourlyScrollHints() {
  if (!els.hourlyList || typeof IntersectionObserver === 'undefined') return;
  if (typeof CSS !== 'undefined' && CSS.supports('animation-timeline', 'scroll(self inline)')) return;

  if (state.hourlyHintsObserver) {
    state.hourlyHintsObserver.disconnect();
    state.hourlyHintsObserver = null;
  }

  const first = els.hourlyList.firstElementChild;
  const last = els.hourlyList.lastElementChild;
  if (!first || !last || first === last) {
    els.hourlyList.classList.remove('more-start', 'more-end');
    return;
  }

  state.hourlyHintsObserver = new IntersectionObserver(
    (entries) => {
      for (const { target, intersectionRatio } of entries) {
        els.hourlyList.classList.toggle(target === first ? 'more-start' : 'more-end', intersectionRatio < 1);
      }
    },
    { root: els.hourlyList, threshold: 1, rootMargin: '1px' },
  );

  state.hourlyHintsObserver.observe(first);
  state.hourlyHintsObserver.observe(last);
}

function renderHourly(hourly) {
  const frag = document.createDocumentFragment();
  for (const item of hourly) {
    const li = document.createElement('li');
    li.className = item.isNow ? 'hourly-item is-now' : 'hourly-item';

    const timeEl = document.createElement('span');
    timeEl.className = 'hourly-time';
    timeEl.textContent = item.hourLabel;

    const iconWrap = document.createElement('span');
    iconWrap.innerHTML = renderMiniIcon(item.weatherCode, item.isDay);

    const tempEl = document.createElement('strong');
    tempEl.className = 'hourly-temp';
    tempEl.textContent = `${convertTemp(item.temp, state.unit)}°`;

    const rainEl = document.createElement('span');
    rainEl.className = 'hourly-rain';
    rainEl.textContent = item.precipProb >= 15 ? `${item.precipProb}%` : '';

    li.append(timeEl, iconWrap, tempEl, rainEl);
    frag.appendChild(li);
  }
  els.hourlyList.replaceChildren(frag);
  initHourlyScrollHints();
}

function renderDaily(daily, weekMin, weekMax) {
  const frag = document.createDocumentFragment();
  const span = Math.max(1, (weekMax ?? 30) - (weekMin ?? 0));

  for (const day of daily) {
    const li = document.createElement('li');
    li.className = 'daily-row scroll-reveal';

    const dayCol = document.createElement('div');
    dayCol.className = 'daily-day';
    const dayStrong = document.createElement('strong');
    dayStrong.textContent = day.dayLabel;
    const daySpan = document.createElement('span');
    daySpan.textContent = day.dateLabel;
    dayCol.append(dayStrong, daySpan);

    const iconWrap = document.createElement('span');
    iconWrap.innerHTML = renderMiniIcon(day.weatherCode, 1);

    const condEl = document.createElement('span');
    condEl.className = 'daily-cond';
    const condText = describeWmoCode(day.weatherCode, 1);
    condEl.textContent = day.precipProbMax >= 25 ? `${condText} · ${day.precipProbMax}%` : condText;

    const rangeGroup = document.createElement('div');
    rangeGroup.className = 'daily-range-group';

    const minEl = document.createElement('span');
    minEl.className = 'daily-min';
    minEl.textContent = `${convertTemp(day.tempMin, state.unit)}°`;

    const track = document.createElement('div');
    track.className = 'daily-bar-track';
    track.setAttribute('aria-hidden', 'true');

    const fill = document.createElement('span');
    fill.className = 'daily-bar-fill';
    const startPct = Math.max(0, Math.min(100, (((day.tempMin ?? weekMin) - weekMin) / span) * 100));
    const widthPct = Math.max(8, Math.min(100 - startPct, (((day.tempMax ?? weekMax) - (day.tempMin ?? weekMin)) / span) * 100));
    fill.style.setProperty('--bar-start', `${startPct.toFixed(1)}%`);
    fill.style.setProperty('--bar-width', `${widthPct.toFixed(1)}%`);
    track.appendChild(fill);

    const maxEl = document.createElement('strong');
    maxEl.className = 'daily-max';
    maxEl.textContent = `${convertTemp(day.tempMax, state.unit)}°`;

    rangeGroup.append(minEl, track, maxEl);
    li.append(dayCol, iconWrap, condEl, rangeGroup);
    frag.appendChild(li);
  }
  els.dailyList.replaceChildren(frag);
  observeScrollReveals(els.dailyList);
}

function applyResolvedWeather(
  loc,
  weather,
  { announce = false, clearBannerOnOk = false, immediate = false, skipCacheWrite = false } = {},
) {
  state.location = loc;
  state.weather = weather;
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
  announceAlert(`Error al consultar el clima de ${labelPlace}`);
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
  renderAll();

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
    els.citySearchStatus.textContent = '';
    els.cityResultsWrap.hidden = false;

    if (results.length === 0) {
      const emptyLi = document.createElement('li');
      emptyLi.className = 'city-empty-note';
      emptyLi.textContent = `Sin coincidencias para "${trimmed}".`;
      els.cityResultsList.replaceChildren(emptyLi);
      return;
    }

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
  const targets = [els.posterTemp, ...document.querySelectorAll('.atmo-value')].filter(Boolean);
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

  const desktopSwitcherMedia = window.matchMedia('(min-width: 960px)');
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

  els.unitToggleBtn.addEventListener('click', () => {
    state.unit = state.unit === 'C' ? 'F' : 'C';
    saveUnit(state.unit);
    renderAll();
    triggerTempUpdatePop();
    announcePolite(`Unidad cambiada a grados ${state.unit === 'C' ? 'Celsius' : 'Fahrenheit'}`);
  });

  if (els.moodtimeMarkBtn) {
    els.moodtimeMarkBtn.addEventListener('click', () => {
      if (state.stageOverride !== 'live') {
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

  if (els.motionToggleBtn) {
    els.motionToggleBtn.addEventListener('click', () => {
      state.motionPaused = !state.motionPaused;
      els.poster.dataset.motion = state.motionPaused ? 'paused' : 'running';
      els.motionToggleBtn.dataset.paused = String(state.motionPaused);
      els.motionToggleLabel.textContent = state.motionPaused ? 'Animar' : 'Pausar';
      els.motionToggleBtn.setAttribute(
        'aria-label',
        state.motionPaused ? 'Reanudar animaciones de la placa' : 'Pausar animaciones de la placa',
      );
      if (state.motionPaused) {
        els.poster.style.setProperty('--poster-px', '0');
        els.poster.style.setProperty('--poster-py', '0');
      }
      announcePolite(state.motionPaused ? 'Animaciones de la placa pausadas' : 'Animaciones de la placa activadas');
    });
  }

  let hexResetTimer = null;
  els.posterHexBtn.addEventListener('click', async () => {
    const active = STAGES[getActiveStageId()];
    const hex = active?.hex || els.stageHex.textContent;
    try {
      await navigator.clipboard.writeText(hex);
      clearTimeout(hexResetTimer);
      els.stageHex.textContent = `Copiado ${hex}`;
      els.posterHexBtn.classList.add('is-copied');
      announcePolite(`Color ${hex} copiado al portapapeles`);
      hexResetTimer = setTimeout(() => {
        els.posterHexBtn.classList.remove('is-copied');
        const current = STAGES[getActiveStageId()];
        if (current) els.stageHex.textContent = current.hex;
      }, 1500);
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
    state.scrollObserver.observe(el);
  }
}

function registerServiceWorker() {
  if (!('serviceWorker' in navigator)) return;
  const swUrl = new URL('../sw.js', import.meta.url);
  const scopeUrl = new URL('../', import.meta.url);
  window.addEventListener('load', () => {
    navigator.serviceWorker
      .register(swUrl.href, { scope: scopeUrl.pathname })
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
  bindEvents();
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
