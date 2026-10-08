shader_type spatial;
// Glowing airfield light tops (MultiMesh). Instance colour = light colour,
// INSTANCE_CUSTOM: x = phase, y = mode (0 steady, 1 beacon flash,
// 2 wig-wag, 3 sequenced flasher "rabbit", 4 slow pulse), z = brightness.
render_mode unshaded, shadows_disabled;

uniform float energy = 3.0;

varying vec4 inst;

void vertex() {
	inst = INSTANCE_CUSTOM;
}

void fragment() {
	float mode = inst.y;
	float ph = inst.x;
	float k = 1.0;
	if (mode > 0.5 && mode < 1.5) {
		k = step(fract(TIME * 0.9 + ph), 0.12) * 1.6 + 0.08;
	} else if (mode > 1.5 && mode < 2.5) {
		k = step(0.5, fract(TIME * 0.8 + ph)) * 1.2 + 0.05;
	} else if (mode > 2.5 && mode < 3.5) {
		float f = fract(TIME * 1.0 - ph);
		k = step(f, 0.06) * 3.0 + 0.0;
	} else if (mode > 3.5) {
		k = 0.6 + 0.4 * sin(TIME * 3.0 + ph * 6.28);
	}
	ALBEDO = COLOR.rgb * energy * k * max(inst.z, 0.05);
}
