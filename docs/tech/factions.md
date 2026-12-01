# Tech — Factions & Gods (planned architecture)

_Copied from the 3D project on 2026-12-01; engine-agnostic, applies unchanged in 2D._

_Implementation notes. Agents keep this in sync with the code and may edit it freely. Design intent: `docs/design/factions.md`._

**Status: not built yet.** This is the planned architecture. Update it as the system gets implemented.

## Data architecture

Everything about a god lives in data. The favor system code never references a specific god by name.

**`GodDefinition`** (custom `Resource`, one `.tres` per god in `resources/gods/`):

- `id: StringName` (e.g. `&"perun"`), `display_name`, `domain_description`
- `icon`, `omen_set` (references to omen effects/sounds)
- `shrine_scene: PackedScene` (shrine variant)
- `tier_thresholds` (or use shared defaults)
- `standing_rules: Array[StandingRule]` — action id → standing delta (covers valued/hated actions and shrine interactions)
- `quests: Array[QuestDefinition]`
- `passive_boons: Array[BoonDefinition]` (with the tier each unlocks at)
- `active_ability: AbilityDefinition`
- `curse: CurseDefinition`
- `minion_spawn_table: SpawnTable`
- `wrath_events: Array[EventDefinition]`
- `avatar_scene: PackedScene` (physical form boss)
- `perma_boon: BoonDefinition` (granted when the god is destroyed)
- `destroyable: bool` (true for gods; the Church may differ)

**`PantheonDefinition`** (one `.tres`): list of gods + the relationship matrix.

**`FavorManager`** (autoload singleton):
- Holds standing per god id; saves/loads it.
- Single entry point: `report_action(action_id: StringName, context: Dictionary)` — gameplay code only reports **what happened** (e.g. `&"shrine_destroyed"`, `&"fled_combat"`); the manager looks up which gods care via their `standing_rules`.
- Applies relationship ripple, checks tier changes, emits signals: `standing_changed(god_id, old, new)`, `tier_changed(god_id, old_tier, new_tier)`.
- Applies slow **decay** toward 0 on a timer.
- Tracks **destroyed gods**: `destroy_god(god_id)` grants the perma-boon and Church favor, removes the god from the relationship web, and emits `god_destroyed(god_id)`. Destroyed state is saved.
- Omen, boon, curse, minion and avatar systems **listen to signals**; they don't poll.

**Factions:** the system is generalized to factions. Suggested structure:
- **`FactionDefinition`** (base `Resource`): id, name, standing rules, quests, relationships, hostility threshold, member spawn tables, decay rate.
- **`GodDefinition`** extends `FactionDefinition`: adds omens, boons, curse, wrath events, avatar, perma-boon, shrine.
- **`FavorManager`** becomes (or is renamed) **`FactionManager`** and tracks standing for every faction.
- AI asks one question when it sees the player: `FactionManager.is_hostile(faction_id)`.
- The Church, army, industrialists etc. are plain `FactionDefinition`s, possibly with their own extensions later.

**Adding a new god =** new `GodDefinition.tres` + add to `PantheonDefinition` (with relationship values) + shrine/minion/avatar scenes + omen assets. No changes to `FavorManager`.
