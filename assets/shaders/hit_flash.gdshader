shader_type canvas_item;
// Flashes what it draws toward flash_color (keeping its alpha): the white flash of a
// character that was hit. Used by RigPainter; HumanoidRig.flash() drives `flash`.

uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0);

void fragment() {
	// COLOR arrives as texture color times modulate.
	COLOR.rgb = mix(COLOR.rgb, flash_color.rgb, flash);
}
