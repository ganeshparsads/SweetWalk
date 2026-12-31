// Everything the runner writes on a receipt has to be something the phone can say in every language it speaks: a line of `says` in shared/runner.json, or one the phone has had for longer.
import { readFileSync } from 'node:fs';

const file = path => readFileSync(new URL(`../${path}`, import.meta.url), 'utf8'), { says } = JSON.parse(file('shared/runner.json'));
/** The names, prices and counts the lines in the contract are written with. Any others may stand there. */
const FOR_EXAMPLE = [['luckyfold.example', "[^ ]+(?: website)?|something that isn't a website"], ['Folding night|something else(?! somewhere)|dumplings', '.+'], ['second', 'second|third|fourth|fifth|sixth|further'], ['\\$9\\.50', '\\$\\d+\\.\\d\\d'], ['(?<=for )2', '\\d+']];
const plain = s => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
const known = [...says.did, ...says.why].map(line => {
  let pattern = '', rest = line; const parts = new RegExp(FOR_EXAMPLE.map(([word]) => `(${word})`).join('|'));
  for (let m; (m = parts.exec(rest)); rest = rest.slice(m.index + m[0].length)) pattern += `${plain(rest.slice(0, m.index))}(?:${FOR_EXAMPLE[m.slice(1).findIndex(Boolean)][1]})`;
  return new RegExp(`^${pattern}${plain(rest)}$`);
});
const phone = [...file('ios/SweetWalkKit/Sources/SweetWalkCore/Spanish.swift').matchAll(/"((?:[^"\\]|\\.)*)": "/g)].map(([, line]) => line).filter(line => /[a-z]{3}/i.test(line.replaceAll('%', ''))).map(line => new RegExp(`^${line.split('%').map(plain).join('.+')}$`));
// What the weather measured gets a sentence of its own on the phone, in both languages. The pattern is read from the phone's code, so it's always the one that's really used.
const measured = new RegExp(`^${/\.wholeMatch\(of: \/(\(Chance of rain.*?)\/\) else/.exec(file('ios/SweetWalkKit/Sources/SweetWalkCore/Words.swift'))[1]}$`);

/** The lines on a receipt nobody has agreed on. More than one reason is said one after another, a warning has the name the weather service gives it, and "the runner" is "your helper" on the phone, which has a word for a percent sign that belongs to the line. */
const agreed = line => measured.test(line) || [...known, ...phone].some(k => k.test(line.replace('the runner', 'your helper').replace('%', 'percent'))) || /^[\w ]+ in effect$/.test(line);
export const unsaid = errands => errands.flatMap(e => [e.did, ...(e.why === undefined || agreed(e.why) ? [] : e.why.split('. '))]).filter(line => !agreed(line));
