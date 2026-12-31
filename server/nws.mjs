// Live US conditions from the National Weather Service. Any failure returns null, which judge() treats as unsafe.
const HEADERS = { 'user-agent': 'detour-weather-check', accept: 'application/geo+json' };

/** Long enough to get there and back. An alert for tonight doesn't keep anybody in this morning. The phone reckons with the same times. */
const OUT = 2 * 3600_000;

export function parse(alerts, hourly, at = Date.now()) {
  const hour = hourly.properties.periods.find(p => Date.parse(p.endTime) > at);
  if (!hour) return null;
  return {
    // One without a time counts as on, because nobody can tell that it isn't.
    alerts: alerts.features.map(f => f.properties).filter(p => !(Date.parse(p.onset ?? p.effective) >= at + OUT) && !(Date.parse(p.ends ?? p.expires) <= at)).map(p => ({ event: p.event, severity: p.severity })),
    tempF: hour.temperatureUnit === 'C' ? hour.temperature * 9 / 5 + 32 : hour.temperature,
    windMph: Math.max(...(String(hour.windSpeed).match(/\d+/g) ?? []).map(Number)),
    precipPct: hour.probabilityOfPrecipitation?.value,
  };
}

const AREA = /^-?\d{1,2}(\.\d{1,2})?,-?\d{1,3}(\.\d{1,2})?$/, MOST = 500;
/** Asks about one rounded area at a time, such as "45.52,-122.68". Anything else is nowhere, and nobody is asked.
 *  `zone` is the time zone it's in, such as "America/Los_Angeles", or null. A place whose calendar has its times in another one needs it (cards.mjs), and it never changes, so it's asked for once.
 *  `town` is the nearest one, such as { town: "Portland", state: "OR" }, or null. Square finds a restaurant by its street only when it hears the town (counter.mjs). At the edge of a big one it can be the next one over, and in another state too. `state` is the one the area itself is in, by its county. */
export function liveWeather(get = url => fetch(url, { headers: HEADERS, signal: AbortSignal.timeout(8000) })) {
  const json = async url => { const r = await get(url); if (!r.ok) throw new Error(`${r.status}`); return r.json(); }, known = new Map(), asking = new Map();
  /** Where an area is, as the service has it. */
  const grid = async point => {
    const { properties } = await json(`https://api.weather.gov/points/${point}`), zone = properties.timeZone, { city: town, state } = properties.relativeLocation?.properties ?? {}, there = typeof town === 'string' && /^[\p{L}.' -]{2,40}$/u.test(town) && /^[A-Z]{2}$/.test(state);
    if (typeof zone === 'string') { if (known.size >= MOST) known.delete(known.keys().next().value); known.set(point, { zone, town: there ? { town, state } : null, state: /\/([A-Z]{2})C\d{3}$/.exec(properties.county)?.[1] ?? (there ? state : null) }); } return properties;
  };
  /** One thing about where it is. Whoever asks while somebody else does waits for the same answer. */
  const about = what => async point => { if (!AREA.test(point ?? '')) return null; if (!known.has(point)) { if (!asking.has(point)) asking.set(point, grid(point).catch(() => {}).finally(() => asking.delete(point))); await asking.get(point); } return known.get(point)?.[what] ?? null; };
  return Object.assign(async point => {
    if (!AREA.test(point ?? '')) return null;
    try {
      const [alerts, { forecastHourly }] = await Promise.all([json(`https://api.weather.gov/alerts/active?point=${point}`), grid(point)]);
      return parse(alerts, await json(forecastHourly));
    } catch { return null; }
  }, { zone: about('zone'), town: about('town'), state: about('state') });
}
