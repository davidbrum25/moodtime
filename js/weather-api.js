/**
 * Moodtime — Open-Meteo Forecast, Open-Meteo Geocoding, and Reverse Geocoding client.
 */

const FORECAST_BASE = 'https://api.open-meteo.com/v1/forecast';
const GEOCODE_BASE = 'https://geocoding-api.open-meteo.com/v1/search';
const REVERSE_BDC = 'https://api.bigdatacloud.net/data/reverse-geocode-client';
const REVERSE_NOMINATIM = 'https://nominatim.openstreetmap.org/reverse';

const DAY_NAMES_ES = ['Dom', 'Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb'];
const FULL_DAY_NAMES_ES = ['Domingo', 'Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado'];
const MONTH_NAMES_ES = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
const FOG_WMO_CODES = new Set([45, 48]);

/**
 * Remove invisible Unicode bidi markers (e.g. \u200e from BigDataCloud) and trim.
 */
export function cleanPlaceName(value) {
  if (typeof value !== 'string') return '';
  return value.replace(/[\u200e\u200f\u202a-\u202e\u2066-\u2069]/g, '').trim();
}

/**
 * Find the hourly index matching the target city's current wall-clock hour ("YYYY-MM-DDTHH").
 */
export function findCurrentHourIndex(hourlyTimes, currentTimeIso) {
  if (!Array.isArray(hourlyTimes) || hourlyTimes.length === 0) return 0;
  if (typeof currentTimeIso === 'string' && currentTimeIso.length >= 13) {
    const prefix = currentTimeIso.slice(0, 13);
    const idx = hourlyTimes.findIndex((t) => typeof t === 'string' && t.startsWith(prefix));
    if (idx !== -1) return idx;
  }
  return 0;
}

function formatDayMeta(dateIso, index) {
  const dateLabel = formatShortDate(dateIso);
  if (index === 0) return { dayLabel: 'Hoy', fullDayLabel: 'Hoy', dateLabel };
  if (index === 1) return { dayLabel: 'Mañana', fullDayLabel: 'Mañana', dateLabel };
  const parts = typeof dateIso === 'string' ? dateIso.split('-').map(Number) : [];
  if (parts.length !== 3 || parts.some((n) => !Number.isFinite(n))) {
    return { dayLabel: '—', fullDayLabel: '—', dateLabel: '' };
  }
  const utcDay = new Date(Date.UTC(parts[0], parts[1] - 1, parts[2])).getUTCDay();
  return {
    dayLabel: DAY_NAMES_ES[utcDay] || '—',
    fullDayLabel: FULL_DAY_NAMES_ES[utcDay] || '—',
    dateLabel,
  };
}

function formatShortDate(dateIso) {
  const parts = typeof dateIso === 'string' ? dateIso.split('-').map(Number) : [];
  if (parts.length !== 3 || parts.some((n) => !Number.isFinite(n))) return '';
  return `${parts[2]} ${MONTH_NAMES_ES[parts[1] - 1] || ''}`.trim();
}

function meanFinite(values) {
  const finite = values.map(Number).filter(Number.isFinite);
  if (finite.length === 0) return null;
  return finite.reduce((sum, val) => sum + val, 0) / finite.length;
}

/**
 * Normalize an Open-Meteo forecast payload into Moodtime's 7-day + hourly + current structure.
 */
