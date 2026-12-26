/**
 * Moodtime — 10 Complete Atmospheric Weather Stages, WMO + wind + solar mapping,
 * formatting utilities, full-container atmospheric scenes, and geometric SVG emblems.
 * Palette: BRUSAN · Arena & Silicio v1.2
 */

export const STAGES_ORDER = [
  'amanecer',
  'despejado',
  'parcial',
  'cubierto',
  'niebla',
  'lluvia',
  'tormenta',
  'nieve',
  'viento',
  'noche',
];

export const STAGES = {
  amanecer: {
    id: 'amanecer',
    index: '01',
    titleLine1: 'AMANECER',
    titleLine2: 'SERENO',
    shortLabel: 'Amanecer',
    hex: '#24201B',
    themeColor: '#161411',
    contrast: '7.7:1',
    ink: 'light',
    layout: 'centered',
    ariaDesc: 'Etapa 01: Amanecer sereno con sol naciente y bruma baja',
  },
  despejado: {
    id: 'despejado',
    index: '02',
    titleLine1: 'DÍA',
    titleLine2: 'DESPEJADO',
    shortLabel: 'Despejado',
    hex: '#D4A359',
    themeColor: '#D4A359',
    contrast: '14.9:1',
    ink: 'dark',
    layout: 'centered',
    ariaDesc: 'Etapa 02: Día despejado y soleado con alta luminosidad',
  },
  parcial: {
    id: 'parcial',
    index: '03',
    titleLine1: 'NUBES',
    titleLine2: 'DISPERSAS',
    shortLabel: 'Parcial',
    hex: '#2589BD',
    themeColor: '#1B5C7F',
    contrast: '7.7:1',
    ink: 'light',
    layout: 'centered',
    ariaDesc: 'Etapa 03: Nubes dispersas con intervalos de sol',
  },
  cubierto: {
    id: 'cubierto',
    index: '04',
    titleLine1: 'CIELO',
    titleLine2: 'CUBIERTO',
    shortLabel: 'Cubierto',
    hex: '#1E1B17',
    themeColor: '#1A1918',
    contrast: '14.9:1',
    ink: 'light',
    layout: 'centered',
    ariaDesc: 'Etapa 04: Cielo cubierto de nubosidad cerrada',
  },
  niebla: {
    id: 'niebla',
    index: '05',
    titleLine1: 'NIEBLA',
    titleLine2: 'DENSA',
    shortLabel: 'Niebla',
    hex: '#24201B',
    themeColor: '#24201B',
    contrast: '13.9:1',
    ink: 'light',
    layout: 'centered',
    ariaDesc: 'Etapa 05: Niebla densa y visibilidad reducida',
  },
  lluvia: {
    id: 'lluvia',
    index: '06',
    titleLine1: 'LLUVIA',
    titleLine2: 'CONSTANTE',
    shortLabel: 'Lluvia',
    hex: '#2589BD',
    themeColor: '#1B668E',
    contrast: '4.9:1',
    ink: 'light',
    layout: 'split',
    ariaDesc: 'Etapa 06: Lluvia constante con frente húmedo activo',
  },
  tormenta: {
    id: 'tormenta',
    index: '07',
    titleLine1: 'TORMENTA',
    titleLine2: 'ELÉCTRICA',
    shortLabel: 'Tormenta',
    hex: '#121110',
    themeColor: '#0F2736',
    contrast: '12.4:1',
    ink: 'light',
    layout: 'split',
    ariaDesc: 'Etapa 07: Tormenta eléctrica con descargas y lluvia intensa',
  },
  nieve: {
    id: 'nieve',
    index: '08',
    titleLine1: 'NEVADA',
    titleLine2: 'INTENSA',
    shortLabel: 'Nevada',
    hex: '#F4F1EA',
    themeColor: '#2F3A44',
    contrast: '10.2:1',
    ink: 'light',
    layout: 'split',
    ariaDesc: 'Etapa 08: Nevada intensa con cristalización fría',
  },
  viento: {
    id: 'viento',
    index: '09',
    titleLine1: 'VIENTO',
    titleLine2: 'FUERTE',
    shortLabel: 'Viento',
    hex: '#24201B',
    themeColor: '#173D52',
    contrast: '8.4:1',
    ink: 'light',
    layout: 'split',
    ariaDesc: 'Etapa 09: Viento fuerte con ráfagas sostenidas',
  },
  noche: {
    id: 'noche',
    index: '10',
    titleLine1: 'NOCHE',
    titleLine2: 'DESPEJADA',
    shortLabel: 'Noche',
    hex: '#121110',
    themeColor: '#121110',
    contrast: '16.4:1',
    ink: 'light',
    layout: 'centered',
    ariaDesc: 'Etapa 10: Noche despejada bajo cielo estrellado',
  },
};

const THUNDER_CODES = new Set([95, 96, 99]);
const SNOW_CODES = new Set([71, 73, 75, 77, 85, 86]);
const RAIN_CODES = new Set([51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82]);
const FOG_CODES = new Set([45, 48]);

/**
 * Parse wall-clock minutes ("HH:MM") from an ISO-like string without TZ drift.
 */
export function parseMinutes(isoString) {
  if (typeof isoString !== 'string') return null;
  const match = isoString.match(/T(\d{2}):(\d{2})/);
  if (!match) return null;
  const hours = Number(match[1]);
  const mins = Number(match[2]);
  if (!Number.isFinite(hours) || !Number.isFinite(mins)) return null;
  return hours * 60 + mins;
}

/**
 * Resolve one of the 10 canonical Moodtime stages from live weather + wind + solar state.
 */
export function resolveStage({
  weatherCode,
  isDay,
  localTimeIso,
  sunriseIso,
  sunsetIso,
  windSpeed = 0,
  windGusts = 0,
}) {
  const code = Number(weatherCode);

  if (THUNDER_CODES.has(code)) return 'tormenta';
  if (SNOW_CODES.has(code)) return 'nieve';
  if (RAIN_CODES.has(code)) return 'lluvia';
  if (FOG_CODES.has(code)) return 'niebla';

  if (Number(windSpeed) >= 38 || Number(windGusts) >= 55) {
    return 'viento';
  }

  if (code === 3) {
    return 'cubierto';
  }

  const nowMin = parseMinutes(localTimeIso);
  const riseMin = parseMinutes(sunriseIso);
  const setMin = parseMinutes(sunsetIso);

  if (Number(isDay) === 0) {
    if (nowMin !== null && riseMin !== null && nowMin >= riseMin - 45 && nowMin < riseMin) {
      return 'amanecer';
    }
    return 'noche';
  }

  if (nowMin !== null && riseMin !== null && nowMin >= riseMin && nowMin <= riseMin + 105) {
    return 'amanecer';
  }

  if (code === 0) {
    return 'despejado';
  }

  if (code === 1 && nowMin !== null && setMin !== null && nowMin >= setMin - 150) {
    return 'despejado';
  }

  if (code === 1 || code === 2) {
    return 'parcial';
  }

  return 'cubierto';
}

/**
 * Resolve the atmospheric stage for a full forecast day without day/night/dawn drift.
 */
export function resolveDayStage(day) {
  if (!day) return 'cubierto';
  return resolveStage({
    weatherCode: day.weatherCode,
    isDay: 1,
    windSpeed: day.windMax ?? 0,
    windGusts: Number(day.windGustsMax) >= 65 ? day.windGustsMax : 0,
  });
}

