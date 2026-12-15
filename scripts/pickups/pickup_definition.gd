class_name PickupDefinition
extends Resource
## Something lying in the world that the player collects by walking into it (gold, gems).
## A [PickupManager] spawns, animates and collects them; this is all the data.

## What is collected (e.g. &"gold"), so the game can count it.
@export var id: StringName = &"gold"
@export var display_name: String = "Gold"
## How much one pickup is worth.
@export var amount: int = 1
## Optional popup shown on collecting (e.g. "+%d gold"; %d is the amount). Empty = none.
@export var popup_text: String = ""
@export var popup_color: Color = Color(1.0, 0.86, 0.45)

@export_group("Look")
## Animation frames (a spin), played in a loop.
@export var frames: Array[Texture2D] = []
@export var frames_per_second: float = 10.0
@export var scale: float = 1.0
## Height (px) of the pickup's center above the ground it rests on.
@export var rest_height: float = 14.0
## Rocking gently from side to side on its base while it lies on the ground (0 = none):
## the swing either way (degrees) and its speed (rad/s).
@export var rock_angle: float = 0.0
@export var rock_speed: float = 2.0

@export_group("Lifetime")
## Seconds it lies in the world before it vanishes (0 = it stays). For the last
## flicker_time s it flickers, quicker toward the end (flicker_rate: blinks per s at the
## start and at the end), at flicker_low of its strength between blinks.
@export var lifetime: float = 0.0
@export var flicker_time: float = 4.0
@export var flicker_rate: Vector2 = Vector2(3.0, 10.0)
@export_range(0.0, 1.0) var flicker_low: float = 0.15

@export_group("Rising dots")
## Little dots drifting up off it, like a level-up's (0 = none): how many are out at once,
## their colour, size (scale of an 8 px dot, min and max), lifetime (s) and rise speed
## (px/s, min and max).
@export var rise_dots: int = 0
@export var rise_dot_color: Color = Color(1.0, 0.97, 0.88)
@export var rise_dot_scale: Vector2 = Vector2(0.25, 0.45)
@export var rise_dot_life: float = 1.3
@export var rise_dot_speed: Vector2 = Vector2(15.0, 40.0)

@export_group("Glow")
## Faint halo around the pickup: color (alpha = strength), radius (px), pulse.
@export var glow_color: Color = Color(1.0, 0.8, 0.32, 0.5)
@export var glow_radius: float = 26.0
## Pulse: share of the strength that comes and goes, and its speed (rad/s).
@export_range(0.0, 1.0) var glow_pulse: float = 0.35
@export var glow_pulse_speed: float = 2.2

@export_group("Light")
## Real gold light cast on its surroundings (a PointLight2D), most visible at night:
## color, energy and radius (px). It pulses with the glow. Energy 0 = no light.
@export var light_color: Color = Color(1.0, 0.76, 0.32)
@export var light_energy: float = 0.7
@export var light_radius: float = 80.0

@export_group("Shimmer")
## A white band that sweeps across the pickup at random intervals (s, min and max).
@export var shimmer_interval: Vector2 = Vector2(1.5, 6.0)
@export var shimmer_time: float = 0.35
@export_range(0.0, 1.0) var shimmer_strength: float = 0.9

@export_group("Sparks")
## Sparks that twinkle on the pickup at random intervals (s, min and max).
@export var spark_textures: Array[Texture2D] = []
@export var spark_interval: Vector2 = Vector2(1.0, 4.5)
@export var spark_time: float = 0.45
@export var spark_scale: Vector2 = Vector2(0.35, 0.7)

@export_group("Collect")
## A quick flash where the pickup was: texture, size and time (s). It starts at a random
## angle and spins (rad/s, min and max, either way).
@export var collect_flash: Texture2D
@export var collect_flash_scale: float = 0.7
@export var collect_flash_time: float = 0.2
@export var collect_flash_spin: Vector2 = Vector2(4.0, 9.0)
## Tints of the flash and of the little sparks (white = the textures' own colours).
@export var collect_flash_color: Color = Color.WHITE
@export var collect_spark_color: Color = Color.WHITE
## A soft gold glow that blooms and fades where the pickup was: color (alpha =
## strength), radius (px) and time (s); plus a brief light flash (energy, radius px).
@export var collect_glow_color: Color = Color(1.0, 0.78, 0.3, 0.75)
@export var collect_glow_radius: float = 70.0
@export var collect_glow_time: float = 0.3
@export var collect_light_energy: float = 1.4
@export var collect_light_radius: float = 170.0
## Little light sparks that fly out and fall: texture, number, speed (px/s, min and
## max), lifetime (s), size and gravity (px/s²).
@export var collect_spark: Texture2D
@export var collect_sparks: int = 6
@export var collect_spark_speed: Vector2 = Vector2(50.0, 140.0)
@export var collect_spark_time: Vector2 = Vector2(0.35, 0.6)
@export var collect_spark_scale: Vector2 = Vector2(0.9, 1.5)
@export var collect_spark_gravity: float = 650.0

@export_group("Sound")
## Played when collected.
@export var collect_sound: AudioStream
@export var collect_volume_db: float = -6.0
## Played (only if on screen) when it lands from a hop, at this volume for a hard
## landing and quieter for soft ones; landings slower than land_min_speed (px/s) are silent.
@export var land_sound: AudioStream
@export var land_volume_db: float = -24.0
@export var land_min_speed: float = 120.0
## Random pitch range for both, min and max.
@export var sound_pitch: Vector2 = Vector2(0.96, 1.04)

@export_group("Bounce")
## Random hops at random intervals (s, min and max), and their launch speed (px/s).
@export var bounce_interval: Vector2 = Vector2(1.2, 5.0)
@export var bounce_speed: Vector2 = Vector2(110.0, 260.0)
@export var bounce_gravity: float = 1100.0
## Share of the landing speed kept as a rebound.
@export_range(0.0, 0.9) var bounce_rebound: float = 0.35
