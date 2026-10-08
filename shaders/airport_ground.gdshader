shader_type spatial;
// Airport ground (everything that is not paved): mowed grass (city), lush grass
// with sandy patches and a beach (tropical), or snow fields (winter). Pixel-art
// grain at 0.25 m, patchwork fields far away, wet darkening, fake light pools
// from the apron floodlights at night. Sea is cut out along the coast polyline.
render_mode cull_disabled;

uniform int theme = 0;            // 0 city, 1 tropical, 2 winter
uniform vec2 origin = vec2(0.0);  // mesh position in ground space
uniform vec3 tint = vec3(1.0);
uniform float wet = 0.0;
uniform vec2 coast[8];
uniform int coast_n = 0;
uniform vec4 pools[8];            // xz, radius, intensity (night light pools)
uniform int pool_n = 0;
uniform vec3 pool_color = vec3(1.0, 0.78, 0.5);
uniform float moon = 0.0;          // night sky glow so the ground never goes black
uniform vec4 airfield = vec4(-1600.0, -240.0, 60.0, 190.0);  // x0, z0, x1, z1 (inside the fence)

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

// signed distance to the coast: > 0 on the sea side
float coast_d(vec2 p) {
	if (coast_n < 2) return -1e5;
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
	vec2 q = floor(p * 4.0) / 4.0;          // 0.25 m pixels
	float grain = hash(q);
	float big = fbm(p * 0.018);
	float mid = fbm(p * 0.11);
	vec3 col;
	float rough = 0.95;
	if (theme == 2) {
		// snow: soft blue drifts, wind ripples, a few grass tips poking through
		vec3 snow_hi = vec3(0.93, 0.95, 0.98);
		vec3 snow_lo = vec3(0.70, 0.78, 0.90);
		float drift = smoothstep(0.25, 0.75, big * 0.7 + mid * 0.5);
		float ripple = sin(p.x * 0.9 + p.y * 0.35 + mid * 6.0) * 0.5 + 0.5;
		col = mix(snow_lo, snow_hi, drift * 0.75 + ripple * 0.15 + 0.1);
		col *= 0.97 + grain * 0.05;
		if (hash(q + 7.1) < 0.025 * (1.0 - drift)) col = vec3(0.42, 0.45, 0.34);
		rough = 0.7;
	} else {
		vec3 g1 = theme == 1 ? vec3(0.42, 0.70, 0.25) : vec3(0.40, 0.62, 0.30);
		vec3 g2 = theme == 1 ? vec3(0.55, 0.78, 0.30) : vec3(0.50, 0.70, 0.34);
		col = mix(g1, g2, smoothstep(0.3, 0.7, big));
		if (theme == 0) {
			// mowing stripes along the runway direction
			float stripe = step(0.5, fract(p.y / 9.0));
			col *= 0.95 + stripe * 0.08;
		}
		col *= 0.9 + grain * 0.14;
		if (hash(q + 3.3) < 0.04) col *= 0.82;                     // clumps
		if (mid > 0.68) col = mix(col, col * vec3(1.1, 1.0, 0.7), 0.6); // dry patches
		if (theme == 1) {
			float sandy = smoothstep(0.62, 0.7, fbm(p * 0.05 + 9.0));
			col = mix(col, vec3(0.90, 0.80, 0.58) * (0.94 + grain * 0.08), sandy);
		}
		// patchwork farmland outside the airfield fence
		vec2 dlo = airfield.xy - p;
		vec2 dhi = p - airfield.zw;
		float outside = max(max(dlo.x, dlo.y), max(dhi.x, dhi.y));
		float far = smoothstep(0.0, 6.0, outside);
		if (far > 0.0 && theme != 1) {
			vec2 cell = floor(p / vec2(90.0, 60.0));
			float h = hash(cell);
			vec3 fc = h < 0.3 ? vec3(0.78, 0.70, 0.38) : (h < 0.55 ? vec3(0.45, 0.62, 0.28) : (h < 0.75 ? vec3(0.55, 0.45, 0.32) : vec3(0.36, 0.55, 0.30)));
			fc *= 0.93 + 0.1 * step(0.5, fract(p.x / 3.0 + h));
			vec2 fr = fract(p / vec2(90.0, 60.0));
			float hedge = step(fr.x, 0.03) + step(fr.y, 0.04);
			fc = mix(fc, vec3(0.22, 0.38, 0.2), clamp(hedge, 0.0, 1.0));
			col = mix(col, fc, far);
		}
	}
	// beach + sea cut-out
	float cd = coast_d(p);
	if (coast_n > 1) {
		if (cd > 2.0) discard;
		float beach = smoothstep(-16.0, -12.0, cd);
		vec3 sand = vec3(0.96, 0.87, 0.66) * (0.95 + grain * 0.07);
		float wets = smoothstep(-4.0, 0.0, cd);
		sand = mix(sand, vec3(0.78, 0.66, 0.48), wets);
		col = mix(col, sand, beach);
	}
	col *= mix(1.0, 0.72, wet);
	ALBEDO = col * tint;
	ROUGHNESS = mix(rough, 0.55, wet);
	vec3 em = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		if (i >= pool_n) break;
		float d = length(p - pools[i].xy) / pools[i].z;
		em += pool_color * pools[i].w * pow(clamp(1.0 - d, 0.0, 1.0), 1.6);
	}
	EMISSION = (em + vec3(0.55, 0.68, 1.0) * moon) * col;
}
