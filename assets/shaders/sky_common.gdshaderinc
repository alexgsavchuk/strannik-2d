// The sky's color at a point on screen, without stars or the sun's disk.
// Shared by the sky itself and by anything that fades into it. Uniforms are set by Atmosphere.

uniform sampler2D sky_a : source_color, filter_linear, repeat_disable;
uniform sampler2D sky_b : source_color, filter_linear, repeat_disable;
uniform float blend : hint_range(0.0, 1.0) = 0.0;
uniform vec2 screen_size = vec2(1920.0, 1080.0);
// Screen fractions, (0, 0) is the top left.
uniform vec2 sun_position = vec2(0.5, 0.2);
uniform vec4 sun_color : source_color = vec4(1.0);
uniform float sun_visibility : hint_range(0.0, 1.0) = 0.0;
// Pixels at a 1080-pixel-high screen.
uniform float sun_radius = 46.0;
// Weather: 0 is the painted sky, 1 is a grey overcast sky (Atmosphere sets it).
uniform float overcast : hint_range(0.0, 1.0) = 0.0;

// Screen fraction to pixels at a 1080-pixel-high screen.
vec2 to_reference_px(vec2 uv) {
	return uv * screen_size * (1080.0 / screen_size.y);
}

vec3 painted_sky(vec2 uv) {
	// The painted edges have a few stray pixels, so stay just inside them.
	vec2 inside = mix(vec2(0.01), vec2(0.99), uv);
	vec3 sky = mix(textureLod(sky_a, inside, 0.0).rgb, textureLod(sky_b, inside, 0.0).rgb, blend);
	// Overcast: mostly grey, a little darker, flatter toward the top.
	float grey = dot(sky, vec3(0.299, 0.587, 0.114));
	vec3 cloud = vec3(grey * 0.9 + 0.03) * mix(vec3(1.0), vec3(0.96, 0.98, 1.04), 0.5);
	return mix(sky, cloud, overcast * 0.65);
}

// Wide sky glow, a softer near glow, and a bright, tight halo hugging the disk, so the
// disk's edge melts into the sky instead of reading as a crisp circle.
vec3 add_sun_glow(vec3 color, vec2 uv) {
	float d = distance(to_reference_px(uv), to_reference_px(sun_position));
	float outside = max(d - sun_radius, 0.0);
	float wide = exp(-d / 420.0) * 0.55;
	float near = exp(-outside / 75.0) * 0.6;
	color = mix(color, sun_color.rgb, clamp(wide + near, 0.0, 1.0) * sun_visibility);
	float halo = exp(-outside / 22.0) * 0.42;
	return mix(color, mix(sun_color.rgb, vec3(1.0), 0.55), halo * sun_visibility);
}
