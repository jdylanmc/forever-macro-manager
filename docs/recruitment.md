# Guild recruitment

## Send once

Save this short macro on an action bar and press it yourself:

```text
/fmmrecruit
```

Each activation attempts at most one **complete** message to literal local
channel **1**, whatever its current name. Check `/chatlist` before using it.
This feature does not search for General, join channels, or fall back to another
destination. An absent channel or API produces an explicit local error.

The slash command uses a session-local shuffled bag. Every
configured entry gets one attempt before the next shuffle. Identical entries
are separate slots and may produce identical text within a cycle; the last
message of one cycle can also be the first of the next. Reloading starts a new
cycle. A synchronous send exception consumes that slot and reports the error;
there is no retry or queue. Missing channels/APIs do not consume a slot.

## Edit messages

- Use `/fmmrecruit settings`, or open
  **FMM Recruitment** in the game's AddOns settings.
- `/fmm` and the macro window's **Custom** tab also have a
  **Guild Recruitment — edit messages** button.
- Each stacked card edits one message. Scroll to reach other cards; **Add
  message** creates a blank draft and focuses its editor. **Delete** removes
  that card and its saved message immediately. Delete every saved message to
  keep an intentionally empty, disabled pool.
- Each message must be valid UTF-8 plain text, **1–255 bytes**, not
  whitespace-only. The live counter counts bytes, not letters. No control
  characters, newlines or `|` markup. Pasted newlines stay in that card and
  produce an error; they never create additional messages. Nothing is shortened.
  Bracketed item names remain ordinary text, not item links.
- Every valid edit saves immediately, account-wide, and resets the shuffle.
  Each card shows its own saved state or validation error. An invalid edit
  leaves that card's last valid saved message in the sending pool and does not
  block valid edits in other cards. A new blank or invalid draft is not saved.
- Closing/reopening settings retains drafts and scroll position for this UI
  session, but clears keyboard focus. A UI reload discards invalid drafts;
  saved messages remain. There is no closing-time save and no Save button.
  Opening, editing, adding and deleting never send chat.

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
truncation, retries or delayed sends. The Recruitment Titan entry has been
removed; settings and the macro entry remain available, with or without Titan.
An old Recruitment entry may remain in Titan's saved plugin configuration;
it no longer registers or sends. This update does not edit Titan's saved settings.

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

1. With Titan installed, reload and confirm no active Recruitment entry is
   registered. Confirm `/fmmrecruit settings` opens the editor without sending.
   Press the short macro indoors and outdoors; confirm one complete message
   goes to channel 1 per activation.
2. Press the short macro yourself. With three distinct edited
   messages, observe all three once before a new cycle. Confirm no automatic
   sends after saving, zoning, events or reload.
3. Join or reorder channels so channel 1 has a different name. Confirm only
   literal 1 is used. Leave channel 1 and verify an explicit error, no fallback.
4. Edit a card, reload, and log into another character. Confirm the valid edit
   persists; delete all cards/reload and confirm defaults are not restored.
5. Disable Titan, reload, and confirm macro/configuration still work.
6. Try an overlength multibyte message, a blank draft, pasted newlines and `|`
   markup. Verify per-card errors and byte counts, unchanged last valid saved
   text, and independent autosaving in another card without any sends.
7. Check card wrapping (including long unbroken tokens), mouse/keyboard scrolling
   and caret visibility at your UI scale. Add/Delete cards above and below the
   focused editor, resize, and close/reopen settings; confirm focus clears only
   when appropriate and drafts/scroll survive reopening. Verify native hardware restrictions
   and any synchronous rejection surface without retry; confirm actual chat
   receipt separately, not from the local submission notice.
