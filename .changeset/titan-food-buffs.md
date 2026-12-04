---
"forever-macro-manager": minor
---

Add a separate Food Buffs Titan entry with saved food priorities and `xN (Y) [m:ss]` or `[No buff]` status. Pick supported foods from inventory; counts include only selected foods, and timers track their granted Well Fed effects. Prevent consumption while a matching buff is active by default, with an option to allow intentional refreshes. Keep the countdown running in combat and show `[Unavailable]` when aura status cannot be read. Coalesce inventory and aura event bursts, ignoring unrelated item-data updates, while keeping clicks and configuration immediate. Existing Food and Water entries stay unchanged.