const WMO_LABELS = {
  0: { day: 'Despejado', night: 'Noche despejada' },
  1: { day: 'Mayormente despejado', night: 'Mayormente despejado' },
  2: { day: 'Parcialmente nublado', night: 'Algo nublado' },
  3: { day: 'Cubierto', night: 'Cubierto' },
  45: { day: 'Niebla', night: 'Niebla' },
  48: { day: 'Niebla con escarcha', night: 'Niebla con escarcha' },
  51: { day: 'Llovizna leve', night: 'Llovizna leve' },
  53: { day: 'Llovizna moderada', night: 'Llovizna moderada' },
  55: { day: 'Llovizna intensa', night: 'Llovizna intensa' },
  56: { day: 'Llovizna helada', night: 'Llovizna helada' },
  57: { day: 'Llovizna helada densa', night: 'Llovizna helada densa' },
  61: { day: 'Lluvia leve', night: 'Lluvia leve' },
  63: { day: 'Lluvia moderada', night: 'Lluvia moderada' },
  65: { day: 'Lluvia intensa', night: 'Lluvia intensa' },
  66: { day: 'Lluvia helada', night: 'Lluvia helada' },
  67: { day: 'Lluvia helada intensa', night: 'Lluvia helada intensa' },
  71: { day: 'Nieve leve', night: 'Nieve leve' },
  73: { day: 'Nieve moderada', night: 'Nieve moderada' },
  75: { day: 'Nieve intensa', night: 'Nieve intensa' },
  77: { day: 'Granizo fino', night: 'Granizo fino' },
  80: { day: 'Chaparrones leves', night: 'Chaparrones leves' },
  81: { day: 'Chaparrones moderados', night: 'Chaparrones moderados' },
  82: { day: 'Chaparrones intensos', night: 'Chaparrones intensos' },
  85: { day: 'Nevadas aisladas', night: 'Nevadas aisladas' },
  86: { day: 'Nevadas fuertes', night: 'Nevadas fuertes' },
  95: { day: 'Tormenta eléctrica', night: 'Tormenta eléctrica' },
  96: { day: 'Tormenta con granizo', night: 'Tormenta con granizo' },
  99: { day: 'Tormenta fuerte con granizo', night: 'Tormenta fuerte con granizo' },
};

export function describeWmoCode(code, isDay = 1) {
  const entry = WMO_LABELS[Number(code)];
  if (!entry) return 'Condición variable';
  return Number(isDay) === 0 ? entry.night : entry.day;
}

export function convertTemp(celsius, unit = 'C') {
  const value = Number(celsius);
  if (!Number.isFinite(value)) return null;
  if (unit === 'F') {
    return Math.round((value * 9) / 5 + 32);
  }
  return Math.round(value);
}

export function formatTemp(celsius, unit = 'C') {
  const val = convertTemp(celsius, unit);
  if (val === null) return `--°${unit}`;
  return `${val}°${unit}`;
}

export function formatWindDir(deg) {
  const val = Number(deg);
  if (!Number.isFinite(val)) return '—';
  const dirs = ['N', 'NE', 'E', 'SE', 'S', 'SO', 'O', 'NO'];
  const idx = Math.round(((val % 360) + 360) % 360 / 45) % 8;
  return dirs[idx];
}

export function formatVisibility(meters) {
  const val = Number(meters);
  if (!Number.isFinite(val)) return { label: '—', detail: 'Sin dato' };
  const km = val / 1000;
  if (km >= 10) return { label: 'Alta', detail: `${Math.round(km)} km` };
  if (km >= 4) return { label: 'Media', detail: `${km.toFixed(1)} km` };
  return { label: 'Baja', detail: `${km.toFixed(1)} km` };
}

export function formatUvLevel(uv) {
  const val = Number(uv);
  if (!Number.isFinite(val)) return { value: '—', label: 'Sin dato' };
  const rounded = Math.round(val);
  if (rounded <= 2) return { value: `${rounded}`, label: 'Bajo' };
  if (rounded <= 5) return { value: `${rounded}`, label: 'Moderado' };
  if (rounded <= 7) return { value: `${rounded}`, label: 'Alto' };
  if (rounded <= 10) return { value: `${rounded}`, label: 'Muy alto' };
  return { value: `${rounded}`, label: 'Extremo' };
}

export function formatClockTime(isoString) {
  if (typeof isoString !== 'string') return '--:--';
  const match = isoString.match(/T(\d{2}:\d{2})/);
  return match ? match[1] : '--:--';
}

export function buildEditorialBrief(current, dailyToday, unit = 'C') {
  const cond = describeWmoCode(current.weatherCode, current.isDay).toLowerCase();
  const feels = formatTemp(current.feelsLike, unit);
  const wind = Math.round(current.windSpeed ?? 0);
  const dir = formatWindDir(current.windDirection);
  const maxT = dailyToday ? formatTemp(dailyToday.tempMax, unit) : null;
  const minT = dailyToday ? formatTemp(dailyToday.tempMin, unit) : null;
  const rainProb = current.precipProbability ?? dailyToday?.precipProbMax ?? 0;

  const parts = [`Ahora ${cond} con térmica de ${feels} y viento ${dir} a ${wind} km/h.`];
  if (maxT && minT) {
    parts.push(`Amplitud térmica de ${minT} a ${maxT}`);
    if (rainProb >= 35) {
      parts[1] += `, con ${rainProb}% de probabilidad de precipitaciones.`;
    } else {
      parts[1] += ', sin lluvias significativas previstas.';
    }
  }
  return parts.join(' ');
}

export function buildDayEditorialBrief(day, unit = 'C') {
  if (!day) return 'Consultando proyección del día…';
  const rawLabel = (day.fullDayLabel || day.dayLabel || '').trim();
  const lowerLabel = rawLabel.toLowerCase();
  let dayPhrase = 'para la jornada';
  if (lowerLabel === 'hoy' || lowerLabel === 'mañana') {
    dayPhrase = `para ${lowerLabel}`;
  } else if (lowerLabel && lowerLabel !== '—') {
    dayPhrase = `para el ${lowerLabel}`;
  }

  const cond = describeWmoCode(day.weatherCode, 1).toLowerCase();
  const minT = formatTemp(day.tempMin, unit);
  const maxT = formatTemp(day.tempMax, unit);
  const firstSentence = `${dayPhrase.charAt(0).toUpperCase()}${dayPhrase.slice(1)} se espera ${cond}, con mínima de ${minT} y máxima de ${maxT}.`;

  const rainProbNum = Number(day.precipProbMax);
  const rainProb = Number.isFinite(rainProbNum) ? Math.round(rainProbNum) : 0;
  const precipSumNum = Number(day.precipSum);
  const hasPrecipSum = Number.isFinite(precipSumNum) && precipSumNum >= 0.2;

  let rainClause;
  if (rainProb >= 35) {
    rainClause = hasPrecipSum
      ? `${rainProb}% de probabilidad de precipitaciones (${precipSumNum.toFixed(1)} mm)`
      : `${rainProb}% de probabilidad de precipitaciones`;
  } else {
    rainClause = 'Sin lluvias significativas previstas';
  }

  const windNum = Number(day.windMax);
  const hasWind = Number.isFinite(windNum);
  const dir = formatWindDir(day.windDirection);
  const windClause = hasWind
    ? (dir !== '—' ? `viento ${dir} hasta ${Math.round(windNum)} km/h` : `viento hasta ${Math.round(windNum)} km/h`)
    : null;

  const secondSentence = windClause
    ? `${rainClause} y ${windClause}.`
    : `${rainClause}.`;

  return `${firstSentence} ${secondSentence}`;
}

/**
 * Full-container atmospheric SVG canvas covering 100% of `.mood-poster`
 * (viewBox 420x720, slice-fitted). Uses `slot` suffix so prev & curr layers
 * never collide on gradient/filter IDs during transitions.
 */
