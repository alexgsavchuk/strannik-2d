extends SceneTree
## Prints the ragdoll bench's visual scenarios, one per line (for tools/ragdoll_bench.ps1).


func _init() -> void:
	var bench: GDScript = load("res://scripts/tests/ragdoll_bench.gd")
	for name: String in bench.call(&"visual_scenarios"):
		print(name)
	quit()
