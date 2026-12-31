// Decides whether a walk is OK to take. Pure: conditions in, verdict out.
export const LIMITS = { minF: 20, maxF: 95, maxWindMph: 25, maxPrecipPct: 50 };
const SERIOUS = new Set(['Moderate', 'Severe', 'Extreme', 'Unknown']);
/** For boats, swimmers, crops and campfires. They say nothing about a walk down the street, and any alert that isn't here does. The phone has the same list, and shared/weather-cases.json keeps the two in step. */
export const ELSEWHERE = new Set([
  'Small Craft Advisory', 'Gale Warning', 'Gale Watch', 'Storm Warning', 'Storm Watch', 'Hurricane Force Wind Warning',
  'Hurricane Force Wind Watch', 'Hazardous Seas Warning', 'Hazardous Seas Watch', 'Heavy Freezing Spray Warning', 'Heavy Freezing Spray Watch', 'Freezing Spray Advisory',
  'Special Marine Warning', 'Marine Weather Statement', 'Low Water Advisory', 'Brisk Wind Advisory', 'Lake Wind Advisory', 'Rip Current Statement',
  'Beach Hazards Statement', 'Freeze Warning', 'Freeze Watch', 'Frost Advisory', 'Fire Weather Watch', 'Red Flag Warning',
]);

export function judge(conditions, limits = LIMITS) {
  const reasons = [];
  if (!conditions || !Array.isArray(conditions.alerts)) return { ok: false, reasons: ['Weather data is missing'] };
  for (const a of conditions.alerts) if (SERIOUS.has(a.severity ?? 'Unknown') && !ELSEWHERE.has(a.event)) reasons.push(`${a.event} in effect`);
  const need = (value, bad, label) => {
    if (!Number.isFinite(value)) reasons.push(`${label} is unknown`);
    else if (bad(value)) reasons.push(`${label} is ${value}`);
  };
  need(conditions.tempF, v => v < limits.minF || v > limits.maxF, 'Temperature (F)');
  need(conditions.windMph, v => v > limits.maxWindMph, 'Wind (mph)');
  need(conditions.precipPct, v => v > limits.maxPrecipPct, 'Chance of rain (%)');
  return { ok: reasons.length === 0, reasons };
}
