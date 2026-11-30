import assert from 'node:assert/strict';
import { test } from 'node:test';
import recipes from './original-recipes.mjs';
import { buildCoverage, buildRecipes, generate, validateRecipes } from './build-original-recipes.mjs';

// Independently inventoried example starts in the pinned README, not macro text.
const inventory = {
  GENERAL: [102, 1882, 1895, 1907, 1919, 1935, 1946, 1957, 1969, 1980, 1992, 2003, 2013, 2023],
  DRUID: [129, 141, 152, 163, 174, 185, 196, 207, 218, 229, 240, 251, 262, 273, 284, 296, 308, 320, 331],
  HUNTER: [357, 369, 381, 393, 404, 416, 431, 446, 461, 472, 483, 494, 507, 519, 530, 542],
  MAGE: [568, 579, 590, 602, 614, 625, 639, 650, 661],
  PALADIN: [686, 700, 711, 722, 733, 744, 755, 766, 777, 789, 800, 811, 822, 833],
  PRIEST: [860, 871, 882, 893, 904, 915, 926, 937, 948, 959, 970, 981, 992, 1003, 1014, 1025, 1036, 1047, 1058, 1069],
  ROGUE: [1094, 1106, 1118, 1130, 1141, 1154, 1166, 1177, 1188, 1199, 1213, 1225, 1237, 1248, 1261],
  SHAMAN: [1286, 1297, 1308, 1319, 1330, 1342, 1355, 1366, 1377],
  WARLOCK: [1403, 1414, 1425, 1436, 1447, 1459, 1470, 1481, 1492, 1503, 1516, 1527],
  WARRIOR: [1552, 1564, 1576, 1588, 1600, 1612, 1624, 1635, 1647, 1659, 1671, 1683, 1695, 1707, 1719, 1731, 1743, 1755, 1767, 1779, 1791, 1803, 1815, 1825, 1836, 1847, 1859],
  Fishing: [2047, 2076],
  Herbalism: [2065],
  Camping: [2099, 2113, 2113, 2113],
};

// Bounded native contract model: STOPMACRO parses conditions; ordinary FOLLOW
// forwards its trimmed argument literally (pinned SlashCommands.lua:908–910).
function executeFollowRecipe(body, focus) {
  const world = { selected: 'Enemy', following: 'Previous ally', followCalls: [] };
  const conditions = { exists: Boolean(focus), help: focus?.help ?? false, dead: focus?.dead ?? false };
  for (const line of body.split('\n')) {
    if (line.startsWith('#')) continue;
    const [, command, argument = ''] = line.match(/^\/(\w+)(?:\s+(.*))?$/);
    if (command === 'stopmacro') {
      const groups = [...argument.matchAll(/\[([^\]]+)\]/g)];
      const stop = groups.length === 0 || groups.some(([, group]) =>
        group.split(',').every(condition => {
          if (condition === '@focus') return true;
          const negate = condition.startsWith('no');
          const name = negate ? condition.slice(2) : condition;
          assert.ok(Object.hasOwn(conditions, name), `Unmodeled guard: ${condition}`);
          return negate ? !conditions[name] : conditions[name];
        }));
      if (stop) break;
    } else {
      assert.equal(command, 'follow', 'Only FOLLOW may perform an action in this recipe');
      world.followCalls.push(argument.trim());
      if (argument.trim() === 'focus' && focus) world.following = focus.name;
    }
  }
  return world;
}

for (const [scenario, focus, expectedCalls, expectedFollowing] of [
  ['living friendly focus', { name: 'Ally', help: true, dead: false }, ['focus'], 'Ally'],
  ['absent focus', undefined, [], 'Previous ally'],
  ['nonfriendly focus', { name: 'Hostile', help: false, dead: false }, [], 'Previous ally'],
  ['dead friendly focus', { name: 'Dead ally', help: true, dead: true }, [], 'Previous ally'],
]) {
  test(`focus follow honors the native argument/guard contract for ${scenario}`, () => {
    const recipe = recipes.find(entry => entry.id === 'general-follow-a-chosen-ally');
    const world = executeFollowRecipe(recipe.body, focus);
    assert.deepEqual(world.followCalls, expectedCalls);
    assert.equal(world.following, expectedFollowing);
    assert.equal(world.selected, 'Enemy');
  });
}

test('every inventoried example retains its Custom grouping, body and explanation', () => {
  const lua = buildRecipes();
  for (const [group, lines] of Object.entries(inventory)) {
    const entries = recipes.filter(entry => entry.group === group);
    assert.deepEqual(entries.map(entry => entry.line), lines, group);
    const section = lua.split(`\t[${JSON.stringify(group)}] = {`)[1].split('\n\t},')[0];
    for (const key of ['id', 'title', 'description', 'body']) {
      const emitted = [...section.matchAll(new RegExp(`^\\t{3}${key} = (.*),$`, 'gm'))]
        .map(match => JSON.parse(match[1]));
      assert.deepEqual(emitted, entries.map(entry => entry[key]), `${group}.${key}`);
    }
    const coverage = buildCoverage();
    for (const entry of entries) {
      assert.ok(coverage.includes(`README.md#L${entry.line}`), entry.id);
      assert.ok(coverage.includes(`\`${entry.id}\``), entry.id);
      assert.ok(coverage.includes(`| Custom / ${group === 'GENERAL' ? 'General' : group} |`), entry.id);
    }
  }
  assert.ok(buildCoverage().includes('README.md#L2093'), 'camping basics is explicitly mapped');
});

test('only the camp-item paragraph expands to multiple cards, with each item explicitly covered', () => {
  const duplicateLines = Object.entries(Object.groupBy(recipes, entry => entry.line))
    .filter(([, entries]) => entries.length > 1);
  assert.deepEqual(duplicateLines.map(([line]) => Number(line)), [2113]);
  assert.deepEqual(duplicateLines[0][1].map(entry => entry.body.split('\n').at(-1)),
    ['/use Reagent Bot', '/use Camp Tent', '/use Mana Well']);
});

test('generation rejects unsafe commands, malformed identities and oversized bodies instead of truncating', () => {
  for (const change of [
    copy => { copy[0].body = '/run CastSpellByName("Heal")'; },
    copy => { copy[0].body = '/click StaticPopup1Button1'; },
    copy => { copy[0].body = '/fmm-unimplemented'; },
    copy => { copy[0].body = '/cast Spell\nnot a command'; },
    copy => { copy[0].body = `/party ${'é'.repeat(125)}`; },
    copy => { copy[0].description = ''; },
    copy => { copy[0].body = '/party bad\u0000text'; },
    copy => { copy[0].group = 'MONK'; },
    copy => { copy[0].line = 0; },
    copy => { copy[1].id = copy[0].id; },
  ]) {
    const copy = structuredClone(recipes);
    change(copy);
    assert.throws(() => buildRecipes(copy));
  }
  const atLimit = structuredClone(recipes);
  atLimit[0].body = `/party ${'é'.repeat(124)}`;
  assert.equal(Buffer.byteLength(atLimit[0].body), 255);
  assert.doesNotThrow(() => validateRecipes(atLimit));
});

test('original generated Lua and per-example coverage stay current offline', () => {
  generate(true);
});