export function renderStageAtmosphere(stageId, slot = 'curr') {
  const s = slot;
  switch (stageId) {
    case 'amanecer':
      return `
        <svg class="atmo-canvas atmo-canvas--amanecer" viewBox="0 0 420 720" preserveAspectRatio="xMidYMid slice" fill="none" aria-hidden="true">
          <defs>
            <radialGradient id="atmoDawnRise-${s}" cx="50%" cy="86%" r="72%">
              <stop offset="0%" stop-color="#D4A359" stop-opacity="0.46"/>
              <stop offset="48%" stop-color="#8A6B3E" stop-opacity="0.22"/>
              <stop offset="100%" stop-color="#161411" stop-opacity="0"/>
            </radialGradient>
            <linearGradient id="atmoDawnRay-${s}" x1="0%" y1="0%" x2="0%" y2="100%">
              <stop offset="0%" stop-color="#E7BE7D" stop-opacity="0"/>
              <stop offset="42%" stop-color="#E7BE7D" stop-opacity="0.16"/>
              <stop offset="100%" stop-color="#D4A359" stop-opacity="0"/>
            </linearGradient>
            <linearGradient id="atmoDawnMist-${s}" x1="0%" y1="0%" x2="100%" y2="0%">
              <stop offset="0%" stop-color="#F4F1EA" stop-opacity="0"/>
              <stop offset="50%" stop-color="#F4F1EA" stop-opacity="0.16"/>
              <stop offset="100%" stop-color="#F4F1EA" stop-opacity="0"/>
            </linearGradient>
          </defs>
          <rect class="atmo-dawn-bloom" x="0" y="160" width="420" height="560" fill="url(#atmoDawnRise-${s})"/>
          <g class="atmo-dawn-shafts">
            <polygon class="atmo-shaft atmo-shaft--1" points="160,-20 260,-20 350,740 80,740" fill="url(#atmoDawnRay-${s})"/>
            <polygon class="atmo-shaft atmo-shaft--2" points="60,-20 140,-20 210,740 -30,740" fill="url(#atmoDawnRay-${s})" opacity="0.65"/>
            <polygon class="atmo-shaft atmo-shaft--3" points="280,-20 360,-20 450,740 240,740" fill="url(#atmoDawnRay-${s})" opacity="0.55"/>
          </g>
          <rect class="atmo-ribbon atmo-ribbon--a" x="-60" y="218" width="540" height="24" fill="url(#atmoDawnMist-${s})"/>
          <rect class="atmo-ribbon atmo-ribbon--b" x="-80" y="266" width="580" height="14" fill="url(#atmoDawnMist-${s})" opacity="0.72"/>
          <rect class="atmo-ribbon atmo-ribbon--c" x="-50" y="510" width="520" height="32" fill="url(#atmoDawnMist-${s})" opacity="0.52"/>
          <line class="atmo-scanline" x1="0" y1="232" x2="420" y2="232" stroke="rgba(212,163,89,0.22)" stroke-width="1"/>
        </svg>
      `;

    case 'despejado':
      return `
        <svg class="atmo-canvas atmo-canvas--despejado" viewBox="0 0 420 720" preserveAspectRatio="xMidYMid slice" fill="none" aria-hidden="true">
          <defs>
            <radialGradient id="atmoSunBloom-${s}" cx="50%" cy="28%" r="65%">
              <stop offset="0%" stop-color="#FFFDF8" stop-opacity="0.44"/>
              <stop offset="52%" stop-color="#F4F1EA" stop-opacity="0.14"/>
              <stop offset="100%" stop-color="#D4A359" stop-opacity="0"/>
            </radialGradient>
            <linearGradient id="atmoGoldSweep-${s}" x1="0%" y1="0%" x2="100%" y2="100%">
              <stop offset="0%" stop-color="#FFFFFF" stop-opacity="0"/>
              <stop offset="50%" stop-color="#FFFFFF" stop-opacity="0.28"/>
              <stop offset="100%" stop-color="#FFFFFF" stop-opacity="0"/>
            </linearGradient>
          </defs>
          <rect class="atmo-sun-bloom" x="0" y="0" width="420" height="720" fill="url(#atmoSunBloom-${s})"/>
          <g class="atmo-solar-dial" stroke="#121110" fill="none">
            <circle class="atmo-dial-ring atmo-dial-ring--1" cx="210" cy="204" r="138" stroke-opacity="0.11" stroke-width="1" stroke-dasharray="4 10"/>
            <circle class="atmo-dial-ring atmo-dial-ring--2" cx="210" cy="204" r="224" stroke-opacity="0.09" stroke-width="1"/>
            <circle class="atmo-dial-ring atmo-dial-ring--3" cx="210" cy="204" r="326" stroke-opacity="0.07" stroke-width="1" stroke-dasharray="2 12"/>
          </g>
          <polygon class="atmo-gold-sweep" points="-80,0 130,0 380,720 170,720" fill="url(#atmoGoldSweep-${s})"/>
        </svg>
      `;

    case 'parcial':
      return `
        <svg class="atmo-canvas atmo-canvas--parcial" viewBox="0 0 420 720" preserveAspectRatio="xMidYMid slice" fill="none" aria-hidden="true">
          <defs>
            <radialGradient id="atmoCieloSun-${s}" cx="70%" cy="22%" r="60%">
              <stop offset="0%" stop-color="#E7BE7D" stop-opacity="0.34"/>
              <stop offset="55%" stop-color="#D4A359" stop-opacity="0.10"/>
              <stop offset="100%" stop-color="#1B5C7F" stop-opacity="0"/>
            </radialGradient>
            <linearGradient id="atmoCirrus-${s}" x1="0%" y1="0%" x2="100%" y2="0%">
              <stop offset="0%" stop-color="#58C2F5" stop-opacity="0"/>
              <stop offset="50%" stop-color="#58C2F5" stop-opacity="0.22"/>
              <stop offset="100%" stop-color="#F4F1EA" stop-opacity="0"/>
            </linearGradient>
          </defs>
          <rect class="atmo-sun-bloom" x="0" y="0" width="420" height="720" fill="url(#atmoCieloSun-${s})"/>
          <g class="atmo-cirrus-group">
            <rect class="atmo-ribbon atmo-ribbon--a" x="-70" y="138" width="560" height="22" fill="url(#atmoCirrus-${s})"/>
            <rect class="atmo-ribbon atmo-ribbon--b" x="-90" y="256" width="600" height="32" fill="url(#atmoCirrus-${s})" opacity="0.8"/>
            <rect class="atmo-ribbon atmo-ribbon--c" x="-60" y="484" width="540" height="18" fill="url(#atmoCirrus-${s})" opacity="0.55"/>
          </g>
        </svg>
      `;

    case 'cubierto':
      return `
        <svg class="atmo-canvas atmo-canvas--cubierto" viewBox="0 0 420 720" preserveAspectRatio="xMidYMid slice" fill="none" aria-hidden="true">
          <defs>
            <linearGradient id="atmoOvercastDeck-${s}" x1="0%" y1="0%" x2="100%" y2="0%">
              <stop offset="0%" stop-color="#F4F1EA" stop-opacity="0.02"/>
              <stop offset="50%" stop-color="#F4F1EA" stop-opacity="0.14"/>
              <stop offset="100%" stop-color="#F4F1EA" stop-opacity="0.02"/>
            </linearGradient>
            <radialGradient id="atmoOvercastZenith-${s}" cx="50%" cy="18%" r="68%">
              <stop offset="0%" stop-color="#F4F1EA" stop-opacity="0.12"/>
              <stop offset="65%" stop-color="#24201B" stop-opacity="0.06"/>
              <stop offset="100%" stop-color="#121110" stop-opacity="0"/>
            </radialGradient>
          </defs>
          <rect x="0" y="0" width="420" height="720" fill="url(#atmoOvercastZenith-${s})"/>
          <rect class="atmo-ribbon atmo-ribbon--a" x="-90" y="42" width="600" height="84" fill="url(#atmoOvercastDeck-${s})"/>
          <rect class="atmo-ribbon atmo-ribbon--b" x="-80" y="168" width="580" height="68" fill="url(#atmoOvercastDeck-${s})" opacity="0.82"/>
          <rect class="atmo-ribbon atmo-ribbon--c" x="-70" y="340" width="560" height="54" fill="url(#atmoOvercastDeck-${s})" opacity="0.52"/>
          <line x1="0" y1="250" x2="420" y2="250" stroke="rgba(244,241,234,0.08)" stroke-width="1"/>
        </svg>
      `;

    case 'niebla':
      return `
        <svg class="atmo-canvas atmo-canvas--niebla" viewBox="0 0 420 720" preserveAspectRatio="xMidYMid slice" fill="none" aria-hidden="true">
          <defs>
            <linearGradient id="atmoFogBand-${s}" x1="0%" y1="0%" x2="100%" y2="0%">
              <stop offset="0%" stop-color="#F4F1EA" stop-opacity="0"/>
              <stop offset="50%" stop-color="#F4F1EA" stop-opacity="0.18"/>
              <stop offset="100%" stop-color="#F4F1EA" stop-opacity="0"/>
            </linearGradient>
            <linearGradient id="atmoFogGold-${s}" x1="0%" y1="0%" x2="100%" y2="0%">
              <stop offset="0%" stop-color="#D4A359" stop-opacity="0"/>
              <stop offset="50%" stop-color="#D4A359" stop-opacity="0.48"/>
              <stop offset="100%" stop-color="#D4A359" stop-opacity="0"/>
            </linearGradient>
          </defs>
          <rect class="atmo-ribbon atmo-ribbon--a" x="-80" y="96" width="580" height="58" fill="url(#atmoFogBand-${s})"/>
          <rect class="atmo-ribbon atmo-ribbon--b" x="-90" y="218" width="600" height="44" fill="url(#atmoFogBand-${s})" opacity="0.88"/>
          <rect class="atmo-fog-laser" x="0" y="294" width="420" height="1.5" fill="url(#atmoFogGold-${s})"/>
          <rect class="atmo-ribbon atmo-ribbon--c" x="-70" y="420" width="560" height="64" fill="url(#atmoFogBand-${s})" opacity="0.72"/>
          <rect class="atmo-ribbon atmo-ribbon--a" x="-90" y="568" width="600" height="48" fill="url(#atmoFogBand-${s})" opacity="0.58"/>
        </svg>
      `;

    case 'lluvia':
      return `
        <svg class="atmo-canvas atmo-canvas--lluvia" viewBox="0 0 420 720" preserveAspectRatio="xMidYMid slice" fill="none" aria-hidden="true">
          <defs>
            <radialGradient id="atmoRainCore-${s}" cx="50%" cy="28%" r="64%">
              <stop offset="0%" stop-color="#58C2F5" stop-opacity="0.34"/>
              <stop offset="55%" stop-color="#2589BD" stop-opacity="0.14"/>
              <stop offset="100%" stop-color="#121110" stop-opacity="0"/>
            </radialGradient>
            <linearGradient id="atmoRainStreak-${s}" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stop-color="#58C2F5" stop-opacity="0"/>
              <stop offset="55%" stop-color="#58C2F5" stop-opacity="0.42"/>
              <stop offset="100%" stop-color="#F4F1EA" stop-opacity="0"/>
            </linearGradient>
          </defs>
          <rect x="0" y="0" width="420" height="720" fill="url(#atmoRainCore-${s})"/>
          <g class="atmo-pressure-rings" stroke="#58C2F5" fill="none">
            <circle class="atmo-ring atmo-ring--1" cx="210" cy="206" r="110" stroke-opacity="0.24" stroke-width="1"/>
            <circle class="atmo-ring atmo-ring--2" cx="210" cy="206" r="185" stroke-opacity="0.16" stroke-width="1" stroke-dasharray="6 10"/>
            <circle class="atmo-ring atmo-ring--3" cx="210" cy="206" r="275" stroke-opacity="0.10" stroke-width="1"/>
          </g>
          <g class="atmo-rain-layer atmo-rain-layer--near" stroke="url(#atmoRainStreak-${s})" stroke-width="1.35">
            <line x1="48" y1="-90" x2="18" y2="150"/>
            <line x1="138" y1="-40" x2="108" y2="210"/>
            <line x1="242" y1="-110" x2="212" y2="140"/>
            <line x1="348" y1="-60" x2="318" y2="190"/>
            <line x1="94" y1="260" x2="64" y2="520"/>
            <line x1="204" y1="310" x2="174" y2="580"/>
            <line x1="312" y1="240" x2="282" y2="500"/>
            <line x1="396" y1="330" x2="366" y2="610"/>
          </g>
          <g class="atmo-rain-layer atmo-rain-layer--far" stroke="#F4F1EA" stroke-opacity="0.18" stroke-width="1">
            <line x1="82" y1="-120" x2="56" y2="95"/>
            <line x1="186" y1="-70" x2="160" y2="155"/>
            <line x1="292" y1="-130" x2="266" y2="85"/>
            <line x1="382" y1="-40" x2="356" y2="175"/>
            <line x1="42" y1="320" x2="16" y2="540"/>
            <line x1="158" y1="380" x2="132" y2="610"/>
            <line x1="268" y1="340" x2="242" y2="560"/>
            <line x1="364" y1="420" x2="338" y2="650"/>
          </g>
        </svg>
      `;

    case 'tormenta':
      return `
        <svg class="atmo-canvas atmo-canvas--tormenta" viewBox="0 0 420 720" preserveAspectRatio="xMidYMid slice" fill="none" aria-hidden="true">
          <defs>
            <radialGradient id="atmoThunderGlow-${s}" cx="50%" cy="28%" r="60%">
              <stop offset="0%" stop-color="#D4A359" stop-opacity="0.32"/>
              <stop offset="45%" stop-color="#2589BD" stop-opacity="0.18"/>
              <stop offset="100%" stop-color="#121110" stop-opacity="0"/>
            </radialGradient>
            <linearGradient id="atmoThunderRain-${s}" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stop-color="#58C2F5" stop-opacity="0"/>
              <stop offset="50%" stop-color="#58C2F5" stop-opacity="0.5"/>
              <stop offset="100%" stop-color="#D4A359" stop-opacity="0"/>
            </linearGradient>
          </defs>
          <rect class="atmo-thunder-aura" x="0" y="0" width="420" height="720" fill="url(#atmoThunderGlow-${s})"/>
          <g class="atmo-pressure-rings" stroke="#D4A359" fill="none">
            <circle class="atmo-ring atmo-ring--1" cx="210" cy="206" r="120" stroke-opacity="0.22" stroke-width="1"/>
            <circle class="atmo-ring atmo-ring--2" cx="210" cy="206" r="215" stroke-opacity="0.14" stroke-width="1" stroke-dasharray="4 12"/>
          </g>
          <g class="atmo-rain-layer atmo-rain-layer--near" stroke="url(#atmoThunderRain-${s})" stroke-width="1.5">
            <line x1="36" y1="-90" x2="-4" y2="170"/>
            <line x1="124" y1="-50" x2="84" y2="220"/>
            <line x1="226" y1="-110" x2="186" y2="160"/>
            <line x1="334" y1="-70" x2="294" y2="200"/>
            <line x1="88" y1="260" x2="48" y2="540"/>
            <line x1="196" y1="300" x2="156" y2="590"/>
            <line x1="306" y1="240" x2="266" y2="520"/>
            <line x1="404" y1="310" x2="364" y2="600"/>
          </g>
        </svg>
      `;

    case 'nieve':
      return `
        <svg class="atmo-canvas atmo-canvas--nieve" viewBox="0 0 420 720" preserveAspectRatio="xMidYMid slice" fill="none" aria-hidden="true">
          <defs>
            <radialGradient id="atmoSnowGlow-${s}" cx="50%" cy="26%" r="64%">
              <stop offset="0%" stop-color="#F4F1EA" stop-opacity="0.22"/>
              <stop offset="55%" stop-color="#58C2F5" stop-opacity="0.10"/>
              <stop offset="100%" stop-color="#121110" stop-opacity="0"/>
            </radialGradient>
          </defs>
          <rect x="0" y="0" width="420" height="720" fill="url(#atmoSnowGlow-${s})"/>
          <g class="atmo-snow-layer atmo-snow-layer--near" fill="#F4F1EA">
            <circle cx="52" cy="40" r="2.6" opacity="0.65"/>
            <circle cx="146" cy="120" r="2.1" opacity="0.52"/>
            <circle cx="268" cy="60" r="2.8" opacity="0.7"/>
            <circle cx="364" cy="148" r="2.2" opacity="0.55"/>
            <circle cx="88" cy="290" r="2.5" opacity="0.62"/>
            <circle cx="320" cy="340" r="2.7" opacity="0.68"/>
            <circle cx="174" cy="450" r="2.2" opacity="0.48"/>
            <circle cx="62" cy="560" r="2.4" opacity="0.52"/>
            <circle cx="294" cy="590" r="2.6" opacity="0.58"/>
          </g>
          <g class="atmo-snow-layer atmo-snow-layer--far" fill="#58C2F5">
            <circle cx="96" cy="84" r="1.6" opacity="0.48"/>
            <circle cx="222" cy="176" r="1.5" opacity="0.42"/>
            <circle cx="342" cy="236" r="1.8" opacity="0.5"/>
            <circle cx="44" cy="410" r="1.6" opacity="0.44"/>
            <circle cx="242" cy="510" r="1.7" opacity="0.46"/>
            <circle cx="372" cy="470" r="1.5" opacity="0.4"/>
          </g>
        </svg>
      `;

    case 'viento':
      return `
        <svg class="atmo-canvas atmo-canvas--viento" viewBox="0 0 420 720" preserveAspectRatio="xMidYMid slice" fill="none" aria-hidden="true">
          <defs>
            <linearGradient id="atmoWindStreak-${s}" x1="0%" y1="0%" x2="100%" y2="0%">
              <stop offset="0%" stop-color="#58C2F5" stop-opacity="0"/>
              <stop offset="45%" stop-color="#58C2F5" stop-opacity="0.34"/>
              <stop offset="78%" stop-color="#D4A359" stop-opacity="0.28"/>
              <stop offset="100%" stop-color="#F4F1EA" stop-opacity="0"/>
            </linearGradient>
          </defs>
          <g class="atmo-wind-streams" stroke="url(#atmoWindStreak-${s})" stroke-linecap="round">
            <line class="atmo-wind-line atmo-wind-line--1" x1="-180" y1="112" x2="260" y2="104" stroke-width="1.5"/>
            <line class="atmo-wind-line atmo-wind-line--2" x1="-240" y1="214" x2="310" y2="202" stroke-width="2"/>
            <line class="atmo-wind-line atmo-wind-line--3" x1="-160" y1="316" x2="280" y2="306" stroke-width="1.2"/>
            <line class="atmo-wind-line atmo-wind-line--1" x1="-210" y1="454" x2="300" y2="442" stroke-width="1.6"/>
            <line class="atmo-wind-line atmo-wind-line--2" x1="-190" y1="578" x2="240" y2="568" stroke-width="1.2"/>
          </g>
        </svg>
      `;

    case 'noche':
    default:
      return `
        <svg class="atmo-canvas atmo-canvas--noche" viewBox="0 0 420 720" preserveAspectRatio="xMidYMid slice" fill="none" aria-hidden="true">
          <defs>
            <radialGradient id="atmoNightAurora-${s}" cx="52%" cy="22%" r="64%">
              <stop offset="0%" stop-color="#2589BD" stop-opacity="0.28"/>
              <stop offset="55%" stop-color="#193446" stop-opacity="0.14"/>
              <stop offset="100%" stop-color="#121110" stop-opacity="0"/>
            </radialGradient>
          </defs>
          <rect class="atmo-night-aurora" x="0" y="0" width="420" height="720" fill="url(#atmoNightAurora-${s})"/>
          <g class="atmo-celestial-grid" stroke="rgba(244,241,234,0.08)" stroke-width="1" fill="none">
            <circle class="atmo-dial-ring atmo-dial-ring--1" cx="210" cy="204" r="158" stroke-dasharray="2 9"/>
            <circle class="atmo-dial-ring atmo-dial-ring--2" cx="210" cy="204" r="268"/>
            <line x1="210" y1="0" x2="210" y2="720" stroke-opacity="0.05"/>
          </g>
          <g class="atmo-starfield">
            <circle class="atmo-star atmo-star--a" cx="56" cy="112" r="1.6" fill="#F4F1EA"/>
            <circle class="atmo-star atmo-star--b" cx="352" cy="134" r="1.8" fill="#D4A359"/>
            <circle class="atmo-star atmo-star--c" cx="92" cy="296" r="1.4" fill="#58C2F5"/>
            <circle class="atmo-star atmo-star--a" cx="372" cy="312" r="1.5" fill="#F4F1EA"/>
            <circle class="atmo-star atmo-star--b" cx="44" cy="462" r="1.4" fill="#D4A359"/>
            <circle class="atmo-star atmo-star--c" cx="348" cy="498" r="1.7" fill="#58C2F5"/>
            <circle class="atmo-star atmo-star--a" cx="128" cy="614" r="1.3" fill="#F4F1EA"/>
            <circle class="atmo-star atmo-star--b" cx="304" cy="642" r="1.5" fill="#F4F1EA"/>
          </g>
        </svg>
      `;
  }
}

