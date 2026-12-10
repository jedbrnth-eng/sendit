shader_type spatial;
// Damp night asphalt. World-space UVs (seamless across streamed chunks), a low-frequency
// puddle mask plus wetter wheel ruts in every lane: wet areas go dark, near-mirror smooth and
// flat-normalled so SSR and the lamp speculars stretch into long streaks toward the camera.
// Weather (scripts/world/weather.gd) sets `wetness` and `rain`. `streaks` adds analytic
// reflections of the median lamp heads (a lattice every 50 m at x = +-lamp_x): the long amber
// smears of a wet road at night, without SSR, so they also show on phones and LOW quality.
// Rain adds animated impact ripples near the camera.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_roughness_r, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(0.5, 0.5, 0.53);
uniform float tile_m = 6.0;
uniform float wetness = 0.55;        // 0 dry .. 1 soaked
uniform float puddle_scale = 0.07;   // puddle noise frequency (1/m)
uniform float lane0 = 1.6;           // x of first lane edge (RoadSpec.MEDIAN_HALF + INNER_SHOULDER)
uniform float lane_w = 3.7;
uniform float dry_rough = 0.62;
uniform float wet_rough = 0.05;
uniform float rain = 0.0;            // 0..1 impact ripples
uniform float streaks = 0.0;         // analytic lamp reflections (0 off)
uniform vec3 lamp_color : source_color = vec3(1.0, 0.6, 0.28);
uniform float lamp_x = 6.0;          // Highway.ARM_REACH
uniform float lamp_h = 10.9;         // lens height (Highway.POLE_H - 0.1)
uniform float lamp_pitch = 50.0;     // Highway.LAMP_SPACING; lamps at z = -25 - 50 n

varying vec3 wpos;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	return vnoise(p) * 0.55 + vnoise(p * 2.13 + 7.1) * 0.3 + vnoise(p * 4.7 + 3.3) * 0.15;
}

// Rain impact rings: one expanding ring per 0.5 m cell, slope returned as a 2D normal tilt.
vec2 ripples(vec2 p, float t) {
	vec2 cell = floor(p * 2.0);
	vec2 f = fract(p * 2.0) - 0.5;
	float r = hash(cell);
	vec2 c = (vec2(hash(cell + 1.7), hash(cell + 4.1)) - 0.5) * 0.5;
	float life = fract(t * (0.9 + r) + r * 13.0);
	vec2 d = f - c;
	float dist = length(d);
	float on = step(0.55, hash(cell + floor(t * (0.9 + r) + r * 13.0)));  // not every cell every cycle
	float ring = sin((dist - life * 0.4) * 70.0) * exp(-pow((dist - life * 0.4) * 18.0, 2.0)) * (1.0 - life) * on;
	return d / max(dist, 1e-3) * ring;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wpos.xz / tile_m;
	vec3 base = texture(albedo_tex, uv).rgb * tint;
	float r_tex = texture(rough_tex, uv).r;

	// Puddles: stretched along the road so they read as long sheens at speed.
	float p = fbm(wpos.xz * vec2(puddle_scale, puddle_scale * 0.35));
	float puddle = smoothstep(0.52 - wetness * 0.12, 0.66 - wetness * 0.1, p);
	// Wheel ruts: two polished bands per lane, 0.9 m either side of lane centre.
	float lx = fract((abs(wpos.x) - lane0) / lane_w) * lane_w;
	float rut = max(exp(-pow((lx - 0.95) / 0.38, 2.0)), exp(-pow((lx - 2.75) / 0.38, 2.0)));
	rut *= step(lane0, abs(wpos.x)) * step(abs(wpos.x), lane0 + lane_w * 4.0);
	float wet = clamp(wetness * (0.45 + 0.55 * rut) + puddle * wetness * 1.8, 0.0, 1.0);

	ALBEDO = base * mix(1.0, 0.45, wet);
	ROUGHNESS = mix(dry_rough * (0.75 + 0.5 * r_tex), wet_rough, wet);
	SPECULAR = 0.5;
	vec3 nm = mix(texture(normal_tex, uv).rgb, vec3(0.5, 0.5, 1.0), wet * 0.85);
	float cam_d = length(CAMERA_POSITION_WORLD - wpos);
	if (rain > 0.0) {
		vec2 rp = ripples(wpos.xz, TIME) + ripples(wpos.xz * 1.37 + 3.3, TIME * 1.1);
		nm.xy += rp * 0.12 * rain * wet * (1.0 - smoothstep(6.0, 20.0, cam_d));
	}
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = 1.0;

	if (streaks > 0.0) {
		// Mirror the view ray off the (flat) wet road and find where it meets the lamp plane.
		vec3 v = normalize(CAMERA_POSITION_WORLD - wpos);
		vec3 rdir = vec3(-v.x, v.y, -v.z);
		float ry = max(rdir.y, 0.02);
		float t = (lamp_h - wpos.y) / ry;
		vec3 hit = wpos + rdir * t;
		// Ripples and the asphalt grain wobble the reflection a little.
		hit.xz += (nm.xy - 0.5) * t * 0.04;
		float dx = min(abs(hit.x - lamp_x), abs(hit.x + lamp_x));
		float dz = mod(hit.z, lamp_pitch) - lamp_pitch * 0.5;
		// Roughness spreads the lobe by an angle; projected onto the lamp plane that is t * angle
		// across the road and t * angle / ry along it, so at grazing angles every lamp head
		// smears into a long streak toward the camera (capped below the lamp spacing).
		float ang = mix(0.012, 0.05, 1.0 - wet);
		float sx = 0.45 + t * ang;
		float sz = min((0.45 + t * ang) / ry * 2.2, lamp_pitch * 0.6);
		float g = exp(-(dx * dx) / (sx * sx) - (dz * dz) / (sz * sz));
		float fade = exp(-t * 0.0045) * smoothstep(0.15, 0.7, wet) * (1.0 - smoothstep(0.0, 0.03, -v.y));
		EMISSION = lamp_color * g * fade * streaks * 2.6;
	}
}
