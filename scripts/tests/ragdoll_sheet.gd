extends SceneTree
## Builds a ragdoll bench contact sheet from a Movie Maker frame folder (run with a window,
## not headless: the labels are rendered):
##   godot --path . -s res://scripts/tests/ragdoll_sheet.gd -- --frames=<dir> --sheet=<png> [--keep]
## <dir> holds frameNNNNNNNN.png and the bench's meta.json (kill frame, scenario name). The
## sheet shows frames at fixed times after the kill, each labeled, cropped around the
## middle (the bench camera follows the body). The last frame (the resting pose, overlay
## hidden) is saved beside the sheet as <name>_rest.png. Unless --keep, the frames are
## deleted afterwards.

const TIMES: Array[float] = [0.0, 0.05, 0.1, 0.2, 0.35, 0.5, 0.75, 1.0, 1.5, 2.0, 2.5]
const TILE := Vector2i(480, 330)
const COLUMNS: int = 6


func _initialize() -> void:
	var frames: String = ""
	var sheet: String = ""
	var keep: bool = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):
			frames = arg.trim_prefix("--frames=")
		elif arg.begins_with("--sheet="):
			sheet = arg.trim_prefix("--sheet=")
		elif arg == "--keep":
			keep = true
	_build.call_deferred(frames, sheet, keep)


func _build(frames: String, sheet: String, keep: bool) -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(frames.path_join("meta.json")))
	var kill: int = int(meta.kill_frame)
	var name: String = meta.name
	var viewport := SubViewport.new()
	var rows: int = ceili(float(TIMES.size()) / float(COLUMNS))
	viewport.size = Vector2i(TILE.x * COLUMNS, (TILE.y + 26) * rows)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(viewport)
	var background := ColorRect.new()
	background.color = Color(0.1, 0.1, 0.1)
	background.size = viewport.size
	viewport.add_child(background)
	for k: int in TIMES.size():
		var index: int = kill + roundi(TIMES[k] * 60.0)
		var image: Image = Image.load_from_file(frames.path_join("frame%08d.png" % index))
		if image == null:
			continue
		var middle: Vector2i = image.get_size() / 2
		var crop: Image = image.get_region(Rect2i(middle - TILE / 2, TILE))
		var at := Vector2((k % COLUMNS) * TILE.x, (k / COLUMNS) * (TILE.y + 26) + 26)
		var tile := TextureRect.new()
		tile.texture = ImageTexture.create_from_image(crop)
		tile.position = at
		viewport.add_child(tile)
		var label := Label.new()
		label.text = ("%s   " % name if k == 0 else "") + "t = %.2f s" % TIMES[k]
		label.position = at + Vector2(6.0, -24.0)
		label.add_theme_font_size_override(&"font_size", 16)
		viewport.add_child(label)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	viewport.get_texture().get_image().save_png(sheet)
	# The resting pose: the last frame (the bench hides its overlay for the last frames).
	var last: int = kill + int(meta.record_ticks) + 2
	var rest: Image = Image.load_from_file(frames.path_join("frame%08d.png" % last))
	if rest != null:
		rest.save_png(sheet.get_basename() + "_rest.png")
	if not keep:
		for file: String in DirAccess.get_files_at(frames):
			if file.begins_with("frame") and (file.ends_with(".png") or file.ends_with(".wav")):
				DirAccess.remove_absolute(frames.path_join(file))
	quit()
