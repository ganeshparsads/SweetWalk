// What a website asks of programs that visit it, as RFC 9309 has it: the lines for us if there are any, otherwise the lines for everyone.
export function welcome(text, name, path) {
  const groups = []; let naming = false;
  for (const raw of text.split(/\r\n|\r|\n/, 2000)) {
    const line = raw.split('#')[0], colon = line.indexOf(':');
    if (colon < 0) continue;
    const key = line.slice(0, colon).trim().toLowerCase(), value = line.slice(colon + 1).trim();
    if (key === 'user-agent') { if (!naming) groups.push({ names: [], lines: [] }); groups.at(-1).names.push(value.toLowerCase().split('/')[0]); naming = true; }
    else if (key === 'allow' || key === 'disallow') { naming = false; if (value) groups.at(-1)?.lines.push({ yes: key === 'allow', path: value }); }
  }
  const forUs = groups.filter(g => g.names.includes(name)), lines = (forUs.length ? forUs : groups.filter(g => g.names.includes('*'))).flatMap(g => g.lines);
  // The longest line that fits decides, and a tie goes to yes.
  return lines.filter(l => fits(l.path, path)).sort((a, b) => b.path.length - a.path.length || b.yes - a.yes)[0]?.yes ?? true;
}

/** `*` is anything and a `$` at the end is the end. Each piece is looked for once, so no pattern can be slow. */
function fits(pattern, path) {
  const ends = pattern.endsWith('$'), [first, ...rest] = (ends ? pattern.slice(0, -1) : pattern).split('*');
  if (!path.startsWith(first)) return false;
  if (!rest.length) return !ends || path === first;
  let at = first.length; const last = rest.pop();
  for (const piece of rest) { const found = path.indexOf(piece, at); if (found < 0) return false; at = found + piece.length; }
  return ends ? path.length - last.length >= at && path.endsWith(last) : path.indexOf(last, at) >= 0;
}
