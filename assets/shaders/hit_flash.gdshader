shader_type canvas_item;
// A character's look as RigPainter draws it (body, gear, held items):
// - blood: `blood_tint` reddens it; `blood_amount` (0..1) lays more and more of the
//   blood_overlay blotches over it (three layers that come in one after another), clipped to
//   what it draws. Blotches colorize rather than paint over: the part's own brightness is
//   kept and turned blood red (blood_color times its brightness), so its painted light and
//   shade still show through;
// - the white flash of a character that was hit: mixes toward flash_color by `flash`
//   (HumanoidRig.flash()), over the blood.
// The overlay is placed in each part's own pixels, so it sticks to the limb as it moves.
// The swing trail (drawn by the same painter, faint) gets no blood: only what is drawn at
// full opacity does (`fade` is the rig's own fade, e.g. a corpse fading out).

uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0);

uniform sampler2D blood_overlay : repeat_enable, filter_linear, hint_default_transparent;
uniform float blood_tint : hint_range(0.0, 1.0) = 0.0;
uniform float blood_amount : hint_range(0.0, 1.0) = 0.0;
// Blood's colour at full brightness (a blotch is this times the part's brightness, a
// little darkened by blood_darken), and the colour a fully reddened body is multiplied by.
uniform vec4 blood_color : source_color = vec4(0.92, 0.12, 0.1, 1.0);
uniform float blood_darken : hint_range(0.0, 1.0) = 0.3;
uniform vec3 tint_color : source_color = vec3(1.0, 0.5, 0.46);
// Overlay pixels per part pixel, a per-character offset, and how opaque blotches are.
uniform float blood_scale = 0.9;
uniform vec2 blood_seed = vec2(0.0);
uniform float blood_opacity : hint_range(0.0, 1.0) = 0.95;
uniform float fade = 1.0;

varying vec2 blood_uv;
varying float bleeds;

void vertex() {
	blood_uv = VERTEX * blood_scale / 256.0 + blood_seed;
	bleeds = step(0.9, COLOR.a / max(fade, 0.001));
}

float layer(vec2 uv, float share) {
	return texture(blood_overlay, uv).a * clamp(share, 0.0, 1.0);
}

void fragment() {
	// COLOR arrives as texture color times modulate.
	vec3 rgb = COLOR.rgb;
	rgb = mix(rgb, rgb * tint_color, blood_tint * bleeds);
	if (blood_amount > 0.0 && bleeds > 0.5) {
		float a = blood_amount * 3.0;
		mat2 turn1 = mat2(vec2(0.6, 0.8), vec2(-0.8, 0.6));
		mat2 turn2 = mat2(vec2(-0.28, 0.96), vec2(-0.96, -0.28));
		float cover = layer(blood_uv, a);
		cover = max(cover, layer(turn1 * blood_uv * 1.37 + vec2(0.31, 0.57), a - 1.0));
		cover = max(cover, layer(turn2 * blood_uv * 0.83 + vec2(0.71, 0.13), a - 2.0));
		// Colorized: the part's brightness in blood red, a little light and dark from the
		// overlay at another scale.
		float value = dot(rgb, vec3(0.299, 0.587, 0.114));
		float shade = 1.0 - blood_darken * (0.5 + 0.5 * texture(blood_overlay, blood_uv * 2.3 + vec2(0.5)).a);
		vec3 blood = blood_color.rgb * value * shade;
		rgb = mix(rgb, blood, cover * blood_opacity);
	}
	COLOR.rgb = mix(rgb, flash_color.rgb, flash);
}
