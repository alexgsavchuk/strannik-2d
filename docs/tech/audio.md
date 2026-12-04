# Audio

Sound effects. There's no music or audio settings yet; everything plays on the Master bus.

## Files

| File | What |
|---|---|
| `scripts/audio/sound_pool.gd` | `SoundPool` (Node2D): a few reusable `AudioStreamPlayer2D`s (`voices` 6) |
| `scripts/audio/footstep_audio.gd` | `FootstepAudio` (a `SoundPool`): footstep sounds for a `HumanoidRig` |
| `assets/audio/footsteps/footstep_grass_1..5.wav` | Grass footsteps |
| `assets/audio/pickups/484344__inspectorj__bike-bell-ding-single-01-01.wav` | The coin ding. Freesound #484344 by InspectorJ (keep the file name for credits; InspectorJ's sounds are typically CC BY, so credit them in the game) |

## SoundPool

`play(stream, at, volume_db, pitch)` plays a sound at a world position using a free player, or else the one started longest ago. The players are positional, so sounds pan with the camera.

## Footsteps

- **Trigger:** the test level's `Footsteps` node (`FootstepAudio`) watches the player's rig (`watch(rig)`, the rig's `footstep` signal). `play_step(at, strength, volume_offset_db)` plays one step directly.
- **NPCs:** `NpcSpawner` (see `characters.md`) plays NPC steps through the same node with `play_step`, only when the foot is on screen (32 px slack), `footstep_volume_db` (−3) quieter. Off-screen NPCs stay silent, so their steps don't take the pool's voices from the player's.
- **Sound choice:** each step plays one of the five grass sounds at random, never the same one twice in a row, at pitch 0.9–1.1.
- **Volume:** set by the step's strength: `walk_volume_db` −14 at walking strength (0.4), up to `run_volume_db` −7 running (1.0). Softer steps (crouching) get quieter in proportion.

## Pickups

`PickupDefinition`'s Sound group sets these; the gold coin uses the bell ding for both.
- **Collect:** `collect_sound` plays at `collect_volume_db` (−6).
- **Landing:** `land_sound` plays when a pickup lands from a hop (`Pickup.landed_speed`, read and cleared by `PickupManager` each frame).
  - It plays only if the pickup is on screen and the landing speed is at least `land_min_speed` (120 px/s), so small rebounds stay silent.
  - Volume: `land_volume_db` (−24) for a 300 px/s landing, quieter for slower ones (linear, down to 15%).
- **Pitch:** both use `sound_pitch` 0.96–1.04.
- **Pool:** the manager plays them through its own `SoundPool` child, `Sounds`.