export function normalizeWeatherPayload(raw) {
  if (!raw?.current || !raw?.hourly || !raw?.daily) {
    throw new Error('Respuesta meteorológica incompleta');
  }

  const hourlyTimes = Array.isArray(raw.hourly.time) ? raw.hourly.time : [];
  const curIdx = findCurrentHourIndex(hourlyTimes, raw.current.time);

  const current = {
    timeIso: raw.current.time,
    temp: raw.current.temperature_2m,
    feelsLike: raw.current.apparent_temperature,
    humidity: raw.current.relative_humidity_2m,
    isDay: raw.current.is_day,
    weatherCode: raw.current.weather_code,
    cloudCover: raw.current.cloud_cover,
    pressure: raw.current.pressure_msl,
    windSpeed: raw.current.wind_speed_10m,
    windDirection: raw.current.wind_direction_10m,
    windGusts: raw.current.wind_gusts_10m,
    uvIndex: raw.current.uv_index ?? raw.hourly.uv_index?.[curIdx] ?? null,
    visibilityMeters: raw.hourly.visibility?.[curIdx] ?? null,
    precipProbability: raw.hourly.precipitation_probability?.[curIdx] ?? 0,
  };

  const hourly = [];
  const endIdx = Math.min(curIdx + 24, hourlyTimes.length);
  for (let i = curIdx; i < endIdx; i += 1) {
    const timeIso = hourlyTimes[i];
    const hourPart = typeof timeIso === 'string' && timeIso.length >= 16 ? timeIso.slice(11, 16) : '--:--';
    hourly.push({
      timeIso,
      hourLabel: i === curIdx ? 'Ahora' : hourPart,
      isNow: i === curIdx,
      temp: raw.hourly.temperature_2m?.[i],
      precipProb: raw.hourly.precipitation_probability?.[i] ?? 0,
      weatherCode: raw.hourly.weather_code?.[i],
      isDay: raw.hourly.is_day?.[i] ?? 1,
    });
  }

  // Group all hourly indices by YYYY-MM-DD so each forecast day has its full 24h breakdown and aggregates.
  const hourlyIndicesByDate = new Map();
  for (let h = 0; h < hourlyTimes.length; h += 1) {
    const timeIso = hourlyTimes[h];
    if (typeof timeIso !== 'string' || timeIso.length < 10) continue;
    const dateKey = timeIso.slice(0, 10);
    let bucket = hourlyIndicesByDate.get(dateKey);
    if (!bucket) {
      bucket = [];
      hourlyIndicesByDate.set(dateKey, bucket);
    }
    bucket.push(h);
  }

  const dailyRaw = raw.daily;
  const daily = (dailyRaw.time || []).map((dateIso, i) => {
    const meta = formatDayMeta(dateIso, i);
    const dayIndices = hourlyIndicesByDate.get(dateIso) || [];
    const weatherCode = dailyRaw.weather_code?.[i];

    const humidityRaw = meanFinite(dayIndices.map((idx) => raw.hourly.relative_humidity_2m?.[idx]));
    const cloudsRaw = meanFinite(dayIndices.map((idx) => raw.hourly.cloud_cover?.[idx]));
    const pressureRaw = meanFinite(dayIndices.map((idx) => raw.hourly.pressure_msl?.[idx]));
    const visValues = dayIndices
      .map((idx) => Number(raw.hourly.visibility?.[idx]))
      .filter(Number.isFinite);

    let visibilityMeters = null;
    if (visValues.length > 0) {
      visibilityMeters = FOG_WMO_CODES.has(Number(weatherCode))
        ? Math.min(...visValues)
        : meanFinite(visValues);
    }

    const dayHourly = dayIndices.slice(0, 24).map((idx) => {
      const timeIso = hourlyTimes[idx];
      const hourPart = typeof timeIso === 'string' && timeIso.length >= 16 ? timeIso.slice(11, 16) : '--:--';
      const isNow = i === 0 && idx === curIdx;
      return {
        timeIso,
        hourLabel: isNow ? 'Ahora' : hourPart,
        isNow,
        temp: raw.hourly.temperature_2m?.[idx],
        precipProb: raw.hourly.precipitation_probability?.[idx] ?? 0,
        weatherCode: raw.hourly.weather_code?.[idx],
        isDay: raw.hourly.is_day?.[idx] ?? 1,
      };
    });

    return {
      dateIso,
      dayLabel: meta.dayLabel,
      fullDayLabel: meta.fullDayLabel,
      dateLabel: meta.dateLabel,
      weatherCode,
      tempMax: dailyRaw.temperature_2m_max?.[i],
      tempMin: dailyRaw.temperature_2m_min?.[i],
      feelsLikeMax: dailyRaw.apparent_temperature_max?.[i] ?? null,
      feelsLikeMin: dailyRaw.apparent_temperature_min?.[i] ?? null,
      sunriseIso: dailyRaw.sunrise?.[i],
      sunsetIso: dailyRaw.sunset?.[i],
      uvMax: dailyRaw.uv_index_max?.[i],
      precipProbMax: dailyRaw.precipitation_probability_max?.[i] ?? 0,
      precipSum: dailyRaw.precipitation_sum?.[i] ?? 0,
      windMax: dailyRaw.wind_speed_10m_max?.[i],
      windGustsMax: dailyRaw.wind_gusts_10m_max?.[i] ?? null,
      windDirection: dailyRaw.wind_direction_10m_dominant?.[i] ?? null,
      humidityAvg: humidityRaw !== null ? Math.round(humidityRaw) : null,
      cloudCoverAvg: cloudsRaw !== null ? Math.round(cloudsRaw) : null,
      pressureAvg: pressureRaw !== null ? Math.round(pressureRaw) : null,
      visibilityMeters,
      hourly: dayHourly,
    };
  });

  const mins = daily.map((d) => d.tempMin).filter(Number.isFinite);
  const maxs = daily.map((d) => d.tempMax).filter(Number.isFinite);

  return {
    current,
    hourly,
    daily,
    weekMin: mins.length ? Math.min(...mins) : 0,
    weekMax: maxs.length ? Math.max(...maxs) : 30,
    meta: {
      timezone: raw.timezone || 'UTC',
      timezoneAbbreviation: raw.timezone_abbreviation || '',
      utcOffsetSeconds: raw.utc_offset_seconds ?? 0,
    },
  };
}

