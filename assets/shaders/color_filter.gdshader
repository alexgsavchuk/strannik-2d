shader_type canvas_item;
render_mode unshaded;
// Full-screen filter that makes everything drawn below it less colorful.

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest, repeat_disable;
// 1 is the original color, 0 is black and white.
uniform float saturation : hint_range(0.0, 1.0) = 0.8;
// Set by Atmosphere from the weather (multiplies saturation): lower when overcast.
uniform float weather_saturation : hint_range(0.0, 1.0) = 1.0;
// Set by the level from the region the player is in (WorldRegion's grade, blended at
// borders): its colour (rgb) and how far the picture is shifted to it (a), keeping each
// pixel's brightness; a saturation multiplier; and a brightness multiplier.
uniform vec4 region_tint = vec4(1.0, 1.0, 1.0, 0.0);
uniform float region_saturation : hint_range(0.0, 2.0) = 1.0;
uniform float region_brightness : hint_range(0.0, 2.0) = 1.0;

void fragment() {
	vec3 color = textureLod(screen_texture, SCREEN_UV, 0.0).rgb;
	const vec3 LUMA = vec3(0.299, 0.587, 0.114);
	float gray = dot(color, LUMA);
	color = mix(vec3(gray), color, saturation * weather_saturation * region_saturation);
	vec3 tinted = color * region_tint.rgb / max(dot(region_tint.rgb, LUMA), 0.001);
	color = mix(color, tinted, region_tint.a) * region_brightness;
	COLOR = vec4(max(color, vec3(0.0)), 1.0);
}
