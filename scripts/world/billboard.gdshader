shader_type spatial;
// Lit billboard face (WorldScenery): fictional ad artwork drawn in the shader so every billboard
// shares one material. Per-instance colours: a two-tone diagonal field, a bold accent band, fine
// print/LED grain, and the uplight pool from the catwalk lamps under the board. Text is Label3D.
render_mode shadows_disabled;

instance uniform vec4 bg0 : source_color = vec4(0.05, 0.05, 0.08, 1.0);
instance uniform vec4 bg1 : source_color = vec4(0.25, 0.02, 0.1, 1.0);
instance uniform vec4 accent : source_color = vec4(1.0, 0.8, 0.1, 1.0);
instance uniform float art = 0.0;     // 0 band low, 1 diagonal slash, 2 sun disc, 3 grid
uniform float energy = 1.6;
uniform float neon = 0.0;                 // NEON CITY: brighter, more saturated

float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 uv = UV;   // 0..1 across the face (x along, y down)
	vec3 col = mix(bg0.rgb, bg1.rgb, smoothstep(0.0, 1.0, uv.x * 0.7 + (1.0 - uv.y) * 0.3));
	float lay = art;
	if (lay < 0.5) {
		float band = smoothstep(0.70, 0.705, uv.y) * (1.0 - smoothstep(0.86, 0.865, uv.y));
		col = mix(col, accent.rgb, band);
	} else if (lay < 1.5) {
		float s = uv.x * 0.45 - uv.y * 0.3;
		float slash = smoothstep(0.42, 0.425, s) * (1.0 - smoothstep(0.52, 0.525, s));
		col = mix(col, accent.rgb, slash);
	} else if (lay < 2.5) {
		float d = length((uv - vec2(0.8, 0.45)) * vec2(2.67, 1.0));
		col = mix(col, accent.rgb, smoothstep(0.34, 0.33, d));
		col = mix(col, bg1.rgb * 0.6, smoothstep(0.34, 0.33, d) * step(0.5, fract(uv.y * 14.0)) * step(0.45, uv.y));
	} else {
		vec2 g = abs(fract(uv * vec2(24.0, 9.0)) - 0.5);
		float grid = smoothstep(0.47, 0.49, max(g.x, g.y));
		col += accent.rgb * grid * 0.12;
		col = mix(col, accent.rgb, smoothstep(0.92, 0.925, uv.y));
	}
	// Print grain + soft frame vignette.
	col *= 0.92 + 0.08 * h(floor(uv * vec2(600.0, 225.0)));
	vec2 e = min(uv, 1.0 - uv) * vec2(2.67, 1.0);
	col *= smoothstep(0.0, 0.08, min(e.x, e.y)) * 0.35 + 0.65;
	// Uplights: three pools from the catwalk lamps, brightest at the bottom edge.
	float up = 0.0;
	for (int i = 0; i < 3; i++) {
		float cx = 0.18 + 0.32 * float(i);
		up += exp(-pow((uv.x - cx) * 3.2, 2.0)) * smoothstep(-0.2, 1.0, uv.y);
	}
	float lit = 0.55 + 0.6 * up;
	col = mix(col, col * vec3(1.05, 1.1, 1.25), neon * 0.3);
	ALBEDO = col * 0.15;
	ROUGHNESS = 0.55;
	EMISSION = col * lit * energy * (1.0 + neon * 0.8);
}