/**
 * Handcrafted multi-layer geometric SVG emblems for all 10 weather stages.
 */
export function renderStageEmblem(stageId, slot = 'curr') {
  const s = slot;
  switch (stageId) {
    case 'amanecer':
      return `
        <svg class="emblem-svg emblem-svg--amanecer" viewBox="0 0 220 156" fill="none" aria-hidden="true">
          <defs>
            <radialGradient id="dawnHaloGrad-${s}" cx="50%" cy="62%" r="52%">
              <stop offset="0%" stop-color="#E7BE7D" stop-opacity="0.42"/>
              <stop offset="55%" stop-color="#D4A359" stop-opacity="0.14"/>
              <stop offset="100%" stop-color="#D4A359" stop-opacity="0"/>
            </radialGradient>
            <linearGradient id="dawnSunGrad-${s}" x1="110" y1="42" x2="110" y2="96" gradientUnits="userSpaceOnUse">
              <stop offset="0%" stop-color="#F6DCAB"/>
              <stop offset="55%" stop-color="#D4A359"/>
              <stop offset="100%" stop-color="#9A7238" stop-opacity="0.55"/>
            </linearGradient>
            <linearGradient id="dawnMistBright-${s}" x1="16" y1="0" x2="204" y2="0" gradientUnits="userSpaceOnUse">
              <stop offset="0%" stop-color="#F4F1EA" stop-opacity="0"/>
              <stop offset="28%" stop-color="#E8CFA0" stop-opacity="0.34"/>
              <stop offset="50%" stop-color="#F4F1EA" stop-opacity="0.62"/>
              <stop offset="72%" stop-color="#E8CFA0" stop-opacity="0.34"/>
              <stop offset="100%" stop-color="#F4F1EA" stop-opacity="0"/>
            </linearGradient>
            <linearGradient id="dawnMistSoft-${s}" x1="24" y1="0" x2="196" y2="0" gradientUnits="userSpaceOnUse">
              <stop offset="0%" stop-color="#F4F1EA" stop-opacity="0"/>
              <stop offset="50%" stop-color="#F4F1EA" stop-opacity="0.46"/>
              <stop offset="100%" stop-color="#F4F1EA" stop-opacity="0"/>
            </linearGradient>
            <radialGradient id="dawnMistHaloBright-${s}" cx="50%" cy="50%" r="50%">
              <stop offset="0%" stop-color="#F4F1EA" stop-opacity="0.46"/>
              <stop offset="48%" stop-color="#E8CFA0" stop-opacity="0.22"/>
              <stop offset="100%" stop-color="#F4F1EA" stop-opacity="0"/>
            </radialGradient>
            <radialGradient id="dawnMistHaloSoft-${s}" cx="50%" cy="50%" r="50%">
              <stop offset="0%" stop-color="#F4F1EA" stop-opacity="0.34"/>
              <stop offset="55%" stop-color="#F4F1EA" stop-opacity="0.12"/>
              <stop offset="100%" stop-color="#F4F1EA" stop-opacity="0"/>
            </radialGradient>
            <clipPath id="dawnHorizonClip-${s}">
              <rect x="-80" y="-80" width="380" height="172"/>
            </clipPath>
          </defs>
          <ellipse class="emblem-halo" cx="110" cy="84" rx="74" ry="52" fill="url(#dawnHaloGrad-${s})"/>
          <g opacity="0.78">
            <ellipse class="emblem-mist emblem-mist--1" cx="110" cy="96.5" rx="94" ry="11" fill="url(#dawnMistHaloBright-${s})"/>
            <ellipse class="emblem-mist emblem-mist--2" cx="110" cy="109.5" rx="82" ry="9" fill="url(#dawnMistHaloSoft-${s})"/>
            <ellipse class="emblem-mist emblem-mist--3" cx="110" cy="121.5" rx="64" ry="7.5" fill="url(#dawnMistHaloSoft-${s})"/>
          </g>
          <g clip-path="url(#dawnHorizonClip-${s})">
            <g class="emblem-sun-rise">
              <circle cx="110" cy="92" r="36" fill="url(#dawnSunGrad-${s})"/>
              <circle cx="110" cy="92" r="24" fill="#F4F1EA" opacity="0.18"/>
            </g>
          </g>
          <g class="emblem-rays-group" stroke="#E2B976" stroke-width="3.2" stroke-linecap="round">
            <line class="emblem-ray emblem-ray--1" x1="110" y1="22" x2="110" y2="38"/>
            <line class="emblem-ray emblem-ray--2" x1="71" y1="36" x2="81" y2="48"/>
            <line class="emblem-ray emblem-ray--3" x1="149" y1="36" x2="139" y2="48"/>
            <line class="emblem-ray emblem-ray--4" x1="46" y1="67" x2="60" y2="72"/>
            <line class="emblem-ray emblem-ray--5" x1="174" y1="67" x2="160" y2="72"/>
          </g>
          <rect class="emblem-horizon" x="24" y="91" width="172" height="2" fill="url(#dawnMistBright-${s})"/>
          <rect class="emblem-mist emblem-mist--2" x="44" y="101" width="132" height="2.4" fill="url(#dawnMistBright-${s})" opacity="0.68"/>
          <rect class="emblem-mist emblem-mist--3" x="62" y="113" width="96" height="2" fill="url(#dawnMistSoft-${s})" opacity="0.54"/>
          <rect class="emblem-mist emblem-mist--4" x="80" y="124" width="60" height="1.6" fill="url(#dawnMistSoft-${s})" opacity="0.38"/>
        </svg>
      `;

    case 'despejado':
      return `
        <svg class="emblem-svg emblem-svg--despejado" viewBox="0 0 172 172" fill="none" aria-hidden="true">
          <defs>
            <radialGradient id="sunsetAuraGrad-${s}" cx="50%" cy="50%" r="50%">
              <stop offset="0%" stop-color="#F4F1EA" stop-opacity="0.46"/>
              <stop offset="60%" stop-color="#F4F1EA" stop-opacity="0.14"/>
              <stop offset="100%" stop-color="#F4F1EA" stop-opacity="0"/>
            </radialGradient>
          </defs>
          <circle class="emblem-halo" cx="86" cy="86" r="76" fill="url(#sunsetAuraGrad-${s})"/>
          <circle class="emblem-corona" cx="86" cy="86" r="66" stroke="#121110" stroke-opacity="0.18" stroke-width="1" stroke-dasharray="3 7"/>
          <g class="emblem-sun-rays" stroke="#121110" stroke-width="5" stroke-linecap="round">
            <line class="emblem-ray emblem-ray--1" x1="86" y1="22" x2="86" y2="42"/>
            <line class="emblem-ray emblem-ray--2" x1="86" y1="130" x2="86" y2="150"/>
            <line class="emblem-ray emblem-ray--3" x1="22" y1="86" x2="42" y2="86"/>
            <line class="emblem-ray emblem-ray--4" x1="130" y1="86" x2="150" y2="86"/>
            <line class="emblem-ray emblem-ray--5" x1="40.7" y1="40.7" x2="54.9" y2="54.9"/>
            <line class="emblem-ray emblem-ray--6" x1="117.1" y1="117.1" x2="131.3" y2="131.3"/>
            <line class="emblem-ray emblem-ray--7" x1="131.3" y1="40.7" x2="117.1" y2="54.9"/>
            <line class="emblem-ray emblem-ray--8" x1="54.9" y1="117.1" x2="40.7" y2="131.3"/>
          </g>
          <circle class="emblem-sun-core" cx="86" cy="86" r="28" fill="#121110"/>
          <circle class="emblem-sun-ring" cx="86" cy="86" r="35" stroke="#121110" stroke-opacity="0.22" stroke-width="1.2"/>
        </svg>
      `;

    case 'parcial':
      return `
        <svg class="emblem-svg emblem-svg--parcial" viewBox="0 0 200 156" fill="none" aria-hidden="true">
          <defs>
            <radialGradient id="cieloSunAura-${s}" cx="50%" cy="50%" r="50%">
              <stop offset="0%" stop-color="#E7BE7D" stop-opacity="0.45"/>
              <stop offset="65%" stop-color="#D4A359" stop-opacity="0.12"/>
              <stop offset="100%" stop-color="#D4A359" stop-opacity="0"/>
            </radialGradient>
            <linearGradient id="cieloSunCore-${s}" x1="118" y1="26" x2="118" y2="86" gradientUnits="userSpaceOnUse">
              <stop offset="0%" stop-color="#F6DCAB"/>
              <stop offset="100%" stop-color="#D4A359"/>
            </linearGradient>
            <linearGradient id="cieloBandMain-${s}" x1="30" y1="74" x2="156" y2="96" gradientUnits="userSpaceOnUse">
              <stop offset="0%" stop-color="#58C2F5"/>
              <stop offset="55%" stop-color="#2589BD"/>
              <stop offset="100%" stop-color="#175475"/>
            </linearGradient>
          </defs>
          <circle class="emblem-halo" cx="118" cy="58" r="50" fill="url(#cieloSunAura-${s})"/>
          <circle class="emblem-orbit emblem-orbit--outer" cx="118" cy="58" r="36" stroke="rgba(212,163,89,0.34)" stroke-width="1" stroke-dasharray="4 5"/>
          <circle class="emblem-sun-core" cx="118" cy="58" r="27" fill="url(#cieloSunCore-${s})"/>
          <rect class="emblem-cloud emblem-cloud--1" x="50" y="56" width="70" height="16" fill="#58C2F5"/>
          <rect class="emblem-cloud emblem-cloud--2" x="28" y="72" width="128" height="20" fill="url(#cieloBandMain-${s})"/>
          <rect class="emblem-cloud emblem-cloud--3" x="44" y="99" width="112" height="5" fill="#F4F1EA" opacity="0.42"/>
          <rect class="emblem-cloud emblem-cloud--1" x="66" y="110" width="68" height="3" fill="#D4A359" opacity="0.52"/>
        </svg>
      `;

    case 'cubierto':
      return `
        <svg class="emblem-svg emblem-svg--cubierto" viewBox="0 0 212 152" fill="none" aria-hidden="true">
          <defs>
            <linearGradient id="overcastTop-${s}" x1="40" y1="30" x2="172" y2="90" gradientUnits="userSpaceOnUse">
              <stop offset="0%" stop-color="#F4F1EA" stop-opacity="0.88"/>
              <stop offset="100%" stop-color="#9A948B" stop-opacity="0.65"/>
            </linearGradient>
            <linearGradient id="overcastMid-${s}" x1="20" y1="62" x2="192" y2="104" gradientUnits="userSpaceOnUse">
              <stop offset="0%" stop-color="#6F6960"/>
              <stop offset="50%" stop-color="#4A443C"/>
              <stop offset="100%" stop-color="#2A2621"/>
            </linearGradient>
          </defs>
          <rect class="emblem-cloud emblem-cloud--3" x="54" y="34" width="104" height="26" fill="url(#overcastTop-${s})" opacity="0.55"/>
          <rect class="emblem-cloud emblem-cloud--1" x="30" y="54" width="138" height="28" fill="url(#overcastTop-${s})"/>
          <rect class="emblem-cloud emblem-cloud--2" x="20" y="76" width="172" height="26" fill="url(#overcastMid-${s})" stroke="rgba(244,241,234,0.16)" stroke-width="1"/>
          <rect class="emblem-horizon-gold" x="48" y="112" width="116" height="2.5" fill="#D4A359" opacity="0.65"/>
        </svg>
      `;

    case 'niebla':
      return `
        <svg class="emblem-svg emblem-svg--niebla" viewBox="0 0 212 152" fill="none" aria-hidden="true">
          <defs>
            <linearGradient id="brumaBarGrad-${s}" x1="18" y1="0" x2="194" y2="0" gradientUnits="userSpaceOnUse">
              <stop offset="0%" stop-color="#F4F1EA" stop-opacity="0.06"/>
              <stop offset="50%" stop-color="#F4F1EA" stop-opacity="0.78"/>
              <stop offset="100%" stop-color="#F4F1EA" stop-opacity="0.06"/>
            </linearGradient>
            <linearGradient id="brumaGoldGrad-${s}" x1="28" y1="0" x2="184" y2="0" gradientUnits="userSpaceOnUse">
              <stop offset="0%" stop-color="#D4A359" stop-opacity="0.1"/>
              <stop offset="50%" stop-color="#D4A359" stop-opacity="1"/>
              <stop offset="100%" stop-color="#D4A359" stop-opacity="0.1"/>
            </linearGradient>
            <radialGradient id="brumaVeilMist-${s}" cx="50%" cy="50%" r="50%">
              <stop offset="0%" stop-color="#F4F1EA" stop-opacity="0.24"/>
              <stop offset="55%" stop-color="#F4F1EA" stop-opacity="0.09"/>
              <stop offset="100%" stop-color="#F4F1EA" stop-opacity="0"/>
            </radialGradient>
            <radialGradient id="brumaVeilGold-${s}" cx="50%" cy="50%" r="50%">
              <stop offset="0%" stop-color="#D4A359" stop-opacity="0.22"/>
              <stop offset="55%" stop-color="#D4A359" stop-opacity="0.08"/>
              <stop offset="100%" stop-color="#D4A359" stop-opacity="0"/>
            </radialGradient>
          </defs>
          <g opacity="0.82">
            <ellipse class="emblem-fog emblem-fog--2" cx="106" cy="57" rx="86" ry="16" fill="url(#brumaVeilMist-${s})"/>
            <ellipse class="emblem-fog emblem-fog--4" cx="106" cy="91" rx="72" ry="13" fill="url(#brumaVeilGold-${s})"/>
          </g>
          <rect class="emblem-fog emblem-fog--1" x="42" y="34" width="128" height="6" fill="url(#brumaBarGrad-${s})" opacity="0.46"/>
          <rect class="emblem-fog emblem-fog--2" x="20" y="52" width="172" height="9" fill="url(#brumaBarGrad-${s})" opacity="0.78"/>
          <rect class="emblem-horizon-gold" x="34" y="74" width="144" height="3" fill="url(#brumaGoldGrad-${s})"/>
          <rect class="emblem-fog emblem-fog--3" x="28" y="90" width="156" height="8" fill="url(#brumaBarGrad-${s})" opacity="0.62"/>
          <rect class="emblem-fog emblem-fog--4" x="54" y="110" width="104" height="5" fill="url(#brumaBarGrad-${s})" opacity="0.34"/>
        </svg>
      `;

    case 'lluvia':
      return `
        <svg class="emblem-svg emblem-svg--lluvia" viewBox="0 0 180 180" fill="none" aria-hidden="true">
          <defs>
            <radialGradient id="stormHaloGrad-${s}" cx="50%" cy="50%" r="50%">
              <stop offset="0%" stop-color="#58C2F5" stop-opacity="0.34"/>
              <stop offset="65%" stop-color="#2589BD" stop-opacity="0.10"/>
              <stop offset="100%" stop-color="#2589BD" stop-opacity="0"/>
            </radialGradient>
            <linearGradient id="stormBlueOuter-${s}" x1="22" y1="20" x2="132" y2="148" gradientUnits="userSpaceOnUse">
              <stop offset="0%" stop-color="#6DD0FF"/>
              <stop offset="46%" stop-color="#2589BD"/>
              <stop offset="100%" stop-color="#0E344A"/>
            </linearGradient>
            <linearGradient id="stormBlueMid-${s}" x1="34" y1="126" x2="136" y2="30" gradientUnits="userSpaceOnUse">
              <stop offset="0%" stop-color="#0D2636"/>
              <stop offset="55%" stop-color="#1E6B94"/>
              <stop offset="100%" stop-color="#58C2F5"/>
            </linearGradient>
            <linearGradient id="stormGoldRibbon-${s}" x1="156" y1="36" x2="54" y2="152" gradientUnits="userSpaceOnUse">
              <stop offset="0%" stop-color="#EBC585"/>
              <stop offset="52%" stop-color="#D4A359"/>
              <stop offset="100%" stop-color="#5D441F"/>
            </linearGradient>
            <linearGradient id="stormGoldInner-${s}" x1="60" y1="42" x2="144" y2="136" gradientUnits="userSpaceOnUse">
              <stop offset="0%" stop-color="#D4A359"/>
              <stop offset="70%" stop-color="#87632D"/>
              <stop offset="100%" stop-color="#1A1714"/>
            </linearGradient>
            <radialGradient id="stormDepthShadowGrad-${s}" cx="50%" cy="50%" r="50%">
              <stop offset="72%" stop-color="#080B0E" stop-opacity="0.52"/>
              <stop offset="88%" stop-color="#080B0E" stop-opacity="0.22"/>
              <stop offset="100%" stop-color="#080B0E" stop-opacity="0"/>
            </radialGradient>
          </defs>
          <circle class="emblem-halo" cx="90" cy="90" r="82" fill="url(#stormHaloGrad-${s})"/>
          <circle cx="90" cy="96" r="78" fill="url(#stormDepthShadowGrad-${s})"/>
          <circle class="emblem-vortex-shell" cx="90" cy="90" r="69" fill="#0B1319" stroke="rgba(244,241,234,0.08)" stroke-width="1"/>
          <g class="emblem-vortex-outer">
            <path d="M90 21 C52 21 21 52 21 90 C21 124 47 153 81 158 C54 143 40 116 47 85 C53 57 78 39 107 42 C124 44 139 53 148 66 C137 39 116 21 90 21 Z" fill="url(#stormBlueOuter-${s})"/>
            <path d="M36 74 C44 45 73 28 104 33 C121 36 135 45 144 57 C127 46 106 43 86 49 C61 56 44 79 46 106 C36 96 32 85 36 74 Z" fill="url(#stormBlueMid-${s})" opacity="0.86"/>
          </g>
          <g class="emblem-vortex-inner">
            <path d="M90 159 C128 159 159 128 159 90 C159 56 133 27 99 22 C126 37 140 64 133 95 C127 123 102 141 73 138 C56 136 41 127 32 114 C43 141 64 159 90 159 Z" fill="url(#stormGoldRibbon-${s})"/>
            <path d="M144 106 C136 135 107 152 76 147 C59 144 45 135 36 123 C53 134 74 137 94 131 C119 124 136 101 134 74 C144 84 148 95 144 106 Z" fill="url(#stormGoldInner-${s})" opacity="0.82"/>
          </g>
          <circle cx="90" cy="90" r="32" fill="#10151A" stroke="rgba(244,241,234,0.14)" stroke-width="1"/>
          <circle cx="90" cy="90" r="27" fill="#121110"/>
          <g class="emblem-drops">
            <path class="emblem-drop emblem-drop--1" d="M81 73 C81 73 75 81.5 75 85 A6 6 0 0 0 87 85 C87 81.5 81 73 81 73 Z" fill="#2589BD"/>
            <path class="emblem-drop emblem-drop--2" d="M99 73 C99 73 93 81.5 93 85 A6 6 0 0 0 105 85 C105 81.5 99 73 99 73 Z" fill="#2589BD"/>
            <path class="emblem-drop emblem-drop--3" d="M90 89 C90 89 83.2 98.5 83.2 102.5 A6.8 6.8 0 0 0 96.8 102.5 C96.8 98.5 90 89 90 89 Z" fill="#58C2F5"/>
          </g>
        </svg>
      `;

    case 'tormenta':
      return `
        <svg class="emblem-svg emblem-svg--tormenta" viewBox="0 0 200 176" fill="none" aria-hidden="true">
          <defs>
            <radialGradient id="thunderHalo-${s}" cx="50%" cy="54%" r="50%">
              <stop offset="0%" stop-color="#D4A359" stop-opacity="0.4"/>
              <stop offset="55%" stop-color="#2589BD" stop-opacity="0.16"/>
              <stop offset="100%" stop-color="#121110" stop-opacity="0"/>
            </radialGradient>
            <linearGradient id="thunderCloud-${s}" x1="28" y1="30" x2="172" y2="96" gradientUnits="userSpaceOnUse">
              <stop offset="0%" stop-color="#58C2F5"/>
              <stop offset="52%" stop-color="#2589BD"/>
              <stop offset="100%" stop-color="#103044"/>
            </linearGradient>
            <linearGradient id="thunderBolt-${s}" x1="100" y1="68" x2="96" y2="154" gradientUnits="userSpaceOnUse">
              <stop offset="0%" stop-color="#FFF5DE"/>
              <stop offset="48%" stop-color="#E6BE78"/>
              <stop offset="100%" stop-color="#D4A359"/>
            </linearGradient>
          </defs>
          <circle class="emblem-halo" cx="100" cy="96" r="76" fill="url(#thunderHalo-${s})"/>
          <g class="emblem-thunder-cloud">
            <rect x="52" y="34" width="96" height="22" fill="#58C2F5" opacity="0.45"/>
            <rect x="28" y="52" width="144" height="30" fill="url(#thunderCloud-${s})"/>
            <rect x="42" y="78" width="116" height="8" fill="#121110" opacity="0.55"/>
          </g>
          <polygon class="emblem-bolt" points="109,68 79,112 99,112 88,154 126,102 104,102" fill="url(#thunderBolt-${s})"/>
          <g class="emblem-drops">
            <path class="emblem-drop emblem-drop--1" d="M56 102 C56 102 51 109 51 112 A5 5 0 0 0 61 112 C61 109 56 102 56 102 Z" fill="#58C2F5"/>
            <path class="emblem-drop emblem-drop--2" d="M144 102 C144 102 139 109 139 112 A5 5 0 0 0 149 112 C149 109 144 102 144 102 Z" fill="#58C2F5"/>
          </g>
        </svg>
      `;

    case 'nieve':
      return `
        <svg class="emblem-svg emblem-svg--nieve" viewBox="0 0 180 180" fill="none" aria-hidden="true">
          <defs>
            <radialGradient id="snowHalo-${s}" cx="50%" cy="50%" r="50%">
              <stop offset="0%" stop-color="#F4F1EA" stop-opacity="0.34"/>
              <stop offset="60%" stop-color="#58C2F5" stop-opacity="0.12"/>
              <stop offset="100%" stop-color="#121110" stop-opacity="0"/>
            </radialGradient>
          </defs>
          <circle class="emblem-halo" cx="90" cy="90" r="78" fill="url(#snowHalo-${s})"/>
          <circle class="emblem-corona" cx="90" cy="90" r="64" stroke="rgba(244,241,234,0.22)" stroke-width="1" stroke-dasharray="2 8"/>
          <g class="emblem-snow-crystal" stroke="#F4F1EA" stroke-width="3.2" stroke-linecap="square">
            <line x1="90" y1="24" x2="90" y2="156"/>
            <line x1="32.8" y1="57" x2="147.2" y2="123"/>
            <line x1="147.2" y1="57" x2="32.8" y2="123"/>
            <polyline points="79,38 90,49 101,38" stroke="#58C2F5" stroke-width="2.4"/>
            <polyline points="79,142 90,131 101,142" stroke="#58C2F5" stroke-width="2.4"/>
            <polyline points="42,74 56,70 52,56" stroke="#58C2F5" stroke-width="2.4"/>
            <polyline points="138,106 124,110 128,124" stroke="#58C2F5" stroke-width="2.4"/>
            <polyline points="128,56 124,70 138,74" stroke="#58C2F5" stroke-width="2.4"/>
            <polyline points="52,124 56,110 42,106" stroke="#58C2F5" stroke-width="2.4"/>
          </g>
          <polygon class="emblem-snow-core" points="90,74 104,82 104,98 90,106 76,98 76,82" fill="#121110" stroke="#D4A359" stroke-width="2.2"/>
        </svg>
      `;

    case 'viento':
      return `
        <svg class="emblem-svg emblem-svg--viento" viewBox="0 0 216 152" fill="none" aria-hidden="true">
          <defs>
            <linearGradient id="windRibbonA-${s}" x1="18" y1="0" x2="196" y2="0" gradientUnits="userSpaceOnUse">
              <stop offset="0%" stop-color="#58C2F5" stop-opacity="0.25"/>
              <stop offset="65%" stop-color="#58C2F5"/>
              <stop offset="100%" stop-color="#F4F1EA"/>
            </linearGradient>
            <linearGradient id="windRibbonB-${s}" x1="18" y1="0" x2="196" y2="0" gradientUnits="userSpaceOnUse">
              <stop offset="0%" stop-color="#D4A359" stop-opacity="0.2"/>
              <stop offset="65%" stop-color="#D4A359"/>
              <stop offset="100%" stop-color="#F6DCAB"/>
            </linearGradient>
          </defs>
          <g fill="none" stroke-linecap="round">
            <path class="emblem-wind-arc emblem-wind-arc--1" d="M22 52 H136 C152 52 162 42 162 30 C162 19 152 12 142 14 C133 16 128 24 131 32" stroke="url(#windRibbonA-${s})" stroke-width="5"/>
            <path class="emblem-wind-arc emblem-wind-arc--2" d="M16 78 H172 C188 78 198 68 198 56 C198 46 190 40 181 42" stroke="#F4F1EA" stroke-width="5.5"/>
            <path class="emblem-wind-arc emblem-wind-arc--3" d="M36 104 H146 C162 104 172 114 172 126 C172 136 162 142 152 139 C144 137 140 130 142 123" stroke="url(#windRibbonB-${s})" stroke-width="4.5"/>
          </g>
        </svg>
      `;

    case 'noche':
    default:
      return `
        <svg class="emblem-svg emblem-svg--noche" viewBox="0 0 184 164" fill="none" aria-hidden="true">
          <defs>
            <radialGradient id="nightGlowGrad-${s}" cx="50%" cy="50%" r="50%">
              <stop offset="0%" stop-color="#58C2F5" stop-opacity="0.22"/>
              <stop offset="65%" stop-color="#2589BD" stop-opacity="0.06"/>
              <stop offset="100%" stop-color="#2589BD" stop-opacity="0"/>
            </radialGradient>
            <linearGradient id="moonSurfaceGrad-${s}" x1="60" y1="36" x2="124" y2="120" gradientUnits="userSpaceOnUse">
              <stop offset="0%" stop-color="#FFFFFF"/>
              <stop offset="65%" stop-color="#F4F1EA"/>
              <stop offset="100%" stop-color="#C8C1B4"/>
            </linearGradient>
          </defs>
          <circle class="emblem-halo" cx="92" cy="82" r="70" fill="url(#nightGlowGrad-${s})"/>
          <circle class="emblem-orbit emblem-orbit--outer" cx="92" cy="82" r="58" stroke="rgba(212,163,89,0.34)" stroke-width="1" stroke-dasharray="3 6"/>
          <circle class="emblem-orbit emblem-orbit--inner" cx="92" cy="82" r="44" stroke="rgba(88,194,245,0.22)" stroke-width="1" stroke-dasharray="14 8"/>
          <g class="emblem-moon">
            <path d="M101 40 A39 39 0 1 0 134 106 A31 31 0 1 1 101 40 Z" fill="url(#moonSurfaceGrad-${s})"/>
          </g>
          <path class="emblem-star emblem-star--1" d="M132 36 L134.4 43.6 L142 46 L134.4 48.4 L132 56 L129.6 48.4 L122 46 L129.6 43.6 Z" fill="#D4A359"/>
          <circle class="emblem-star emblem-star--2" cx="46" cy="52" r="2.8" fill="#58C2F5"/>
          <circle class="emblem-star emblem-star--3" cx="140" cy="116" r="2.2" fill="#F4F1EA" opacity="0.78"/>
          <circle class="emblem-star emblem-star--2" cx="56" cy="122" r="1.6" fill="#D4A359" opacity="0.75"/>
        </svg>
      `;
  }
}

