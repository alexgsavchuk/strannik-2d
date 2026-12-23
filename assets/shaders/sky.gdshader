shader_type canvas_item;
// Full-screen sky: blends two painted backgrounds, then adds stars, the moon, sun rays and
// the sun.
// All uniforms except star tuning are set by Atmosphere.

#include "sky_common.gdshaderinc"

uniform float star_amount : hint_range(0.0, 1.0) = 0.0;
// How much of the stars clouds and rain leave showing (Atmosphere sets it).
uniform float star_visibility : hint_range(0.0, 1.0) = 1.0;
uniform float flare_strength : hint_range(0.0, 2.0) = 0.1;
uniform float star_cell = 26.0;
uniform float flicker_speed = 2.2;
// The moon (Atmosphere sets its position and visibility: the sun's path, by night).
uniform vec2 moon_position = vec2(0.5, 0.2);
uniform float moon_visibility : hint_range(0.0, 1.0) = 0.0;
uniform vec4 moon_color : source_color = vec4(0.88, 0.91, 1.0, 1.0);
// The painted moon (Atmosphere sets it), drawn moon_radius × 2 across (pixels at a
// 1080-pixel-high screen), tinted by moon_color and brightened a little so it glows.
uniform sampler2D moon_texture : source_color, filter_linear, repeat_disable;
uniform float moon_radius = 34.0;
uniform float moon_brightness : hint_range(0.5, 2.0) = 1.2;
// Softening of the painting, in its own pixels (0: crisp).
uniform float moon_blur : hint_range(0.0, 6.0) = 2.2;
// Turn of the painting (radians; Atmosphere sets it): positive turns its bottom to the right.
uniform float moon_angle = 0.0;
// A ring halo around it (Atmosphere sets how strong tonight's is, 0: none): its radius and
// width (pixels at 1080 high) and brightness at full strength.
uniform float moon_halo : hint_range(0.0, 1.0) = 0.0;
// A wide, diffused glow where the moon is, on its own visibility (Atmosphere: stronger
// under clouds, which spread its light, and shown even when they hide the disk).
uniform float moon_diffuse : hint_range(0.0, 1.0) = 0.0;
uniform float moon_diffuse_radius = 230.0;
uniform float moon_diffuse_brightness : hint_range(0.0, 1.0) = 0.32;
uniform float moon_halo_radius = 135.0;
uniform float moon_halo_width = 11.0;
uniform float moon_halo_brightness : hint_range(0.0, 1.0) = 0.07;
// The glow around it.
uniform float moon_glow : hint_range(0.0, 1.0) = 0.28;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float stars(vec2 px, float height) {
	vec2 cell = floor(px / star_cell);
	float chance = hash(cell);
	// Fewer stars toward the horizon.
	if (chance > 0.42 * (1.0 - height * 0.6)) {
		return 0.0;
	}
	vec2 spot = (cell + 0.2 + 0.6 * vec2(hash(cell + 17.0), hash(cell + 41.0))) * star_cell;
	float size = mix(0.8, 2.4, pow(hash(cell + 73.0), 5.0));
	// Each star appears at its own moment of the night, so the sky fills up gradually.
	float appears_at = hash(cell + 97.0) * 0.8;
	float shown = smoothstep(appears_at, appears_at + 0.2, star_amount);
	float speed = flicker_speed * (0.5 + 1.5 * hash(cell + 131.0));
	float flicker = 0.62 + 0.38 * sin(TIME * speed + hash(cell + 151.0) * TAU);
	float d = length(px - spot);
	return shown * flicker * (smoothstep(size, size * 0.25, d) + 0.18 * smoothstep(size * 4.0, 0.0, d));
}

