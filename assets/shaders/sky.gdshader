shader_type canvas_item;
// Full-screen sky: blends two painted backgrounds, then adds stars, sun rays and the sun.
// All uniforms except star tuning are set by Atmosphere.

#include "sky_common.gdshaderinc"

uniform float star_amount : hint_range(0.0, 1.0) = 0.0;
uniform float flare_strength : hint_range(0.0, 2.0) = 0.1;
uniform float star_cell = 26.0;
uniform float flicker_speed = 2.2;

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
	if (star_amount > 0.0) {
		float fade = 1.0 - smoothstep(0.55, 0.85, UV.y);
		color += stars(px, UV.y) * fade * vec3(0.88, 0.92, 1.0);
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
