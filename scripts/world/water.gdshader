shader_type spatial;
// Night river under the bridge chunks (WorldScenery / Highway bridge set): near-black water with
// slow wind ripples, very smooth so the sky panorama (city lights) and SSR streak across it.

uniform vec3 deep : source_color = vec3(0.004, 0.008, 0.014);
uniform float ripple = 0.12;

varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz * 0.35;
	float t = TIME * 0.25;
	float a = vnoise(p + vec2(t, t * 0.6));
	float b = vnoise(p * 2.3 - vec2(t * 0.8, t * 1.3));
	vec2 n = vec2(a - 0.5, b - 0.5) * ripple;
	ALBEDO = deep;
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	NORMAL_MAP = vec3(0.5 + n.x, 0.5 + n.y, 1.0);
}
