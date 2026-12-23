# Audio

Sound effects, music and ambience. There are no audio settings yet. Sound effects play on the Master bus; music on a `Music` bus and owls on an `OwlEcho` bus, both made at runtime by `MusicDirector` (the project has no bus layout file yet) and sent to Master.

## Files

| File | What |
|---|---|
| `scripts/audio/sound_pool.gd` | `SoundPool` (Node2D): a few reusable `AudioStreamPlayer2D`s (`voices` 6) |
| `scripts/audio/footstep_audio.gd` | `FootstepAudio` (a `SoundPool`): footsteps, landings and impacts for a `HumanoidRig`; the player's jump |
| `scripts/audio/combat_audio.gd` | `CombatAudio` (a `SoundPool`, node `CombatAudio` in the test level): sword swings, hits on bodies, grunts |
| `scripts/audio/music_director.gd` | `MusicDirector` (node `Music` in the test level): day/night music, combat music, owls, crickets |
| `scripts/audio/weather_audio.gd` | `WeatherAudio` (node `WeatherAudio` in the test level): rain and thunder |
| `scripts/ui/game_hud.gd` | Plays the item sound (see "Items") |
| `assets/audio/footsteps/footstep_grass_1..5.wav` | Grass footsteps |
| `assets/audio/footsteps/ground_impact.wav` | Landings and bodies slamming into the ground or a wall |
| `assets/audio/player/jump.wav` | The player's jump (32-bit float WAV) |
| `assets/audio/voice/grunt_1..9.wav` | Grunts of a body that is hit: cut from the user's `grunt.wav` (2026-12-06; one 11 s take of nine grunts, split at the silences with a 6 ms fade-in and 30 ms fade-out each) |
| `assets/audio/characters/poop_2.wav` | An NPC pooping (0.36 s; the user's `poop_2.wav`, 2026-12-06). Played by `Droppings` (see `characters.md` "Droppings") |
| `assets/audio/ui/item_equip.wav` | Taking loot, equipping |
| `assets/audio/ambience/crickets.wav` | Crickets (16 s) |
| `assets/audio/ambience/rain_loop.wav` | Rain (50 s, 24-bit stereo; quiet: about −41 dB RMS, peak 0.2). Imported with loop mode Forward (`edit/loop_mode=2`), so it loops whole |
| `assets/audio/ambience/thunder_crack.wav` | Thunder (14 s, float stereo; crack and long rumble, peak 0.27, about −38 dB RMS) |
| `assets/audio/combat/sword_swing.wav`, `splat_1.mp3`, `splat_2.mp3` | Sword swing; hits on bodies |
| `assets/audio/combat/stomp.wav` | A stomp landing (the user's, 24-bit stereo 44.1 kHz, 3.7 s; since 2026-12-22) |
| `assets/audio/music/overclear_woodland.mp3` | Day music ("Overclear Woodland") |
| `assets/audio/music/night_over_the_steppe.mp3` | Night music ("Night over the Steppe") |
| `assets/audio/music/blood_of_the_earth.mp3` | Combat music ("Blood of the Earth") |
| `assets/audio/ambience/owl_hoot.wav` | Owl hoot |
| `assets/audio/pickups/484344__inspectorj__bike-bell-ding-single-01-01.wav` | The coin ding. Freesound #484344 by InspectorJ (keep the file name for credits; InspectorJ's sounds are typically CC BY, so credit them in the game) |

## SoundPool

`play(stream, at, volume_db, pitch)` plays a sound at a world position using a free player, or else the one started longest ago. The players are positional, so sounds pan with the camera.

## Footsteps

- **Trigger:** the test level's `Footsteps` node (`FootstepAudio`) watches the player's rig (`watch(rig)`, the rig's `footstep` signal). `play_step(at, strength, volume_offset_db)` plays one step directly.
- **NPCs:** `NpcSpawner` (see `characters.md`) plays NPC steps through the same node with `play_step`, only when the foot is on screen (32 px slack), `footstep_volume_db` (−3) quieter. Off-screen NPCs stay silent, so their steps don't take the pool's voices from the player's.
- **Sound choice:** each step plays one of the five grass sounds at random, never the same one twice in a row, at pitch 0.9–1.1.
- **Volume:** set by the step's strength: `walk_volume_db` −14 at walking strength (0.4), up to `run_volume_db` −7 running (1.0). Softer steps (crouching) get quieter in proportion.

- **Impacts (`play_impact(at, strength, volume_offset_db)`):** `impact_sound` (`ground_impact.wav`) when a character lands (the rig's `landed`: a jump, a fall, a knockback landing; strength 0.25–1 by fall speed) or slams into something (`impacted`: knocked back into a wall, a ragdoll part hitting the ground or a wall). Volume −20 dB at strength 0 up to −5 dB at 1 (±1 dB); pitch 1.08 down to 0.86 by strength (×0.96–1.04). Impacts within `impact_gap` 0.06 s of the last play once, so a tumbling ragdoll doesn't stack them. `watch(rig)` connects both for the player; `NpcSpawner` plays NPCs' through `play_impact` like their steps (on screen only, −3 dB).
- **Jump (`play_jump(at, volume_offset_db)`):** `jump_sound` at `jump_volume_db` −9 (±1 dB) plus the offset, pitch 0.95–1.06, on `PlayerController.jumped` (emitted when a jump takes off): the player's, and since 2026-12-07 NPCs' too (`NpcSpawner`, on screen only, at `footstep_volume_db` −3 dB; their landings already played the ground impact the same way). Also on a stomp and a dodge.
- **Stomp landing (`play_stomp(at, strength)`):** since 2026-12-22 `stomp_sound` (`stomp.wav`) at `stomp_volume_db` −2 dB at full strength (down to `stomp_soft_db` 6 dB less for the weakest), pitch 0.95–1.05 (`stomp_sound_pitch`), instead of the impact sound (before: `impact_sound` `stomp_boost_db` +6 dB over a full impact, pitch 0.7–0.82, still used if `stomp_sound` is cleared).

## Items

`GameHud` plays `item_move_sound` (`item_equip.wav`, non-positional, `item_move_volume_db` −8, pitch 0.96–1.04) when an item goes from a loot list into the backpack (or straight onto the body), or onto the body from the backpack: `ItemHand.item_moved(from, to)` (slot kinds) with `from` LOOT or `to` EQUIPMENT, and Loot All once if it took anything. Drawing or stowing a hand item (quick slots, keys 1/2: sword, shield) plays it too, from `PlayerCombat.item_swapped` (the moment the hand reaches the pack; since 2026-12-06). `play_item_sound()` is public for this. `ItemHand` emits `item_moved` when a dropped stack is (at least partly) placed in another slot, when a loot row is double/Shift-clicked into the backpack, and when a double click equips or unequips. Moves within the backpack, unequipping and putting a stack back where it came from are silent.

## Pickups

`PickupDefinition`'s Sound group sets these; the gold coin uses the bell ding for both.
- **Collect:** `collect_sound` plays at `collect_volume_db` (−6).
- **Landing:** `land_sound` plays when a pickup lands from a hop (`Pickup.landed_speed`, read and cleared by `PickupManager` each frame).
  - It plays only if the pickup is on screen and the landing speed is at least `land_min_speed` (120 px/s), so small rebounds stay silent.
  - Volume: `land_volume_db` (−24) for a 300 px/s landing, quieter for slower ones (linear, down to 15%).
- **Pitch:** both use `sound_pitch` 0.96–1.04.
- **Pool:** the manager plays them through its own `SoundPool` child, `Sounds`.

## Combat sounds (`CombatAudio`)

The test level calls these from `PlayerCombat`'s signals (positional, through the pool's 6 voices).
- **Swing (`play_swing(at, heavy)`, on `swing_started`):** `sword_swing.wav` from the player's chest (90 px above the feet), at `swing_volume_db` −8 (heavy +2.5 dB) and pitch 0.92–1.12 (heavy 0.14 lower), ± `volume_jitter_db` 1.5 dB per swing.
- **Hit (`play_hit(at, strength)`, on `hit_landed`):** one of `hit_sounds` (the two splats), never the same twice in a row, at the hit point; −9 dB at strength 0 up to −3 dB at 1, ± 1.5 dB, pitch 0.9–1.1.
- **Block (`play_block(at, strength)`, a blow on a shield):** `block_sound` = `assets/audio/combat/impact_shield.wav` (the user's `impact_shield.aiff`, converted to 16-bit stereo 44.1 kHz WAV on 2026-12-07, since Godot doesn't import AIFF; 0.34 s) at pitch 0.92–1.08, −6 dB (strength 0) to 0 dB (1), ± 1.5 dB, at the shield. Both ways: the player's blade on an NPC's shield and an NPC's on his (`_on_blow_blocked`). (Until then a placeholder: `ground_impact.wav` pitched up.)
- **Shot (`play_shot(at)`, since 2026-12-09):** `shot_sound` = `assets/audio/combat/gunshot.wav` (the user's recording, replacing the earlier code-synthesized `revolver_shot.wav`, which is no longer used), at −2 dB ± 1.5, pitch 0.94–1.06, at the muzzle.
- **Bullet fly (`play_fly(muzzle, end)`, 2026-12-09):** only shots that miss (`struck` null: off screen or into terrain; since 2026-12-15 — every shot from a later 2026-12-09 change, and only shots that hit nothing before that) play one of `fly_sounds` (`bullet_fly_1`–`3.wav`, never the same twice running) at −6 dB ± 1.5, pitch 0.92–1.08, `fly_distance` 500 px along the shot, or at the end if it stopped closer (so it pans that way).
- **Bullet on terrain (`play_ground_hit(at)`, 2026-12-09):** `ground_hit_sound` = `assets/audio/footsteps/ground_impact.wav` (the landing thud) at the impact, −6 dB ± 1.5, pitch 1.0–1.2. Its own player, not `FootstepAudio`'s, so the landing gap doesn't swallow it.
- **Gun click (`play_click(at)`, 2026-12-09):** `click_sound` = `gun_click.wav`, −6 dB, pitch 0.96–1.04, on `PlayerCombat.gun_clicked(at)` (at the muzzle): emitted when a new aim starts (the aim request turning on) and when a reload starts (R or the automatic one).
- `CombatAudio` raises its `voices` to at least 10 (gun sounds overlap the melee ones).
- **Enemy swings:** an NPC's `swing_started` (relayed by `NpcSpawner.npc_swing_started`) plays `play_swing` from its chest when it is within 1400 px of the player, and keeps combat music going.
- **Grunt (`play_grunt(at)`, on `hit_landed`):** with `grunt_chance` 50%, one of `grunt_sounds` (the nine grunts), never the same twice in a row, at the hit point, `grunt_volume_db` +1 (± 1.5 dB; −6 until 2026-12-06), pitch 0.92–1.08. None within `grunt_gap` 0.4 s of the last, so only one grunt plays at a time.

## Heartbeat (`LowHealthPulse`)

Below 20 health `LowHealthPulse` plays `heartbeat.wav` (`assets/audio/player/`) once per heartbeat, non-positional on Master at `beat_volume_db` +3 dB so it carries over the music; see `combat.md` ("Low-health heartbeat").

## Music (`MusicDirector`)

- **Day and night:** `day_music` plays at dawn, day and dusk, `night_music` at night (`DayNight.get_phase()`), at `music_volume_db` −12. A phase change crossfades them over `crossfade_time` 4 s; the music also fades in over 4 s at the start. Every fade moves a level 0..1 linearly and sets the volume to `sin(smoothstep(level) × π/2)`: equal-power (a crossfade doesn't dip) and eased at both ends, so a fade neither starts nor ends abruptly (eased since 2026-12-06). A track that fades out is paused (`stream_paused`), not stopped, so it resumes where it left off. MP3 and Ogg streams are set to loop when loaded.
- **Combat:** `notify_hit()` (the level calls it on every `hit_landed`, on blocked blows, and when an NPC starts fighting: `NpcSpawner.npc_aggroed`) starts combat; while any awake NPC is fighting the player (`NpcController.get_target()`), the test level calls `set_aggro(true)` every 20 physics ticks (`_keep_combat_music`, since 2026-12-07; `set_aggro` since 2026-12-21), and `set_aggro(false)` when no one is: combat starts on aggro and **can't end while anyone is after him**. Hits and `notify_swing()` (on `swing_started`, only while in combat) also keep it going. Once no one is after him, combat ends `combat_timeout` 1.5 s (was 4 s) after the last hit or swing. Nav clears the aggro flag. When combat starts with the combat track silent, `combat_music` starts at a random point (at least `combat_start_margin` 30 s before its end) and fades in over `combat_fade_in` 0.35 s (1.5 s until 2026-12-21) at `combat_volume_db` −9, while the day/night track fades out and pauses. `combat_linger` 0.5 s after combat ends it fades out over `combat_fade_out` 3 s (linger 5 → 3 s on 2026-12-05, 0.5 s since 2026-12-21; fade 3.5 → 2.1 s then, 5 s since 2026-12-06, 3 s since 2026-12-21). Tested: no aggro, the music starts fading about 2 s after the last hit (was 7 s); held 6 s of aggro, it stayed on and the current day/night track fades back in where it left off; the combat track is then stopped, so the next fight starts it at a new random point. Combat starting again before it has faded out keeps it playing (fading back up from where it is).
- **Dark:** owls and crickets wait until sunset has turned into night: the night phase and `DayNight.get_progress()` ≥ `dark_progress` 1.06, partway through the sky's change from its dusk look (0.97) to its night look (1.14); about 22 s after sunset at the default 6-minute night. (Until 2026-12-06 owls started 2 s after sunset; then briefly at 1.14, about 50 s after.)
- **Owls:** `owl_sound` hoots `owl_first_delay` 1 s after it gets dark (or after the start, if it starts in the dark), then every `owl_interval` 25–55 s through the night, combat music or not (since 2026-12-06; they used to be skipped during combat). Volume `owl_volume_db` −9 (−2..+1 dB), pitch 0.94–1.04, non-positional. The `OwlEcho` bus has an `AudioEffectDelay`: two repeats at `owl_echo_ms` 340 and 690 ms, `owl_echo_db` −9 and −16 dB, panned −0.35 / +0.35, no feedback.
- **Crickets:** while it is dark and there's no combat, a stretch of `crickets_sound` plays now and then: the first `crickets_first_delay` 6–20 s after dark, then `crickets_interval` 18–50 s after the last one ends. Each lasts `crickets_length` 5–11 s, starting at a random point of the 16 s file (so it never runs off its end), fading in and out over `crickets_fade` 1.8 s, at `crickets_volume_db` −15, non-positional on Master. Combat fades a stretch out (in half the time) and ends it; daybreak fades it out.

- **Nav** (since 2026-12-14): `set_nav(true)` (the test level, entering Nav) stops `nav_music` ("Spectral Ritual", `assets/audio/music/spectral_ritual.mp3`, loaded by default) and fades it in from its start over `nav_fade_in` 2.5 s at `nav_volume_db` −10. Every other track (day, night, combat, crickets) fades out over `nav_fade_out` 2 s, combat ends and owls don't hoot. `set_nav(false)` fades it out (then stops it) and the day/night track comes back as usual.
- **Pitch** (since 2026-12-15): `set_pitch(scale)` eases (3/s) every music track's `pitch_scale` (speed and pitch together: slower and deeper below 1) toward `scale` (clamped 0.25–2). The test level uses it in Nav (`nav.md`: down to `nav_doom_pitch` 0.72 as he is dragged toward lost; 1 elsewhere). Owls and crickets are untouched.
- **Silent** (since 2026-12-14): `set_silent(true, fade_time)` fades every track out over `fade_time` s (−1, the default: `nav_fade_out`) and holds them there until `set_silent(false, fade_time)`; then the day/night track comes back over that `fade_time` (−1: `crossfade_time`), once. Coming back waits (`_hold_quiet`, since 2026-12-15) until every track has faded all the way out (whatever was still fading, e.g. Nav's music, finishes at its pace first); at that silent moment the pitch jumps straight to its `set_pitch` target (1 outside Nav), so the music never returns slowed. A second `set_silent(true)` with no time keeps the fade already running. While silent (or held), once every track is out, the pitch goes straight to its target too, and the level calls `set_pitch(1.0)` itself right before letting go after Nav (returned or lost), so the pitch never lags a frame behind. Tested: Nav's music out, pitch 1.000, then the world's track starts. The test level uses it (since 2026-12-15) for:
  - **Dying:** the world's music fades out over `death_fade_out` 0.7 s with the fade to black; once Nav is up (still black), `set_silent(false)` lets Nav's music start from its beginning and fade in (`nav_fade_in` 2.5 s). Respawned without Nav, the world's music comes back instead.
  - **Leaving Nav:** `NavRealm.merging(time)` (the soul starts being drawn into the body) fades Nav's music out over `merge_time` 2.4 s with the whitening; back in the body, the world's music fades in over `return_music_fade` 1.6 s as the white clears and the blue fades, the heartbeats (`heartbeat.wav` ×4, quieter each time; see `nav.md`) over it. Earlier (2026-12-14) the music stayed silent through the heartbeats, then came back.
  - Tested: day track 1 → 0 in 0.7 s dying; Nav's 0 → 1 in 2.5 s; 1 → 0 over the merge; the day track 0 → 1 in about 1.6 s after.

## Weather (`WeatherAudio`)

Both non-positional on Master, from `Weather` (see `weather.md`).
- **Rain:** `rain_sound` loops while `Weather.get_rain()` > 0, starting at a random point of the loop; volume `rain_volume_db` +10 at full rain, scaled by rain ^ `rain_curve` 0.8 in amplitude: light rain (0.35) about +2.6 dB. It follows the rain as it builds and eases off, and stops when the rain does.
- **Thunder:** while rain ≥ `thunder_min_rain` 0.7 (heavy rain), the first crack `thunder_first_delay` 5–18 s after it gets that heavy, then every `thunder_interval` 20–55 s (longer than the 14 s sound, so they never overlap). Volume `thunder_volume_db` +8 to +11 dB (the file peaks at 0.27, so this stays under clipping), pitch 0.86–1.04. `play_thunder()` plays one at once.
- **Nav screams** (since 2026-12-15): every 14–34 s in Nav, a distant scream (`assets/audio/nav/ghost_scream_1.wav` / `_2.wav`, from the user's sound library) at −12 dB, pitch 0.8–0.92, on its own `NavScreams` bus (low-pass, two echoes, reverb), made at runtime like the owl's bus. (Briefly the dead screamed as they grabbed him; replaced the same day.) Settings in `NavSettings` (`screams`, `scream_interval`, `scream_db`, `scream_pitch`); details in `nav.md`.
