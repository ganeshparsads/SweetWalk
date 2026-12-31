// Makes it another day for everything in this program. `LATER=400 node --import ./test/later.mjs --test …` runs tests as they'll run in 400 days.
const Real = Date, by = Number(process.env.LATER ?? 0) * 86_400_000;
globalThis.Date = class extends Real { constructor(...a) { a.length ? super(...a) : super(Real.now() + by); } static now() { return Real.now() + by; } };
