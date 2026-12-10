shader_type canvas_item;
// Full-screen post: speed-scaled radial blur and chromatic aberration at the edges only (the
// centre, where the player looks, stays sharp), wind streaks racing out from the centre, vignette,
// film grain. `taps` = 1 is the phone path (SpeedFx LITE): no blur loop, no aberration.
// `punch` (0..1) is the slow-mo / big-near-miss hit: stronger aberration, a cool desaturated tint.

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float amount = 0.0;            // 0..1 speed intensity, driven by SpeedFx
uniform vec2 focus = vec2(0.5, 0.47);
uniform float blur = 0.035;
uniform float aberration = 0.0035;
uniform float vignette = 0.38;
uniform float grain = 0.03;
uniform float lines = 0.45;            // wind streak brightness at full speed
uniform int taps = 8;                  // radial blur samples (1 = off)
uniform float punch = 0.0;
uniform float streaks = 0.0;          // wind streak intensity 0..1 (starts lower than the blur)

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec2 d = uv - focus;
	float r = length(d * aspect) / length(vec2(0.5) * aspect);   // 0 centre .. ~1 corners
	float edge = smoothstep(0.3, 0.95, r);

	vec3 col;
	if (taps > 1) {
		// Radial blur toward the focus point.
		float k = blur * edge * (amount + punch * 0.6);
		col = vec3(0.0);
		for (int i = 0; i < taps; i++) {
			col += texture(screen, uv - d * k * float(i) / float(taps - 1)).rgb;
		}
		col /= float(taps);
		// Chromatic aberration grows with distance from centre and with speed.
		float ca = aberration * edge * (0.35 + 0.65 * amount + 2.5 * punch);
		col.r = mix(col.r, texture(screen, uv + d * ca).r, 0.8);
		col.b = mix(col.b, texture(screen, uv - d * ca).b, 0.8);
	} else {
		col = texture(screen, uv).rgb;
	}

	// Wind streaks: sparse thin rays whose bright head races outward, each at its own speed.
	float ang = atan(d.y * aspect.y, d.x * aspect.x) * 11.459;   // 72 segments around the circle
	float seg = floor(ang);
	float h = hash(vec2(seg, 3.7));
	float on = step(0.6, h);
	float head = fract(TIME * (0.9 + 1.4 * h) + h * 13.0) * 1.3;
	float rr = (r - 0.3) / 0.75;
	float tail = smoothstep(head - 0.55, head, rr) * (1.0 - smoothstep(head, head + 0.015, rr));
	float across = 1.0 - abs(fract(ang) - 0.5) * 2.0;
	float streak = on * tail * pow(across, 6.0) * smoothstep(0.35, 0.75, r);

	// Slow-mo punch: cool, slightly desaturated, darker edges.
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(lum) * vec3(0.85, 0.95, 1.12), punch * 0.45);

	col *= 1.0 - (vignette + punch * 0.25) * smoothstep(0.45, 1.15, r);
	col += vec3(0.85, 0.92, 1.0) * streak * streaks * lines * 3.0;  // after the vignette: they stay crisp
	col += (hash(uv * 1000.0 + fract(TIME) * 37.0) - 0.5) * grain;
	COLOR = vec4(col, 1.0);
}
