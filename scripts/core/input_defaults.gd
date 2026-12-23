class_name InputDefaults
## Default key and mouse bindings for the game's input actions.
##
## [method ensure] adds each action that the Input Map doesn't define yet. Actions set in
## Project Settings > Input Map take precedence: they are left untouched. Gameplay code
## only ever reads the actions, never keys.

const KEYS := {
	&"move_left": [KEY_A, KEY_LEFT],
	&"move_right": [KEY_D, KEY_RIGHT],
	&"jump": [KEY_SPACE, KEY_W],
	&"run": [KEY_SHIFT],
	&"crouch": [KEY_S],
	&"stomp": [KEY_S],  # in the air (on the ground the same keys crouch)
	# Flying (the soul in Nav): up and down; left and right are move_left / move_right.
	&"fly_up": [KEY_W],
	&"fly_down": [KEY_S],
	&"nav_dash": [KEY_SPACE],  # (a burst of speed; Space jumps only when alive)
	&"debug_new_world": [KEY_N],
	&"debug_rain": [KEY_T],
	&"reload": [KEY_R],
	&"debug_level_up": [KEY_L],
	# Testing: game speed up / down (DebugGameSpeed); the arrows are free of jump / crouch.
	&"debug_speed_up": [KEY_UP],
	&"debug_speed_down": [KEY_DOWN],
	&"toggle_debug": [KEY_QUOTELEFT],  # (tilde / backtick: the test level's debug panels)
	&"toggle_equipment": [KEY_E],
	&"toggle_backpack": [KEY_B],
	&"toggle_panels": [KEY_ESCAPE],  # (hides the open optional windows, or brings them back)
	&"interact": [KEY_F],
	&"quick_slot_1": [KEY_1], &"quick_slot_2": [KEY_2], &"quick_slot_3": [KEY_3],
	&"quick_slot_4": [KEY_4], &"quick_slot_5": [KEY_5], &"quick_slot_6": [KEY_6],
	&"quick_slot_7": [KEY_7], &"quick_slot_8": [KEY_8], &"quick_slot_9": [KEY_9],
	&"quick_slot_10": [KEY_0],
}

const MOUSE_BUTTONS := {
	&"attack": [MOUSE_BUTTON_LEFT],
	&"block": [MOUSE_BUTTON_RIGHT],
}


static func ensure() -> void:
	for action: StringName in KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for keycode: Key in KEYS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = keycode
			InputMap.action_add_event(action, event)
	for action: StringName in MOUSE_BUTTONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for button: MouseButton in MOUSE_BUTTONS[action]:
			var event := InputEventMouseButton.new()
			event.button_index = button
			InputMap.action_add_event(action, event)
