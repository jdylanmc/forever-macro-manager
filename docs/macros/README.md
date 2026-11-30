# Offline class macro catalog

`catalog.json` preserves all **730** entries extracted from the nine class
pages at <https://classicwowforever.com/macros/> on 2026-11-29. Each entry keeps
its class, source anchor, category, title, description and exact macro body.
Page metadata records retrieval status, source HTML SHA256 and extracted count.
The source HTML was collected and independently counted before this snapshot
was accepted; CI does not fetch the website.
The HTML snapshots themselves are not bundled; each page's `snapshot` value
retains its original collection filename, not a required repository/runtime file.

The catalog is **CC BY 4.0**, attributed to **Classic WoW Forever**.
See [packaged credits](../../MACRO-LIBRARY-CREDITS.md). Code, General reference
and profession samples are separately MIT-licensed. Source descriptions and
bodies were not rewritten; the adaptations are JSON extraction and Lua packaging.

The separately authored profession samples cover the twelve trades and Forever's
Camping system, with Tanning under Skinning and Find Fish/Bait and Tackle under
Fishing. Coverage/names were checked against Classic WoW Forever's
[profession index](https://classicwowforever.com/professions/),
[Camping](https://classicwowforever.com/professions/camping/),
[Skinning](https://classicwowforever.com/professions/skinning/) and
[Fishing](https://classicwowforever.com/professions/fishing/) guides.

Evidence checked on 2026-11-29 (Classic WoW Forever, CC BY 4.0):

- Camping's introduction identifies a shared campsite system, with Cooking
  building the fire; its "Solo questing" setup names Basic Campfire.
  The Camping group therefore offers Basic Campfire, not an invented
  `/cast Camping` profession window.
- Skinning's "What changed from Classic" section identifies Tanning as the
  crafting window supplied with Skinning.
- Fishing's "What changed from Classic" section identifies Bait and Tackle as
  its crafting window, and Find Fish as minimap pool tracking.

These guide statements establish the names and grouping; the independently
authored `/cast` samples have not been exercised in game.

## Coverage and generation

```text
npm run library:build
npm run library:check
node --test scripts/build-macro-library.test.mjs
```

Generation is deterministic and offline, using only Node built-ins. It quotes
all imported strings as Lua data; it never evaluates source bodies or performs
network requests. The runtime only renders those strings and passes an explicit
user-selected insertion payload to Blizzard's native editbox.

`coverage.json` records the catalog hash, per-class counts, every source
identity/body hash, duplicate groups, size audit and constructs needing attention.
The catalog hash uses UTF-8 JSON with physical CRLF line endings normalized to
LF, matching Git's stored catalog on every checkout platform. This does not
normalize the parsed macro bodies: their per-entry hashes retain exact bytes.
Source HTML hashes retain the original retrieved bytes.
Generated Lua preserves all entries in source order. The seven exact-body
duplicate groups account for fifteen additional source entries; **none are
deduplicated**. All source bodies are within 255 UTF-8 bytes. Insertion still
checks the actual native editor's letter/byte headroom, including the draft.

Counts: Druid 78, Hunter 85, Mage 83, Paladin 80, Priest 81, Rogue 83,
Shaman 78, Warlock 82, Warrior 80.

An intentional catalog update must preserve source attribution and document its
new page hashes/counts. Review the diff before regenerating; structural coverage
does not establish that each spell or tactic works in the live client.

## Cat Form → Prowl

The [source card](https://classicwowforever.com/macros/druid/#feral-prowl) provides:

```text
#showtooltip Prowl
/dismount
/cast [noform:3] Cat Form
/cast [form:3,nostealth,nocombat] Prowl
```

The source describes entering Cat Form, then pressing again after the global
cooldown to Prowl. The second press cannot toggle Cat Form off: `[noform:3]`
is false in form 3. Once stealthed, `nostealth` also blocks the Prowl line.
The guard is crucial; an unconditional `/cast Cat Form` can toggle the form.
This interpretation uses the source card plus the
[form/stealth condition contract](https://warcraft.wiki.gg/wiki/Macro_conditionals)
and [secure command semantics](https://warcraft.wiki.gg/wiki/Secure_command_options).
It does not simulate or claim a successful game cast.

**Form 3 is a source assumption, not universal form discovery.** Both occurrences
must match the character's Cat Form index. Combat prevents Prowl; learned spells,
resources and cooldowns still apply. The addon neither executes this macro nor
changes its body. The supplied source example is preserved exactly.

## Compatibility attention, not silently excluded entries

- Nine equipment-swap cards contain names such as `Main-Hand Name`,
  `One-Hand Name`, `Shield Name` or `Two-Hander Name`. These are intentionally
  editable templates, not known equipped items. Their exact URLs appear in
  `coverage.json` under `equipmentPlaceholders`.
- Rogue
  [Weapon poisons](https://classicwowforever.com/macros/rogue/#class-wide-poison),
  [Sharpening stones](https://classicwowforever.com/macros/rogue/#class-wide-sharpening-stones)
  and [PvP poisons](https://classicwowforever.com/macros/rogue/#pvp-pvp-poisons)
  contain `/click StaticPopup1Button1`. Popup-click compatibility is unverified;
  these three complete source entries remain present, unchanged. No claim is made
  that protected popup actions work on this build.
- The source publisher does not claim live Forever testing. The import is
  source coverage, not an endorsement of all tactics, conditional availability,
  learned talents, localized spell names or item choices. No actual incompatible
  spell has been established by this import's structural checks.
- The requested
  [Reddit discussion](https://www.reddit.com/r/classicwow/comments/1qiyfo4/what_are_some_of_the_most_useful_macros_you_know/)
  was inaccessible (public JSON 403, old Reddit login, standard page challenge;
  RSS 404). **Zero Reddit entries were imported**; no thread content was inferred.

Credits and these source limits stay in repository/package documentation, not
walls of text in the in-game reference.
