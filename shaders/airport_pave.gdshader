shader_type spatial;
// Airport pavement + paint. Meshes live in ground space (identity transform)
// and carry their base colour in COLOR.rgb and a surface code in COLOR.a:
//   < 0.1  apron concrete (5 m slabs, seams, stains)
//   < 0.3  shoulder / verge (gravel, sand or snow by colour)
//   < 0.5  taxiway asphalt
//   < 0.8  runway asphalt (grooves, rubber deposits in the touchdown zone)
//   >= 0.9 paint (crisp markings, a little worn)
// Weather: wet darkening + reflective puddles with rain ripples, snow patches.
render_mode cull_disabled;

uniform vec3 tint = vec3(1.0);
uniform float wet = 0.0;
uniform float rain = 0.0;
uniform float snow = 0.0;
uniform float runway_z = 79.0;
uniform vec4 pools[8];
uniform int pool_n = 0;
uniform vec3 pool_color = vec3(1.0, 0.78, 0.5);
uniform float moon = 0.0;
uniform vec3 sky_refl = vec3(0.3, 0.34, 0.4);  // fake reflection colour in puddles          // night sky glow so the ground never goes black

varying vec3 gp;
varying vec4 vc;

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

void vertex() {
	gp = VERTEX;
	vc = COLOR;
}

