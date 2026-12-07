extends SceneTree
## Writes resources/characters/ragdoll_settings.tres with the starting values (Phase 2 plan,
## docs/tech/characters.md "Physics ragdoll"). Run: godot --headless --path . -s tools/make_ragdoll_settings.gd
## Tune the .tres afterwards in the editor; re-running this overwrites it.

# bone, mass %, radius, limit low, limit high (degrees, rig-local facing right), angular damp
# Ankles allow 32° up (anatomy ~20°): the rig's own standing pose plants the foot 30° up,
# so a tighter limit would snap the foot at the moment of death. They point down to −135
# (anatomy ~−140): the run cycle points the front foot to −127.
const PARTS := [
	[&"Hip", 15.0, 15.0, 0.0, 0.0, 3.0],
	[&"Torso", 30.0, 17.0, -120.0, -60.0, 3.0],
	[&"Head", 8.0, 12.0, -40.0, 60.0, 3.0],
	[&"UpperArmBack", 3.0, 6.0, 10.0, 240.0, 4.0],
	[&"ForearmBack", 2.0, 5.0, -145.0, 0.0, 4.0],
	[&"HandBack", 0.6, 5.0, -40.0, 40.0, 4.0],
	[&"UpperArmFront", 3.0, 6.0, 10.0, 240.0, 4.0],
	[&"ForearmFront", 2.0, 5.0, -145.0, 0.0, 4.0],
	[&"HandFront", 0.6, 5.0, -40.0, 40.0, 4.0],
	[&"ThighBack", 10.0, 8.0, -30.0, 110.0, 4.0],
	[&"ShinBack", 4.5, 6.0, 0.0, 140.0, 4.0],
	[&"FootBack", 1.5, 5.0, -135.0, -45.0, 4.0],
	[&"ThighFront", 10.0, 8.0, -30.0, 110.0, 4.0],
	[&"ShinFront", 4.5, 6.0, 0.0, 140.0, 4.0],
	[&"FootFront", 1.5, 5.0, -135.0, -45.0, 4.0],
]


func _init() -> void:
	var settings := RagdollSettings.new()
	for row: Array in PARTS:
		var part := RagdollPart.new()
		part.bone = row[0]
		part.mass_share = row[1]
		part.radius = row[2]
		part.limit_low = row[3]
		part.limit_high = row[4]
		part.linear_damp = 0.6
		part.angular_damp = row[5]
		settings.parts.append(part)
	var error: Error = ResourceSaver.save(settings, "res://resources/characters/ragdoll_settings.tres")
	print("saved ragdoll_settings.tres: ", error_string(error))
	quit()