/**
 * Build the trimmed Open-Meteo forecast URL for live + 24h + 7d weather.
 */
export function buildWeatherUrl(lat, lon) {
  const params = new URLSearchParams({
    latitude: Number(lat).toFixed(4),
    longitude: Number(lon).toFixed(4),
    current: [
      'temperature_2m',
      'apparent_temperature',
      'relative_humidity_2m',
      'is_day',
      'weather_code',
      'cloud_cover',
      'pressure_msl',
      'wind_speed_10m',
      'wind_direction_10m',
      'wind_gusts_10m',
      'uv_index',
    ].join(','),
    hourly: [
      'temperature_2m',
      'relative_humidity_2m',
      'precipitation_probability',
      'weather_code',
      'is_day',
      'cloud_cover',
      'pressure_msl',
      'visibility',
    ].join(','),
    daily: [
      'weather_code',
      'temperature_2m_max',
      'temperature_2m_min',
      'apparent_temperature_max',
      'apparent_temperature_min',
      'sunrise',
      'sunset',
      'uv_index_max',
      'precipitation_probability_max',
      'precipitation_sum',
      'wind_speed_10m_max',
      'wind_gusts_10m_max',
      'wind_direction_10m_dominant',
    ].join(','),
    timezone: 'auto',
    forecast_days: '7',
  });

  return `${FORECAST_BASE}?${params.toString()}`;
}

/**
 * Fetch and normalize live + 24h + 7d weather from Open-Meteo.
 */
export async function fetchWeather(lat, lon, { signal } = {}) {
  const response = await fetch(buildWeatherUrl(lat, lon), { signal });
  if (!response.ok) {
    throw new Error(`Open-Meteo HTTP ${response.status}`);
  }
  const raw = await response.json();
  return normalizeWeatherPayload(raw);
}

/**
 * Search global cities by name via Open-Meteo Geocoding API.
 */
export async function searchCities(query, { signal } = {}) {
  const trimmed = cleanPlaceName(query);
  if (trimmed.length < 2) return [];

  const params = new URLSearchParams({
    name: trimmed,
    count: '8',
    language: 'es',
    format: 'json',
  });

  const response = await fetch(`${GEOCODE_BASE}?${params.toString()}`, { signal });
  if (!response.ok) {
    throw new Error(`Geocoding HTTP ${response.status}`);
  }
  const data = await response.json();
  const list = Array.isArray(data?.results) ? data.results : [];

  const seen = new Set();
  const normalized = [];

  for (const item of list) {
    const name = cleanPlaceName(item.name);
    const region = cleanPlaceName(item.admin1 || '');
    const country = cleanPlaceName(item.country || '');
    const countryCode = cleanPlaceName(item.country_code || '');
    const key = `${name.toLowerCase()}|${region.toLowerCase()}|${countryCode.toLowerCase()}`;
    if (!name || seen.has(key)) continue;
    seen.add(key);

    normalized.push({
      name,
      region,
      country,
      countryCode,
      lat: Number(item.latitude),
      lon: Number(item.longitude),
      timezone: item.timezone || '',
    });
  }

  return normalized;
}