void fragment() {
	vec2 p = gp.xz;
	vec2 q = floor(p * 8.0) / 8.0;           // 0.125 m pixels
	float grain = hash(q);
	float code = vc.a;
	vec3 col = vc.rgb;
	float rough = 0.9;
	bool paint = code > 0.85;
	float puddle_ok = 1.0;
	if (paint) {
		float wear = fbm(p * 1.3);
		col = mix(col, col * 0.55 + vec3(0.12), smoothstep(0.6, 0.78, wear) * 0.7);
		if (grain < 0.08) col *= 0.82;
		rough = 0.65;
	} else if (code < 0.1) {
		vec2 slab = floor(p / 5.0);
		vec2 f = fract(p / 5.0);
		col *= 0.95 + hash(slab) * 0.09;
		col *= 0.97 + grain * 0.05;
		float seam = step(f.x, 0.012) + step(f.y, 0.012) + step(0.988, f.x) + step(0.988, f.y);
		col *= 1.0 - clamp(seam, 0.0, 1.0) * 0.32;
		float stain = smoothstep(0.66, 0.74, fbm(p * 0.22 + 4.0));
		col = mix(col, col * vec3(0.62, 0.6, 0.58), stain * 0.7);
		// drain grates every 30 m
		vec2 gd = abs(mod(p + 15.0, 30.0) - 15.0);
		if (max(gd.x, gd.y) < 0.45) {
			col = vec3(0.16, 0.16, 0.17) * (step(0.5, fract(p.x * 5.0)) * 0.6 + 0.6);
		} else if (max(gd.x, gd.y) < 0.55) {
			col *= 0.75;
		}
		// tyre scuffs
		if (hash(floor(p * vec2(0.6, 6.0))) > 0.985) col *= 0.85;
	} else if (code < 0.3) {
		col *= 0.88 + grain * 0.2;
		if (hash(q + 1.7) < 0.06) col *= 0.8;
		rough = 0.95;
		puddle_ok = 0.0;
	} else {
		// asphalt
		col *= 0.92 + grain * 0.12;
		vec2 pc = floor(p / 9.0);
		float ph = hash(pc + 2.0);
		vec2 pf = fract(p / 9.0);
		if (ph < 0.18 && pf.x > 0.2 && pf.x < 0.8 && pf.y > 0.3 && pf.y < 0.75) col *= 0.88;  // patch repairs
		col *= 0.94 + fbm(p * 0.08) * 0.1;
		// sealed cracks (dark squiggles) + paving lane joints
		float cr = abs(vnoise(q * 0.32 + 3.1) - 0.5);
		float cr2 = abs(vnoise(q.yx * 0.45 + 7.7) - 0.5);
		float crack = (1.0 - step(0.018, cr)) * step(0.45, vnoise(q * 0.05 + 1.3));
		crack = max(crack, (1.0 - step(0.014, cr2)) * step(0.55, vnoise(q * 0.04 + 9.1)));
		col = mix(col, vec3(0.07, 0.07, 0.08), crack * 0.6);
		float joint = 1.0 - step(0.06, abs(fract(p.y / 7.5 + 0.5) - 0.5) * 7.5);
		col *= 1.0 - joint * 0.12;
		if (code > 0.5) {
			// grooves across the runway + rubber in the touchdown zone
			col *= 0.97 + step(0.5, fract(p.x * 2.0)) * 0.03;
			float dz = abs(p.y - runway_z);
			float tdz = smoothstep(-40.0, -110.0, p.x) * smoothstep(-700.0, -300.0, p.x);
			float tracks = smoothstep(7.5, 4.0, dz) * smoothstep(0.6, 2.0, dz);
			float rub = tracks * tdz * (0.55 + 0.45 * vnoise(vec2(p.x * 0.05, p.y * 1.5)));
			col = mix(col, vec3(0.08, 0.08, 0.09), rub * 0.75);
		}
		rough = 0.85;
	}
	// snow / slush patches
	if (snow > 0.0 && !paint) {
		float s = fbm(p * 0.35 + vec2(0.0, 3.0));
		float streak = vnoise(vec2(p.x * 0.08, p.y * 1.4));
		float cover = smoothstep(0.58, 0.68, s * 0.7 + streak * 0.45) * snow;
		col = mix(col, vec3(0.86, 0.9, 0.96) * (0.95 + grain * 0.06), cover);
		rough = mix(rough, 0.6, cover);
		puddle_ok *= 1.0 - cover;
	} else if (snow > 0.0) {
		float s2 = smoothstep(0.62, 0.7, fbm(p * 0.35 + vec2(0.0, 3.0)));
		col = mix(col, vec3(0.86, 0.9, 0.96), s2 * snow * 0.8);
	}
	// wet look + puddles with rain ripples
	vec3 nrm_d = vec3(0.0);
	float pud = 0.0;
	float ripple = 0.0;
	if (wet > 0.0) {
		col *= mix(1.0, 0.6, wet);
		rough = mix(rough, 0.22, wet);
		float pn = fbm(p * 0.16 + 11.0);
		pud = smoothstep(0.57, 0.62, pn) * wet * puddle_ok;
		if (pud > 0.0) {
			col = mix(col, col * 0.45 + vec3(0.02, 0.025, 0.035), pud);
			rough = mix(rough, 0.02, pud);
			if (rain > 0.0) {
				vec2 cell = floor(p * 1.4);
				for (int k = 0; k < 2; k++) {
					vec2 c2 = cell + vec2(float(k), 0.0);
					vec2 ctr = (c2 + vec2(hash(c2), hash(c2 + 5.0))) / 1.4;
					float t = fract(TIME * 1.1 + hash(c2 + 9.0));
					vec2 dv = p - ctr;
					float r = length(dv);
					float ring = smoothstep(0.05, 0.0, abs(r - t * 0.5)) * (1.0 - t);
					nrm_d.xz += normalize(dv + 1e-4) * ring * 0.6 * rain;
					ripple += ring;
				}
			}
		}
	}
	ALBEDO = col * tint;
	ROUGHNESS = rough;
	SPECULAR = 0.5 + wet * 0.3;
	if (wet > 0.0) {
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(nrm_d, 0.0)).xyz);
	}
	vec3 em = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		if (i >= pool_n) break;
		float d = length(p - pools[i].xy) / pools[i].z;
		em += pool_color * pools[i].w * pow(clamp(1.0 - d, 0.0, 1.0), 1.6);
	}
	EMISSION = (em + vec3(0.55, 0.68, 1.0) * moon) * col * (1.0 + wet * 1.5);
	// puddles mirror the sky and the floodlights (no SSR in every renderer)
	float streak = 0.75 + 0.25 * sin(p.x * 0.7 + p.y * 0.2);
	EMISSION += (sky_refl * streak + em * 0.55) * pud * (1.0 + ripple * 1.5);
}
