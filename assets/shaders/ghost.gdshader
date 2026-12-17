// A dead character's ghost (DeathGhosts): set on a CanvasGroup holding copies of its body
// sprites, so the body is see-through as one shape (overlapping limbs don't add up).
// Pale and tinted, its outline wavers, and from the waist down it frays into drifting
// wisps. Unshaded: night doesn't hide it.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec4 tint : source_color = vec4(0.72, 0.86, 1.0, 1.0);
// How much of the body's own shading shows through the tint (0 flat tint, 1 its shading).
uniform float shading : hint_range(0.0, 1.0) = 0.55;
uniform float brightness = 1.25;
// A white flash (0 none .. 1 solid white, and more opaque), e.g. breaking free in Nav.
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float alpha : hint_range(0.0, 1.0) = 0.5;
// How far (px) the outline wavers: at the top, and at the bottom.
uniform float waver_top = 2.0;
uniform float waver_bottom = 10.0;
// Where (0 top .. 1 bottom of the body) fraying starts, and how ragged it gets.
uniform float fray_start : hint_range(0.0, 1.0) = 0.4;
uniform float raggedness : hint_range(0.0, 1.0) = 0.8;
// The legs fade smoothly to nothing: fully shown above fade_start, gone by fade_end
// (0 top .. 1 bottom of the body).
uniform float fade_start : hint_range(0.0, 1.0) = 0.55;
uniform float fade_end : hint_range(0.0, 1.2) = 1.0;
// The body's head (xy) and feet (zw) on screen (px), set each frame: fraying runs along
// this line, so it follows a tilted or swimming body. A per-ghost offset so ghosts don't
// waver in step.
uniform vec4 axis = vec4(0.0, 0.0, 0.0, 200.0);
uniform float seed = 0.0;
// Screen px per world px (the camera's zoom), set each frame: the waver and the noise
// keep their size on the body however close the camera is.
uniform float scale = 1.0;
// A soft glow around the body (0 none): its strength, reach (px) and colour.
uniform float aura : hint_range(0.0, 1.0) = 0.0;
uniform float aura_radius = 12.0;
uniform vec4 aura_color : source_color = vec4(0.8, 1.0, 0.95, 1.0);

vec4 body_at(vec2 uv) {
	vec4 c = textureLod(screen_texture, uv, 0.0);
	if (c.a > 0.0001) {
		c.rgb /= c.a;  // the group's buffer is premultiplied
	}
	return c;
}

void fragment() {
	float t = TIME * 0.6 + seed * 17.0;
	// Body coordinates: x across the body, y from the head toward the feet (px).
	vec2 head = axis.xy;
	vec2 length_dir = axis.zw - head;
	float body_length = max(length(length_dir), 1.0);
	vec2 along_dir = length_dir / body_length;
	vec2 rel = FRAGCOORD.xy - head;
	vec2 body_px = vec2(dot(rel, vec2(-along_dir.y, along_dir.x)), dot(rel, along_dir));
	// 0 at the head .. 1 at the feet.
	float down = clamp(body_px.y / body_length, 0.0, 1.2);
	vec2 px = SCREEN_PIXEL_SIZE;
	// Noise in the body's own frame (it moves and scales with the body, not the screen).
	vec2 at = body_px / max(scale, 0.01) * 0.004;
	// Wavering: noise scrolling upward, stronger lower down.
	vec2 flow = at * vec2(1.6, 1.0) + vec2(seed, t * 0.35);
	vec2 n = vec2(texture(noise, flow).r, texture(noise, flow + vec2(0.37, 0.61)).r) - 0.5;
	float waver = mix(waver_top, waver_bottom, smoothstep(0.0, 1.0, down)) * scale;
	vec2 uv = SCREEN_UV + n * 2.0 * waver * px;
	vec4 c = body_at(uv);
	// Fraying: streaks of noise stretched upward eat the lower body away.
	float streak = texture(noise, vec2(at.x * 3.0 + seed, at.y * 0.6 - t * 0.5)).r;
	float fray = smoothstep(fray_start, 1.05, down);
	float keep = clamp(1.0 - fray * (1.0 + raggedness * (0.6 - streak) * 2.0), 0.0, 1.0);
	float light = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	vec3 color = tint.rgb * mix(1.0, light * 1.6, shading) * brightness;
	float a = c.a * (0.8 + 0.4 * streak) * keep * alpha * (1.0 - smoothstep(fade_start, fade_end, down));
	color = mix(color, vec3(1.0), flash);
	a = mix(a, c.a * keep * (1.0 - smoothstep(fade_start, fade_end, down)), flash * 0.75);
	if (aura > 0.0) {
		// A soft (roughly gaussian) blur of the body's shape: two rings of 12 taps.
		float glow = 0.0;
		for (int i = 0; i < 12; i++) {
			float angle = float(i) * 0.5236 + seed;
			vec2 dir = vec2(cos(angle), sin(angle)) * aura_radius * px;
			glow += textureLod(screen_texture, uv + dir * 0.45, 0.0).a * 0.6;
			glow += textureLod(screen_texture, uv + dir, 0.0).a * 0.25;
		}
		glow = clamp(glow / 10.2, 0.0, 1.0) * aura * alpha * mix(1.0, keep, 0.6);
		float out_a = a + glow * (1.0 - a);
		vec3 out_rgb = (color * a + aura_color.rgb * glow * (1.0 - a)) / max(out_a, 0.0001);
		COLOR = vec4(out_rgb, out_a);
	} else {
		COLOR = vec4(color, a);
	}
}