/**
 * Minimal geometric weather icon for hourly and daily rows.
 */
export function renderMiniIcon(code, isDay = 1) {
  const c = Number(code);
  if (THUNDER_CODES.has(c)) {
    return `<svg class="mini-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="square" aria-hidden="true"><path d="M5 13h14a3.5 3.5 0 0 0 .5-6.95A5.5 5.5 0 0 0 8.6 5.2 4 4 0 0 0 5 13Z"/><polyline points="13 13 10 18 13 18 11 22"/></svg>`;
  }
  if (SNOW_CODES.has(c)) {
    return `<svg class="mini-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="square" aria-hidden="true"><line x1="12" y1="3" x2="12" y2="21"/><line x1="4.2" y1="7.5" x2="19.8" y2="16.5"/><line x1="19.8" y1="7.5" x2="4.2" y2="16.5"/></svg>`;
  }
  if (RAIN_CODES.has(c)) {
    return `<svg class="mini-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="square" aria-hidden="true"><path d="M5 14h14a3.5 3.5 0 0 0 .5-6.95A5.5 5.5 0 0 0 8.6 6.2 4 4 0 0 0 5 14Z"/><line x1="9" y1="17" x2="8" y2="21"/><line x1="15" y1="17" x2="14" y2="21"/></svg>`;
  }
  if (FOG_CODES.has(c)) {
    return `<svg class="mini-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="square" aria-hidden="true"><line x1="4" y1="9" x2="20" y2="9"/><line x1="6" y1="13" x2="18" y2="13"/><line x1="4" y1="17" x2="16" y2="17"/></svg>`;
  }
  if (c === 0) {
    if (Number(isDay) === 0) {
      return `<svg class="mini-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" aria-hidden="true"><path d="M15.5 4.5a7 7 0 1 0 4 12.8 5.6 5.6 0 0 1-4-12.8Z"/></svg>`;
    }
    return `<svg class="mini-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="square" aria-hidden="true"><circle cx="12" cy="12" r="4"/><line x1="12" y1="3" x2="12" y2="5"/><line x1="12" y1="19" x2="12" y2="21"/><line x1="3" y1="12" x2="5" y2="12"/><line x1="19" y1="12" x2="21" y2="12"/></svg>`;
  }
  if (c === 1 || c === 2) {
    return `<svg class="mini-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="square" aria-hidden="true"><circle cx="15" cy="8" r="3"/><path d="M5 17h13a3 3 0 0 0 .4-5.95A4.8 4.8 0 0 0 9.1 9.8 3.5 3.5 0 0 0 5 17Z"/></svg>`;
  }
  return `<svg class="mini-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="square" aria-hidden="true"><path d="M5 16h14a3.5 3.5 0 0 0 .5-6.95A5.5 5.5 0 0 0 8.6 8.2 4 4 0 0 0 5 16Z"/></svg>`;
}
