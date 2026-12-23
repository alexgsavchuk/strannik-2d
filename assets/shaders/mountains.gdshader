shader_type canvas_item;
// A painted backdrop (the far mountains), drawn full screen on the sky's layer: the picture
// tiled sideways and scrolled for parallax (MountainBackdrop sets offset and size), tinted
// like the world (time of day, weather) and hazed into the sky behind it (sun glow
// included). Atmosphere sets the sky uniforms (it is one of its sky users).

#include "sky_common.gdshaderinc"

uniform sampler2D backdrop : source_color, filter_linear, repeat_enable;
// Screen px: where the picture's left edge (it repeats) and top edge are, and its size.
uniform vec2 offset = vec2(0.0, 0.0);
uniform vec2 picture_size = vec2(1920.0, 1080.0);
// The world's tint now (Atmosphere), raised to tint_power for the picture's own colours.
uniform vec4 world_tint : source_color = vec4(1.0);
uniform float tint_power = 1.0;
// How far it fades into the sky behind it (0: none).
uniform float haze_amount : hint_range(0.0, 1.0) = 0.3;
// How much night it is (Atmosphere's night_amount: 0 by day, 1 once the sun has set) and
// the extra darkening it brings: the picture × night_dim at full night.
uniform float night_amount = 0.0;
uniform float night_dim : hint_range(0.0, 1.0) = 0.35;

void fragment() {
	vec2 px = SCREEN_UV * screen_size;
	vec2 uv = (px - offset) / picture_size;
	if (uv.y < 0.0) {
		discard;
	}
	// Below the picture: its bottom row carries on (the world covers it anyway).
	uv.y = min(uv.y, 0.999);
	vec4 painted = texture(backdrop, vec2(fract(uv.x), uv.y));
	vec3 tint = pow(world_tint.rgb, vec3(tint_power));
	tint *= mix(1.0, night_dim, clamp(night_amount, 0.0, 1.0));
	vec3 sky = add_sun_glow(painted_sky(SCREEN_UV), SCREEN_UV);
	vec3 color = mix(painted.rgb * tint, sky, haze_amount);
	COLOR = vec4(color, painted.a);
}
