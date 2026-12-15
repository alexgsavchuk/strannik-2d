// Nav, the world of the dead (NavRealm): the living world seen as a ghostly copy of
// itself. On a full-screen rect over the world (under the souls and the HUD):
// - the colour drains to a dim tint that is a gradient (bluish above, a little purple
//   below) and slowly drifts between neutral, bluish and purplish;
// - the sky is a plain backdrop (NavRealm hides the real one), so it shows as that
//   gradient;
// - everything wavers gently and now and then goes softly out of focus;
// - the edges darken. (The clouds streaming past are SkyClouds under this rect, so it
//   tints them too.)
// The landscape is fully desaturated, low in contrast and lifted, so it is close to the
// sky's colour and not much darker.
shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D noise : repeat_enable, filter_linear;
// 0 the living world .. 1 Nav.
uniform float strength : hint_range(0.0, 1.0) = 1.0;
// The tint: its mood now (NavRealm drifts it between neutral, bluish and purplish and
// sets it each frame, so the souls can match it), graded from blue_tint at the top to
// purple_tint at the bottom (gradient: how much).
uniform vec4 mood : source_color = vec4(0.6, 0.66, 0.68, 1.0);
uniform vec4 blue_tint : source_color = vec4(0.48, 0.63, 0.84, 1.0);
uniform vec4 purple_tint : source_color = vec4(0.62, 0.53, 0.8, 1.0);
uniform float gradient : hint_range(0.0, 1.0) = 0.55;
uniform float desaturate : hint_range(0.0, 1.0) = 1.0;
uniform float brightness = 0.95;
uniform float contrast = 0.6;
// Raises the darks toward the tint (0 none .. 1 flat), so the land isn't much darker than
// the sky.
uniform float lift : hint_range(0.0, 1.0) = 0.3;
// How far (px) the world wavers.
uniform float waver = 3.0;
// Now and then the view blurs a little: how much (mip level at the peak) and how often
// (higher: rarer, 0..1).
uniform float blur = 1.6;
uniform float blur_rarity : hint_range(0.0, 1.0) = 0.5;
uniform float vignette : hint_range(0.0, 1.0) = 0.75;

void fragment() {
	float t = TIME;
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 flow = SCREEN_UV * vec2(1.4, 0.9) + vec2(0.0, t * 0.025);
	vec2 n = vec2(texture(noise, flow).r, texture(noise, flow + vec2(0.43, 0.27)).r) - 0.5;
	vec2 uv = SCREEN_UV + n * 2.0 * waver * px * strength;
	// Out of focus now and then: two slow waves, blurring only where both peak.
	float pulse = sin(t * 0.29) * sin(t * 0.137 + 1.7);
	float soft = smoothstep(mix(0.2, 0.8, blur_rarity), 1.0, pulse) * blur * strength;
	vec3 living = textureLod(screen_texture, SCREEN_UV, 0.0).rgb;
	vec3 c = textureLod(screen_texture, uv, soft).rgb;
	// The tint: its mood, graded top to bottom.
	vec3 graded = mix(blue_tint.rgb, purple_tint.rgb, smoothstep(0.0, 1.0, SCREEN_UV.y));
	vec3 tint = mix(mood.rgb, graded, gradient);
	float light = dot(c, vec3(0.3, 0.59, 0.11));
	vec3 grey = mix(c, vec3(light), desaturate);
	vec3 shaped = clamp((grey - 0.5) * contrast + 0.5, 0.0, 1.0);
	vec3 nav = mix(vec3(lift), vec3(1.0), shaped) * tint * 1.3 * brightness;
	// Darker toward the edges.
	vec2 d = SCREEN_UV - 0.5;
	nav *= mix(1.0, clamp(1.0 - dot(d, d) * 1.8, 0.0, 1.0), vignette);
	COLOR = vec4(mix(living, nav, strength), 1.0);
}