// The painted moon in a cool glow (a soft halo hugging it and a wide, faint one); it hides
// the stars behind it.
vec3 add_moon(vec3 color, vec2 px) {
	vec2 rel = px - to_reference_px(moon_position);
	float d = length(rel);
	float outside = max(d - moon_radius * 0.92, 0.0);
	float glow = exp(-outside / 30.0) * moon_glow * 0.6 + exp(-outside / 90.0) * moon_glow * 0.5
		+ exp(-d / 340.0) * moon_glow * 0.3;
	color += moon_color.rgb * glow * moon_visibility;
	if (moon_halo > 0.0) {
		// A soft ring, a touch warm on its inner edge and cool on its outer, with a faint
		// fill inside it.
		float across = (d - moon_halo_radius) / moon_halo_width;
		float ring = exp(-across * across);
		vec3 tone = mix(vec3(1.0, 0.88, 0.78), vec3(0.78, 0.86, 1.0), smoothstep(-1.0, 1.0, across));
		float fill = (1.0 - smoothstep(moon_halo_radius * 0.6, moon_halo_radius, d)) * 0.12;
		color += tone * (ring + fill) * moon_halo_brightness * moon_halo * moon_visibility;
	}
	// (Room for the blur round the edge.)
	float c = cos(moon_angle);
	float s = sin(moon_angle);
	vec2 turned = vec2(c * rel.x - s * rel.y, s * rel.x + c * rel.y);
	vec2 uv = turned / (moon_radius * 2.0) + 0.5;
	vec2 texel = moon_blur / vec2(textureSize(moon_texture, 0));
	if (uv.x < -texel.x || uv.y < -texel.y || uv.x > 1.0 + texel.x || uv.y > 1.0 + texel.y) {
		return color;
	}
	// Softened: the middle and two rings of 8 taps (weights about a gaussian's).
	vec4 face = texture(moon_texture, uv) * 0.2;
	for (int k = 0; k < 8; k++) {
		vec2 dir = vec2(cos(float(k) * 0.7854), sin(float(k) * 0.7854)) * texel;
		face += texture(moon_texture, uv + dir * 0.5) * 0.06;
		face += texture(moon_texture, uv + dir) * 0.04;
	}
	vec3 lit = face.rgb * moon_color.rgb * moon_brightness;
	return mix(color, lit, face.a * moon_visibility);
}

// Rays and a horizontal streak, brightest at the sun.
float sun_rays(vec2 from_sun) {
	float angle = atan(from_sun.y, from_sun.x);
	float rays = pow(abs(sin(angle * 6.0 + 0.4)), 10.0) * 0.6 + pow(abs(sin(angle * 9.0 - TIME * 0.05)), 18.0) * 0.4;
	float streak = exp(-abs(from_sun.y) / 5.0) * exp(-abs(from_sun.x) / 330.0);
	return rays * exp(-length(from_sun) / 130.0) * 0.5 + streak * 0.4;
}

void fragment() {
	vec3 color = painted_sky(UV);
	vec2 px = to_reference_px(UV);
	if (star_amount > 0.0 && star_visibility > 0.0) {
		float fade = (1.0 - smoothstep(0.55, 0.85, UV.y)) * star_visibility;
		// None around the moon: its light drowns them out (and its disk covers them).
		float from_moon = length(px - to_reference_px(moon_position));
		fade *= 1.0 - moon_visibility * (1.0 - smoothstep(moon_radius * 2.0, moon_radius * 6.0, from_moon));
		color += stars(px, UV.y) * fade * vec3(0.88, 0.92, 1.0);
	}
	if (moon_diffuse > 0.0) {
		float from_moon = length(px - to_reference_px(moon_position));
		float diffuse = exp(-from_moon / moon_diffuse_radius) * 0.7 + exp(-from_moon / (moon_diffuse_radius * 0.4)) * 0.3;
		color += moon_color.rgb * diffuse * moon_diffuse * moon_diffuse_brightness;
	}
	if (moon_visibility > 0.0) {
		color = add_moon(color, px);
	}
	color = add_sun_glow(color, UV);
	vec2 from_sun = px - to_reference_px(sun_position);
	color += sun_color.rgb * sun_rays(from_sun) * flare_strength * sun_visibility;
	// The disk covers its own rays.
	float d = length(from_sun);
	// A wide, soft edge: the halo in add_sun_glow carries it on outward.
	float disk = 1.0 - smoothstep(sun_radius - 9.0, sun_radius + 8.0, d);
	color = mix(color, mix(sun_color.rgb, vec3(1.0), 0.7), disk * sun_visibility);

	// Slight noise hides banding in the smooth gradients.
	color += (hash(FRAGCOORD.xy) - 0.5) / 255.0;
	COLOR = vec4(color, 1.0);
}
