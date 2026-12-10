shader_type canvas_item;
// Rain on the lens (WeatherFx): two layers of procedural drops that refract the frame, bead and
// slide down; at speed they are blown outward from the screen centre with short tails. One screen
// read per pixel, no textures. Each drop lives inside its own grid cell (no neighbour search).

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float amount = 1.0;     // 0 off .. 1 heavy (share of cells holding a drop)
uniform float speed = 0.0;      // 0..1 smoothed speed
uniform float density = 1.0;    // grid scale: lower on phones (bigger, fewer drops)

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

// One drop per cell: (uv offset xy, coverage).
vec3 drops(vec2 uv, float rows, float t, float seed, float ar) {
	vec2 p = vec2(uv.x * ar, uv.y) * rows;
	vec2 cell = floor(p);
	vec2 f = fract(p) - 0.5;
	float r = h(cell + seed);
	float life = fract(t * (0.1 + r * 0.16) + r * 7.0);
	float alive = smoothstep(0.0, 0.04, life) * (1.0 - smoothstep(0.5, 1.0, life));
	vec2 cc = (cell + 0.5) / rows;
	cc.x /= ar;
	vec2 out_dir = normalize(cc - vec2(0.5, 0.48) + vec2(1e-4));
	vec2 flow = normalize(mix(vec2(0.0, 1.0), out_dir, clamp(speed * 1.4, 0.0, 1.0)));
	vec2 pos = (vec2(h(cell + seed + 3.1), h(cell + seed + 5.7)) - 0.5) * 0.36
		+ flow * (life - 0.25) * (0.12 + 0.3 * speed);
	float rad = mix(0.07, 0.19, h(cell + seed + 9.3)) * step(1.0 - amount * 0.55, r);
	vec2 d = f - pos;
	float behind = dot(d, -flow);
	d += flow * clamp(behind, 0.0, rad * (0.6 + 3.0 * speed));
	float dist = length(d);
	float m = smoothstep(rad, rad * 0.6, dist) * alive;
	vec2 n = d / max(rad, 1e-3);
	vec2 off = -n * (rad / rows) * 1.6 * m;
	off.x /= ar;
	return vec3(off, m);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float ar = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec3 a = drops(uv, 7.0 * density, TIME, 1.7, ar);
	vec3 b = drops(uv, 13.0 * density, TIME * 1.25, 4.2, ar);
	vec2 off = (a.xy + b.xy) * amount;
	float m = max(a.z, b.z) * amount;
	vec3 base = textureLod(screen, uv, 0.0).rgb;
	if (m < 0.001) {
		COLOR = vec4(base, 1.0);
	} else {
		vec3 bead = textureLod(screen, uv + off, 0.0).rgb * 1.1 + vec3(0.01, 0.012, 0.016);
		float rim = smoothstep(0.15, 0.5, m) * (1.0 - smoothstep(0.5, 0.95, m));
		COLOR = vec4(mix(base, bead, m) * (1.0 - rim * 0.25), 1.0);
	}
}
