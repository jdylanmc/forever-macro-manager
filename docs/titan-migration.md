# Doctor's Titan Extensions migration

Best Food, Best Water, Food Buffs and Spec Swapping now live in
[Doctor's Titan Extensions](https://github.com/jdylanmc/forever-titan-extensions)
(CurseForge project **1864223**). Macro Manager retains Best Bandage, recruitment,
announcements, the macro library/editor/icon tools and generic smart tooltips.

Install the new addon and update Macro Manager together. Enable both and log in
once on each character whose optional equipment-set mappings you want to copy.
The new addon imports missing account preference tables and this character's
gear mappings at login, after all enabled addons' saved variables have loaded.
Existing Doctor's settings win. Imported data is copied, never moved or shared.

Macro Manager does not wipe legacy food/water settings, buff selections, gear
mappings, ownership records or macro text. It no longer registers the moved
brokers, slash actions or maintains their generated blocks. Legacy helper macros
continue to refresh through Doctor's; the old internal broker identities remain
for Titan placement. Macro Manager alone leaves those macros unchanged, but
their saved item actions do not dynamically refresh.

The new addon cannot read a disabled addon's saved-variable files. If Doctor's
already has settings, enabling Macro Manager later will not overwrite them;
configure remaining preferences in `/dte`. No raw file editing is performed.

Do not coinstall an older Macro Manager: it still owns these features. Use one
food/water/bandage helper per macro. Edited/copied ownership blocks and mixed
helper macros are preserved for manual resolution. Generic `/fmm-smart-tooltip`
macros and bandage display remain Macro Manager's responsibility; Doctor's
decorates only food/water helper macros. Native combat/security checks remain.
