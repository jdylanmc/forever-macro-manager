import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import {
  buildCoverage, buildCredits, buildLibrary, generate, validateCatalog,
} from './build-macro-library.mjs';

const original = readFileSync(new URL('../docs/macros/catalog.json', import.meta.url), 'utf8');
const catalog = JSON.parse(original);

test('all 730 source entries round-trip into Lua without deduplicating or changing bodies', () => {
  const lua = buildLibrary(catalog);
  const emitted = field => [...lua.matchAll(new RegExp(`^\\t{4}${field} = (.*),$`, 'gm'))]
    .map(match => JSON.parse(match[1]));
  for (const field of ['id', 'category', 'title', 'description', 'body', 'source']) {
    assert.deepEqual(emitted(field), catalog.macros.map(macro => macro[field]), field);
  }
  const coverage = JSON.parse(buildCoverage(catalog, original));
  assert.equal(coverage.entries, 730);
  assert.deepEqual(coverage.classes, {
    DRUID: 78, HUNTER: 85, MAGE: 83, PALADIN: 80, PRIEST: 81,
    ROGUE: 83, SHAMAN: 78, WARLOCK: 82, WARRIOR: 80,
  });
  assert.equal(coverage.duplicateGroups, 7);
  assert.equal(coverage.duplicateExtraEntries, 15);
  assert.equal(coverage.sourceEntries.length, 730);
  assert.deepEqual(coverage.over255Bytes, []);
  assert.deepEqual(coverage.nonCommandLines, []);
  assert.equal(coverage.clickCommands.length, 3);
  assert.equal(coverage.equipmentPlaceholders.length, 9);
});

test('generation rejects missing entries, repeated source identities and lost attribution', () => {
  const cases = [
    copy => copy.macros.pop(),
    copy => { copy.macros[1] = structuredClone(copy.macros[0]); },
    copy => { copy.macros[0].class = 'MAGE'; },
    copy => { copy.macros[0].source = 'https://example.com/'; },
    copy => { copy.pages[0].sha256 = 'not a hash'; },
    copy => { copy.license = 'MIT'; },
    copy => { copy.macros[0].body = '/say invalid\u0000text'; },
  ];
  for (const change of cases) {
    const copy = structuredClone(catalog);
    change(copy);
    assert.throws(() => validateCatalog(copy));
  }
});

test('coverage digest is checkout-portable without ignoring catalog content changes', () => {
  const lf = original.replace(/\r\n/g, '\n');
  const crlf = lf.replace(/\n/g, '\r\n');
  assert.ok(buildCoverage(JSON.parse(lf), lf) === buildCoverage(JSON.parse(crlf), crlf),
    'LF and CRLF checkouts must generate identical coverage');
  const changed = structuredClone(catalog);
  changed.macros[0].body += '\n/say changed';
  const before = JSON.parse(buildCoverage(catalog, lf));
  const after = JSON.parse(buildCoverage(changed, JSON.stringify(changed)));
  assert.notEqual(after.catalogSha256, before.catalogSha256);
  assert.notEqual(after.sourceEntries[0].bodySha256, before.sourceEntries[0].bodySha256);
});

test('source strings stay quoted data, including Lua delimiters, markup and slashes', () => {
  const copy = structuredClone(catalog);
  const sample = '/say "quoted" \\\\ ]] ]=] |Hlink|h\n/say literal';
  copy.macros[0].body = sample;
  const lua = buildLibrary(copy);
  const first = lua.match(/^\t{4}body = (.*),$/m);
  assert.equal(JSON.parse(first[1]), sample);
  assert.ok(lua.includes(`body = ${JSON.stringify(sample)},`));
});

test('the requested Cat to Prowl sample preserves the source non-toggle guards', () => {
  const cat = catalog.macros.find(macro => macro.source
    === 'https://classicwowforever.com/macros/druid/#feral-prowl');
  assert.equal(cat.body,
    '#showtooltip Prowl\n/dismount\n/cast [noform:3] Cat Form\n/cast [form:3,nostealth,nocombat] Prowl');
  assert.doesNotMatch(cat.body, /\/cancelform/);
});

test('packaged credits retain author, license, adaptation disclosure and all nine page links', () => {
  const credits = buildCredits(catalog);
  assert.match(credits, /Classic WoW Forever/);
  assert.match(credits, /https:\/\/creativecommons.org\/licenses\/by\/4.0\//);
  assert.match(credits, /no source macro bodies were modified/);
  for (const page of catalog.pages) assert.ok(credits.includes(page.url));
});

test('generated library, coverage ledger and packaged credits are current offline', () => {
  generate(true);
});
