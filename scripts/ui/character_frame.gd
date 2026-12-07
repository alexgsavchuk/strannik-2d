class_name CharacterFrame
extends HudPanel
## The always-shown frame in the top-left. The top small circle can show the character's
## level (show_level; hidden since 2026-12-06). The big circle and the two other small
## circles are placeholders for now.

## Center (texture px) and font size of the level number.
@export var level_center: Vector2 = Vector2(30.0, 29.0)
@export var level_font_size: int = 20
## Show the level number (and its "Level N" tooltip).
@export var show_level: bool = false

var _level: Label


func _build() -> void:
	_level = make_label("1", level_font_size)
	_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_level.size = px(Vector2(40.0, 40.0))
	_level.position = px(level_center) - _level.size * 0.5
	_level.visible = show_level
	add_child(_level)
	if show_level:
		tooltip_text = "Level 1"


func set_level(level: int) -> void:
	_level.text = str(level)
	if show_level:
		tooltip_text = "Level %d" % level
