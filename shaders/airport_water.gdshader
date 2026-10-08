shader_type spatial;
// Sea next to the tropical runway: turquoise shallows to deep blue, animated
// waves and foam lines along the coast polyline (same SDF as the ground).
render_mode cull_disabled;

uniform vec2 origin = vec2(0.0);
uniform vec2 coast[8];
uniform int coast_n = 0;
uniform vec3 tint = vec3(1.0);
uniform float night = 0.0;

varying vec3 gp;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		s += vnoise(p) * a;
		p *= 2.03;
		a *= 0.5;
	}
	return s;
}

float coast_d(vec2 p) {
	if (coast_n < 2) return 100.0;
	float best = 1e9;
	float sgn = -1.0;
	for (int i = 0; i < 7; i++) {
		if (i >= coast_n - 1) break;
		vec2 a = coast[i];
		vec2 b = coast[i + 1];
		vec2 ab = b - a;
		float t = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
		float d = length(p - a - ab * t);
		if (d < best) {
			best = d;
			sgn = (ab.x * (p.y - a.y) - ab.y * (p.x - a.x)) > 0.0 ? 1.0 : -1.0;
		}
	}
	return best * sgn + (fbm(p * 0.04) - 0.5) * 9.0;
}

void vertex() {
	gp = VERTEX + vec3(origin.x, 0.0, origin.y);
}

void fragment() {
	vec2 p = gp.xz;
	vec2 q = floor(p * 4.0) / 4.0;
	float d = coast_d(p);
	float depth = clamp(d / 140.0, 0.0, 1.0);
	vec3 shallow = vec3(0.30, 0.86, 0.80);
	vec3 mid = vec3(0.10, 0.62, 0.78);
	vec3 deep = vec3(0.05, 0.30, 0.55);
	vec3 col = mix(shallow, mid, smoothstep(0.0, 0.25, depth));
	col = mix(col, deep, smoothstep(0.25, 1.0, depth));
	float t = TIME;
	float w = fbm(q * 0.25 + vec2(t * 0.15, t * 0.08)) - fbm(q * 0.31 - vec2(t * 0.1, -t * 0.12));
	col *= 0.94 + w * 0.25;
	// foam: shore line + incoming wave bands
	float band = sin(d * 0.55 - t * 1.8 + fbm(p * 0.05) * 6.0);
	float foam = smoothstep(4.0, 0.0, d) * 0.9;
	foam += smoothstep(0.92, 0.99, band) * smoothstep(26.0, 3.0, d);
	foam = clamp(foam * step(0.35, hash(q + floor(t * 3.0))) + smoothstep(1.5, 0.0, d), 0.0, 1.0);
	col = mix(col, vec3(0.95, 0.98, 1.0), foam);
	// sparkles
	float sp = step(0.995, hash(q + floor(t * 4.0) * 0.37)) * (1.0 - night);
	col += vec3(sp) * 0.6;
	ALBEDO = col * tint * mix(1.0, 0.35, night);
	ROUGHNESS = mix(0.08, 0.6, foam);
	SPECULAR = 0.8;
	vec3 nd = vec3(w * 0.6, 0.0, fbm(q * 0.4 + t * 0.2) - 0.5) * 0.5;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(nd, 0.0)).xyz);
}