/**
 * Pick the cleanest human city label from BigDataCloud reverse geocode response.
 */
export function extractReverseCity(bdcData, lat, lon) {
  const locality = cleanPlaceName(bdcData?.locality);
  const rawCity = cleanPlaceName(bdcData?.city);
  const region = cleanPlaceName(bdcData?.principalSubdivision);
  const country = cleanPlaceName(bdcData?.countryName);
  const countryCode = cleanPlaceName(bdcData?.countryCode);

  const cityIsAdmin = /^(departamento|partido|municipio|comuna)\b/i.test(rawCity);
  const name = locality || (!cityIsAdmin ? rawCity : '') || rawCity || region || formatCoordsLabel(lat, lon);

  return {
    name,
    region: region && region !== name ? region : '',
    country,
    countryCode,
    lat: Number(lat),
    lon: Number(lon),
    timezone: '',
  };
}

export function formatCoordsLabel(lat, lon) {
  const latAbs = Math.abs(Number(lat)).toFixed(2);
  const lonAbs = Math.abs(Number(lon)).toFixed(2);
  const latHem = Number(lat) >= 0 ? 'N' : 'S';
  const lonHem = Number(lon) >= 0 ? 'E' : 'O';
  return `${latAbs}° ${latHem}, ${lonAbs}° ${lonHem}`;
}

export const REVERSE_GEOCODE_HEDGE_MS = 800;
export const REVERSE_GEOCODE_TIMEOUT_MS = 3500;

function createAbortError(reason) {
  if (reason?.name === 'AbortError') return reason;
  if (typeof DOMException !== 'undefined') {
    return new DOMException('The operation was aborted.', 'AbortError');
  }
  const err = new Error('The operation was aborted.');
  err.name = 'AbortError';
  return err;
}

function buildCoordsFallback(lat, lon) {
  return {
    name: formatCoordsLabel(lat, lon),
    region: '',
    country: '',
    countryCode: '',
    lat: Number(lat),
    lon: Number(lon),
    timezone: '',
  };
}

async function fetchBdcReverse(lat, lon, signal) {
  const params = new URLSearchParams({
    latitude: String(lat),
    longitude: String(lon),
    localityLanguage: 'es',
  });
  const res = await fetch(`${REVERSE_BDC}?${params.toString()}`, { signal });
  if (!res.ok) return null;
  const data = await res.json();
  const hasPlaceName = Boolean(
    cleanPlaceName(data?.locality)
    || cleanPlaceName(data?.city)
    || cleanPlaceName(data?.principalSubdivision),
  );
  if (!hasPlaceName) return null;
  const picked = extractReverseCity(data, lat, lon);
  return picked.name ? picked : null;
}

async function fetchNominatimReverse(lat, lon, signal) {
  const params = new URLSearchParams({
    format: 'jsonv2',
    lat: String(lat),
    lon: String(lon),
    'accept-language': 'es',
  });
  const res = await fetch(`${REVERSE_NOMINATIM}?${params.toString()}`, { signal });
  if (!res.ok) return null;
  const data = await res.json();
  const addr = data?.address || {};
  const name = cleanPlaceName(addr.city || addr.town || addr.village || addr.municipality || addr.state);
  const region = cleanPlaceName(addr.state || '');
  const country = cleanPlaceName(addr.country || '');
  const countryCode = cleanPlaceName(addr.country_code || '').toUpperCase();
  if (!name) return null;
  return {
    name,
    region: region && region !== name ? region : '',
    country,
    countryCode,
    lat: Number(lat),
    lon: Number(lon),
    timezone: '',
  };
}

/**
 * Reverse geocode coordinates with hedged BigDataCloud -> Nominatim -> coordinate fallback.
 * Launches BigDataCloud first and only starts Nominatim if BigDataCloud fails or exceeds
 * the hedge delay, aborting the slower provider once a valid city label is resolved.
 */
