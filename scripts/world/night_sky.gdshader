shader_type sky;
// City-night panorama above the horizon; below it, fade to dark ground haze so the HDRI's
// own ground (promenade, people) never shows past the end of our geometry.
// Weather (scripts/world/weather.gd): the panorama is tinted and mixed with a gradient sky
// (top -> horizon, plus a sunset band low on the horizon toward the sun for dusk).

uniform sampler2D panorama : source_color, filter_linear, hint_default_black;
uniform float energy = 0.55;
uniform float rotation = 0.0;
uniform float horizon_lift = 0.012;
uniform vec3 ground_color : source_color = vec3(0.012, 0.012, 0.018);
uniform vec3 haze_color : source_color = vec3(0.10, 0.07, 0.12);
uniform float pano_mix = 1.0;                                  // share of the HDRI kept
uniform vec3 pano_tint : source_color = vec3(1.0);
uniform vec3 top_color : source_color = vec3(0.0);             // gradient sky (added)
uniform vec3 horizon_color : source_color = vec3(0.0);
uniform vec3 band_color : source_color = vec3(0.0);            // sunset glow toward the sun
uniform vec3 sun_dir = vec3(0.0, 0.1, -1.0);                   // toward the sun (world)

void sky() {
	vec3 d = EYEDIR;
	float c = cos(rotation), s = sin(rotation);
	vec3 dr = d;
	dr.xz = mat2(vec2(c, -s), vec2(s, c)) * d.xz;
	float y = dr.y + horizon_lift;
	vec2 uv = vec2(atan(dr.x, -dr.z) / (2.0 * PI) + 0.5, acos(clamp(y, -1.0, 1.0)) / PI);
	vec3 pano = texture(panorama, uv).rgb * energy * pano_tint;
	// Keep the bright city lights of the HDRI even where the gradient replaces its sky.
	float lum = dot(pano, vec3(0.3, 0.55, 0.15));
	float keep = mix(pano_mix, 1.0, smoothstep(0.08, 0.5, lum) * (1.0 - smoothstep(0.08, 0.2, y)) * pano_mix);
	vec3 grad = mix(horizon_color, top_color, smoothstep(0.0, 0.45, y));
	vec2 flat_d = normalize(d.xz + vec2(1e-5));
	vec2 flat_s = normalize(sun_dir.xz + vec2(1e-5));
	float toward = max(dot(flat_d, flat_s), 0.0);
	grad += band_color * exp(-max(y, 0.0) * 9.0) * (0.25 + 0.75 * pow(toward, 3.0));
	vec3 upper = pano * keep + grad;
	float above = smoothstep(-0.005, 0.03, y);
	float haze = exp(-abs(y) * 28.0);
	vec3 below = mix(ground_color, haze_color, haze);
	COLOR = mix(below, upper, above) + haze_color * haze * 0.35 * above;
}
