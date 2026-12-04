class_name CharacterFrame
extends HudPanel
## The always-shown frame in the top-left: the character's level in the top small circle.
## The big circle and the two other small circles are placeholders for now.

## Center (texture px) and font size of the level number.
@export var level_center: Vector2 = Vector2(30.0, 29.0)
@export var level_font_size: int = 20

var _level: Label


func _build() -> void:
	_level = make_label("1", level_font_size)
	_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_level.size = px(Vector2(40.0, 40.0))
	_level.position = px(level_center) - _level.size * 0.5
	add_child(_level)
	tooltip_text = "Level 1"


func set_level(level: int) -> void:
	_level.text = str(level)
	tooltip_text = "Level %d" % level
