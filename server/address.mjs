/** An address written the one way both the rules and the connection read it. IPv6 is written out in full, so its start can be compared. */
export function full(address) {
  const a = address.replace(/%.*$/, '');
  if (/^(\d{1,3}\.){3}\d{1,3}$/.test(a)) return a;
  const [left, right] = new URL(`http://[${a}]`).hostname.slice(1, -1).split('::').map(s => s.split(':').filter(Boolean));
  return [...left, ...Array(right ? 8 - left.length - right.length : 0).fill('0'), ...(right ?? [])].map(g => g.padStart(4, '0')).join(':');
}
/** Where somebody is, as far as an address says. At home, IPv6 gives everybody more addresses than anybody can count, and the first half is the same for all of them. */
export const network = address => full(address).split(':').slice(0, 4).join(':');
