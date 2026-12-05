# Guild recruitment

## Send once

Click the independent **Recruitment** Titan Panel entry with the left mouse
button. Or save this short macro on an action bar and press it yourself:

```text
/fmmrecruit
```

Each activation attempts at most one **complete** message to literal local
channel **1**, whatever its current name. Check `/chatlist` before using it.
This feature does not search for General, join channels, or fall back to another
destination. An absent channel or API produces an explicit local error.

The Titan entry and slash command share a session-local shuffled bag. Every
configured entry gets one attempt before the next shuffle. Identical entries
are separate slots and may produce identical text within a cycle; the last
message of one cycle can also be the first of the next. Reloading starts a new
cycle. A synchronous send exception consumes that slot and reports the error;
there is no retry or queue. Missing channels/APIs do not consume a slot.

## Edit messages

- Right-click **Recruitment**, use `/fmmrecruit settings`, or open
  **FMM Recruitment** in the game's AddOns settings.
- `/fmm` and the macro window's **Custom** tab also have a
  **Guild Recruitment — edit messages** button.
- Put one message per line. Each must be valid UTF-8 plain text, **1–255
  bytes**, not whitespace-only. No blank lines, control characters or `|`
  markup. Bracketed item names remain ordinary text, not item links.
- Click **Save message pool** to replace the entire pool account-wide.
  Invalid input leaves the saved pool unchanged and shows an error.
  Clear the editor and Save to keep an intentionally empty, disabled pool.
- **Reload saved** or closing/reopening settings discards unsaved edits.
  No closing-time autosave. Neither configuration action sends chat.

Messages live in `ForeverMacroManagerDB.recruitment`, the existing account-wide
SavedVariables file. The twelve supplied defaults are installed only when that
field is absent, never when the pool is deliberately empty or invalid. The
approved defaults omit “ immediately” from message 6 and “pygmy ” from message 7;
all other supplied bytes are preserved. No restore-defaults action silently
replaces your edits. Saving resets rotation; direct saved-table changes are also
validated and detected before the next attempt.

## Native limits and evidence

Chat requires a real hardware activation. Do not invoke this from timers,
events or automated macros. There are no automatic broadcasts, splitting,
truncation, retries or delayed sends. Titan is optional: settings and the macro
entry remain available without it.

The native chat API is restricted and has **no documented delivery result**.
The local “submitted” notice means only that the call returned without a
synchronous exception. Server throttling, channel moderation, permission,
hardware restrictions and later errors can still prevent delivery. This addon
does not bypass native policy or infer delivery from an API return value.

Source inspection, pinned to
[`Gethe/wow-ui-source@e52e9b10ac9a55e7e3a7956f407da0872bf8a922`](https://github.com/Gethe/wow-ui-source/tree/e52e9b10ac9a55e7e3a7956f407da0872bf8a922):

- [`ChatInfoDocumentation.lua`](https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua):
  `SendChatMessage` has `HasRestrictions`, `RestrictedForMacroChatMessages`
  and no documented return values.
- [`ChatFrameEditBox.lua`, lines 30–37 and 316–319](https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameEditBox.lua):
  native channel resolution and numeric `CHANNEL` target.
- [`ChatFrameEditBox.xml`](https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_ChatFrameBase/Mainline/ChatFrameEditBox.xml):
  native editor uses `visibleBytes="255"`, `bytes="1280"` and
  `invisibleBytes="1023"`. This feature accepts plain text only and
  conservatively caps its full UTF-8 byte length at 255; these editor settings
  do not establish general linked-text byte semantics.
- [Warcraft Wiki: `C_ChatInfo.SendChatMessage`](https://warcraft.wiki.gg/wiki/API_C_ChatInfo.SendChatMessage)
  documents hardware requirements for `CHANNEL` indoors and outdoors.

Source inspection and mocked behavioral tests are **not** native execution or
server-delivery proof.

## In-game acceptance still required

1. With Titan installed, enable/position Recruitment independently. Confirm
   left-click sends exactly one complete message to channel 1, indoors and
   outdoors; confirm right-click only opens settings.
2. Press the short macro between Titan clicks. With three distinct edited
   messages, observe all three once before a new cycle. Confirm no automatic
   sends after saving, zoning, events or reload.
3. Join or reorder channels so channel 1 has a different name. Confirm only
   literal 1 is used. Leave channel 1 and verify an explicit error, no fallback.
4. Save edits, reload, and log into another character. Confirm the same pool
   persists; clear/Save/reload and confirm defaults are not restored.
5. Disable Titan, reload, and confirm macro/configuration still work.
6. Try an overlength multibyte line, a blank line and `|` markup. Verify Save
   refuses without changing the pool or sending anything.
7. Check long-line wrapping, mouse/keyboard scrolling and caret visibility in
   the settings editor at your UI scale. Verify native hardware restrictions
   and any synchronous rejection surface without retry; confirm actual chat
   receipt separately, not from the local submission notice.