export function reverseGeocode(
  lat,
  lon,
  {
    signal,
    hedgeDelayMs = REVERSE_GEOCODE_HEDGE_MS,
    timeoutMs = REVERSE_GEOCODE_TIMEOUT_MS,
  } = {},
) {
  if (signal?.aborted) {
    return Promise.reject(createAbortError(signal.reason));
  }

  return new Promise((resolve, reject) => {
    let settled = false;
    let bdcDone = false;
    let nomStarted = false;
    let nomDone = false;
    let hedgeTimer = null;
    let bdcTimeoutTimer = null;
    let nomTimeoutTimer = null;

    const bdcController = new AbortController();
    let nomController = null;

    const cleanup = () => {
      if (hedgeTimer !== null) {
        clearTimeout(hedgeTimer);
        hedgeTimer = null;
      }
      if (bdcTimeoutTimer !== null) {
        clearTimeout(bdcTimeoutTimer);
        bdcTimeoutTimer = null;
      }
      if (nomTimeoutTimer !== null) {
        clearTimeout(nomTimeoutTimer);
        nomTimeoutTimer = null;
      }
      if (signal) {
        signal.removeEventListener('abort', onCallerAbort);
      }
    };

    const finishResolve = (result) => {
      if (settled) return;
      settled = true;
      cleanup();
      resolve(result);
    };

    const finishReject = (err) => {
      if (settled) return;
      settled = true;
      cleanup();
      bdcController.abort();
      nomController?.abort();
      reject(err);
    };

    const onCallerAbort = () => {
      finishReject(createAbortError(signal.reason));
    };

    if (signal) {
      signal.addEventListener('abort', onCallerAbort, { once: true });
    }

    const startNominatim = () => {
      if (settled || nomStarted) return;
      nomStarted = true;
      if (hedgeTimer !== null) {
        clearTimeout(hedgeTimer);
        hedgeTimer = null;
      }

      nomController = new AbortController();
      nomTimeoutTimer = setTimeout(() => {
        nomController.abort();
      }, Math.max(0, timeoutMs));

      fetchNominatimReverse(lat, lon, nomController.signal)
        .then(
          (picked) => {
            if (nomTimeoutTimer !== null) {
              clearTimeout(nomTimeoutTimer);
              nomTimeoutTimer = null;
            }
            nomDone = true;
            if (settled) return;
            if (picked) {
              bdcController.abort();
              finishResolve(picked);
              return;
            }
            if (bdcDone) {
              finishResolve(buildCoordsFallback(lat, lon));
            }
          },
          () => {
            if (nomTimeoutTimer !== null) {
              clearTimeout(nomTimeoutTimer);
              nomTimeoutTimer = null;
            }
            nomDone = true;
            if (settled) return;
            if (bdcDone) {
              finishResolve(buildCoordsFallback(lat, lon));
            }
          },
        );
    };

    bdcTimeoutTimer = setTimeout(() => {
      bdcController.abort();
    }, Math.max(0, timeoutMs));

    hedgeTimer = setTimeout(startNominatim, Math.max(0, hedgeDelayMs));

    fetchBdcReverse(lat, lon, bdcController.signal)
      .then(
        (picked) => {
          if (bdcTimeoutTimer !== null) {
            clearTimeout(bdcTimeoutTimer);
            bdcTimeoutTimer = null;
          }
          bdcDone = true;
          if (settled) return;
          if (picked) {
            nomController?.abort();
            finishResolve(picked);
            return;
          }
          if (!nomStarted) {
            startNominatim();
            return;
          }
          if (nomDone) {
            finishResolve(buildCoordsFallback(lat, lon));
          }
        },
        () => {
          if (bdcTimeoutTimer !== null) {
            clearTimeout(bdcTimeoutTimer);
            bdcTimeoutTimer = null;
          }
          bdcDone = true;
          if (settled) return;
          if (!nomStarted) {
            startNominatim();
            return;
          }
          if (nomDone) {
            finishResolve(buildCoordsFallback(lat, lon));
          }
        },
      );
  });
}
