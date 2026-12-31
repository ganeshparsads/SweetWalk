// A browser for tests. It reads a page of ours, holds it to the policy that came with it, and runs its script.
// It only has what such a page may use. There's no way to turn text into elements, to keep anything or to open anything else, so a page that tries finds out right here. It also writes down what a screen reader would say.
// It can't tell how anything looks. For that somebody has to open the page in a real one.
import { createHash, webcrypto } from 'node:crypto';
import vm from 'node:vm';

const VOID = new Set(['meta', 'br', 'input', 'link', 'img']), RAW = new Set(['script', 'style', 'title', 'textarea']), ENTITIES = { amp: '&', lt: '<', gt: '>', quot: '"', '#39': "'" };
const plain = s => s.replace(/&(amp|lt|gt|quot|#39);/g, (_, name) => ENTITIES[name]), print = s => `'sha256-${createHash('sha256').update(s).digest('base64')}'`;
/** What a page can do with an element here. Whatever else it reaches for is an error with the name in it. */
const MAY = new Set(['textContent', 'hidden', 'disabled', 'value', 'className', 'lang', 'style', 'children', 'append', 'replaceChildren', 'setAttribute', 'addEventListener', 'focus']);
const only = (it, may, what) => new Proxy(it, {
  get: (o, k) => { if (typeof k === 'symbol' || may.has(k)) { const v = Reflect.get(o, k, o); return typeof v === 'function' ? v.bind(o) : v; } throw new Error(`The page reaches for ${what}.${k}`); },
  set: (o, k, v) => { if (!may.has(k)) throw new Error(`The page writes to ${what}.${String(k)}`); Reflect.set(o, k, v, o); return true; },
});

/** What there is on a page: elements with their attributes, and texts. */
class Node_ {
  constructor(page, tag, attributes = {}) { Object.assign(this, { page, tag, attributes, nodes: [], parent: null, heard: {}, style: {}, typed: null }); this.outside = only(this, MAY, tag); }
  get elements() { return this.nodes.filter(n => typeof n !== 'string'); }
  get children() { return this.elements.map(e => e.outside); }
  get all() { return this.elements.flatMap(e => [e, ...e.all]); }
  get textContent() { return this.nodes.map(n => typeof n === 'string' ? n : n.textContent).join(''); }
  set textContent(text) { this.replaceChildren(String(text)); }
  get hidden() { return 'hidden' in this.attributes; } set hidden(is) { this.#flag('hidden', is); }
  get disabled() { return 'disabled' in this.attributes; } set disabled(is) { this.#flag('disabled', is); }
  get className() { return this.attributes.class ?? ''; } set className(to) { this.setAttribute('class', to); }
  get lang() { return this.attributes.lang ?? ''; } set lang(to) { this.setAttribute('lang', to); }
  get value() { return this.tag === 'textarea' ? this.typed ?? this.textContent : this.attributes.value ?? ''; } set value(to) { this.typed = String(to); }
  #flag(name, is) { if (is) this.attributes[name] = ''; else delete this.attributes[name]; this.page.changed(); }
  setAttribute(name, to) { if (/^(on|style$|src|href$)/i.test(name)) throw new Error(`The page sets ${name}`); this.attributes[name] = String(to); this.page.changed(); }
  append(...some) { for (const one of some) { const it = this.page.inside.get(one); if (it) { if (it.parent) it.parent.nodes = it.parent.nodes.filter(n => n !== it); it.parent = this; this.nodes.push(it); } else if (typeof one === 'string') { if (one) this.nodes.push(one); } else throw new Error('Only elements and texts go into a page'); } this.page.changed(); }
  replaceChildren(...some) { for (const e of this.elements) e.parent = null; this.nodes = []; this.append(...some); }
  addEventListener(what, then) { (this.heard[what] ??= []).push(then); }
  focus() { if (!this.isShown || this.disabled || !(this.isControl || 'tabindex' in this.attributes)) throw new Error(`Nobody can be on ${this.tag} #${this.attributes.id ?? ''} now`); this.page.active = this; this.page.spoken.push(`On: ${this.name}`); }
  /** Whether it's on the page at all, for anybody. What's folded away isn't, but for its first line, and what's for a browser without scripts is only there in one. */
  get isShown() { return this.parent ? !this.hidden && !['script', 'style', 'title', 'meta', ...(this.page.scripting ? ['noscript'] : [])].includes(this.tag) && this.parent.isShown && !(this.parent.tag === 'details' && this.tag !== 'summary' && !('open' in this.parent.attributes)) : this === this.page.root; }
  get isControl() { return ['button', 'textarea', 'summary', 'input'].includes(this.tag) || (this.tag === 'a' && 'href' in this.attributes); }
  /** What somebody sees of it, or with `ears` what a screen reader says. */
  words(ears = false) { if (!this.isShown || (ears ? this.attributes['aria-hidden'] === 'true' : this.className === 'unseen')) return ''; return this.nodes.map(n => typeof n === 'string' ? n : n.words(ears)).join(['html', 'body', 'main', 'div', 'section', 'ol', 'li', 'svg', 'form', 'header', 'footer', 'details'].includes(this.tag) ? ' ' : '').replace(/\s+/g, ' ').trim(); }
  get name() { return this.words(true) || this.page.all.find(e => e.tag === 'label' && e.attributes.for === this.attributes.id)?.textContent || ''; }
}

/** Reads the page. Ours close whatever they open, and so does anything that's a mistake here. */
function read(page, html, scripting) {
  const root = new Node_(page, '#page'); let at = root; page.root = root;
  for (const [whole, end, tag, more, text] of html.matchAll(/<!doctype html>|<(\/?)([a-z][a-z\d]*)((?:\s+[a-zA-Z][\w:-]*(?:="[^"]*")?)*)\s*>|([^<]+)|</g)) {
    if (text !== undefined || whole === '<') { if (at.raw === undefined) at.nodes.push(plain(text ?? '<')); else at.raw += whole; continue; }
    if (at.raw !== undefined && !(end && tag === at.tag)) { at.raw += whole; continue; }
    if (!tag) continue;
    if (end) { if (at.raw !== undefined) { at.nodes = [['script', 'style', 'noscript'].includes(at.tag) ? at.raw : plain(at.raw)]; delete at.raw; } if (at.tag !== tag) throw new Error(`</${tag}> closes <${at.tag}>`); at = at.parent; continue; }
    const it = new Node_(page, tag, Object.fromEntries([...more.matchAll(/([a-zA-Z][\w:-]*)(?:="([^"]*)")?/g)].map(([, k, v]) => [k, plain(v ?? '')]))); it.parent = at; at.nodes.push(it); page.inside.set(it.outside, it);
    if (!VOID.has(tag)) { at = it; if (RAW.has(tag) || (tag === 'noscript' && scripting)) it.raw = ''; }
  }
  if (at !== root) throw new Error(`<${at.tag}> is never closed`);
}

/** Opens a page. `send` has a request answered, and `hurry` is how much faster a pause goes by than the page says. `clock` is how many milliseconds this browser's own clock is off, and one that isn't `patient` is older and can't say how long it waits. */
export async function visit(url, { send, headers = {}, hurry = 20, clock = 0, scripting = true, crypto = webcrypto, letters = true, patient = true } = {}) {
  const page = new Page(url), { origin } = new URL(url), r = await send(new Request(url, { headers })), html = await r.text(); Object.assign(page, { status: r.status, headers: r.headers, html, scripting, asked: [], spoken: [], active: null, fonts: [] }); if (r.status !== 200) return page;
  read(page, html, scripting); const policy = Object.fromEntries((r.headers.get('content-security-policy') ?? '').split(';').map(d => d.trim().split(/\s+/)).filter(([name]) => name).map(([name, ...rest]) => [name, rest]));
  const allowed = (kind, text) => (policy[kind] ?? policy['default-src'] ?? ["'unsafe-inline'"]).some(p => p === print(text) || p === "'unsafe-inline'");
  for (const e of page.all) {
    for (const name of Object.keys(e.attributes)) if (/^(on|style$)/i.test(name) || (name === 'src') || (name === 'href' && e.tag === 'link')) throw new Error(`The policy stops ${name} on ${e.tag}`);
    if (e.tag === 'style' && !allowed('style-src', e.textContent)) throw new Error('The policy stops the style');
  }
  page.style = page.all.filter(e => e.tag === 'style').map(e => e.textContent).join('\n'); page.changed(); if (!scripting) return page;
  const timers = new Set(), heard = {}, past = [], wait = (then, ms = 0, ...rest) => { const t = setTimeout(() => { timers.delete(t); if (!page.over) then(...rest); }, ms / hurry); timers.add(t); return t; };
  const never = name => ({ get() { throw new Error(`The page reaches for ${name}`); } }), location = Object.freeze({ pathname: new URL(url).pathname }), history = { state: null, pushState(state) { past.push(this.state); this.state = state; }, replaceState(state) { this.state = state; }, back() { if (!past.length) { page.left = true; return; } this.state = past.pop(); wait(() => heard.popstate?.forEach(f => f({ state: this.state }))); } };
  Object.assign(page, { history, close() { page.over = true; for (const t of timers) clearTimeout(t); }, back: () => history.back() });
  const document = only({
    documentElement: page.all.find(e => e.tag === 'html').outside, getElementById: id => page.by(id)?.outside ?? null, fonts: { add: f => page.fonts.push(f) },
    createElement: tag => page.make(tag), createElementNS: (_, tag) => page.make(tag),
  }, new Set(['documentElement', 'getElementById', 'fonts', 'createElement', 'createElementNS']), 'document');
  const own = {
    document, location, history, crypto, TextEncoder, AbortSignal: patient ? AbortSignal : {}, Uint8Array, atob, btoa, setTimeout: wait, clearTimeout, scrollTo() {}, addEventListener: (what, then) => { (heard[what] ??= []).push(then); },
    Date: class extends Date { static now() { return Date.now() + clock; } },
    ...(letters && { FontFace: class { constructor(name, bytes, is) { Object.assign(this, { name, bytes, is }); } async load() { return this; } } }),
    // Only its own address, and never with anything that says who this is. What a page can't say about itself is added here, as in any browser.
    fetch: async (to, { headers: more = {}, body, method = 'GET', credentials, mode, signal } = {}) => {
      const where = new URL(to, url); if (where.origin !== origin || !policy['connect-src']?.includes("'self'")) throw new TypeError(`The policy stops ${where}`); if (credentials !== 'omit') throw new Error('It would send cookies along');
      const request = new Request(where, { method, body, signal, headers: { ...headers, ...more, 'sec-fetch-site': 'same-origin', 'sec-fetch-mode': mode ?? 'cors', ...(method !== 'GET' && { origin }) } }); page.asked.push({ method, url: where.href, body }); return send(request);
    },
  };
  const sandbox = Object.defineProperties(own, Object.fromEntries(['localStorage', 'sessionStorage', 'indexedDB', 'caches', 'cookieStore', 'navigator', 'XMLHttpRequest', 'WebSocket', 'EventSource', 'Worker', 'SharedWorker', 'BroadcastChannel', 'open', 'eval', 'Function', 'postMessage', 'parent', 'top', 'opener'].map(name => [name, never(name)]))); vm.createContext(sandbox);
  for (const e of page.all.filter(e => e.tag === 'script')) { if ((e.attributes.type ?? 'text/javascript') !== 'text/javascript') continue; if (!allowed('script-src', e.textContent)) throw new Error('The policy stops the script'); vm.runInContext(e.textContent, sandbox); }
  await page.settled(); return page;
}

class Page {
  constructor(url) { this.url = url; this.inside = new Map(); this.known = new Map(); this.waits = null; }
  get all() { return this.root.all; }
  by(id) { return this.all.find(e => e.attributes.id === id); }
  make(tag) { const it = new Node_(this, tag); this.inside.set(it.outside, it); return it.outside; }
  /** A screen reader looks once everything that happens at the same moment has happened. It says what's new in a part that says so, if it knew that part before, and nothing it has said already. */
  changed() { this.waits ??= Promise.resolve().then(() => { this.waits = null; if (this.over || !this.root) return; const now = new Map(); for (const e of this.all) { const { role } = e.attributes; if (!['log', 'status'].includes(role) || !e.isShown) continue; const lines = role === 'log' ? e.all.filter(x => x.tag === 'li') : [e.words(true)], before = this.known.get(e); if (before) for (const one of lines) if (!before.includes(one)) { const text = typeof one === 'string' ? one : one.words(true); if (text) this.spoken.push(text); } now.set(e, lines); } this.known = now; }); }
  async settled() { for (let n = 0; n < 5; n++) await new Promise(ok => setImmediate(ok)); }
  /** Somebody clicks, or presses Return on it. A button in a form sends the form, and no page of ours may let it leave. */
  async click(e) {
    if (!e?.isShown || e.disabled) throw new Error('Nobody can click that'); this.active = e; const event = { stopped: false, preventDefault() { this.stopped = true; }, target: e.outside }; e.heard.click?.forEach(f => f(event));
    if (e.tag === 'summary') { const { attributes } = e.parent; if ('open' in attributes) delete attributes.open; else attributes.open = ''; }
    if (e.tag === 'button' && (e.attributes.type ?? 'submit') === 'submit') { let form = e.parent; while (form && form.tag !== 'form') form = form.parent; form?.heard.submit?.forEach(f => f(event)); if (form && !event.stopped) throw new Error('The form leaves the page'); }
    await this.settled();
  }
  async type(e, text) { if (!e?.isShown || e.disabled) throw new Error('Nobody can write there'); this.active = e; e.typed = text.slice(0, Number(e.attributes.maxlength ?? Infinity)); e.heard.input?.forEach(f => f({ target: e.outside })); await this.settled(); }
  /** A key, where they are. */
  async press(key, more = {}) { const event = { key, isComposing: false, stopped: false, preventDefault() { this.stopped = true; }, ...more }; this.active.heard.keydown?.forEach(f => f(event)); await this.settled(); return event.stopped; }
  /** Where Tab leads, one after the other. */
  get stops() { return this.all.filter(e => e.isControl && !e.disabled && e.isShown && e.attributes.tabindex !== '-1'); }
  /** Waits for something to be so. */
  async until(so, most = 20_000) { const end = performance.now() + most; while (!so()) { if (performance.now() > end) throw new Error(`It never came to that. The page says: ${this.root.words()}`); await new Promise(ok => setTimeout(ok, 5)); } await this.settled(); }
}
