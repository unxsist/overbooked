shader_type spatial;
// Full-screen post process for the low-res pixel viewport:
// Compatibility-renderer variant: depth outlines only.
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float depth_sensitivity = 0.012;
uniform float outline_strength = 0.55;
uniform float highlight_strength = 0.32;
uniform float max_outline_depth = 60.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float lin_depth(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}


void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec2 uv = SCREEN_UV;
	vec3 col = texture(screen_tex, uv).rgb;
	float d = lin_depth(uv, INV_PROJECTION_MATRIX);

	vec2 offs[4] = vec2[](vec2(1.0, 0.0), vec2(-1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -1.0));
	float depth_diff = 0.0;
	float normal_edge = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 nuv = uv + offs[i] * px;
		float nd = lin_depth(nuv, INV_PROJECTION_MATRIX);
		depth_diff += clamp(nd - d, 0.0, 10.0);
	}
	float depth_edge = step(depth_sensitivity * d, depth_diff) * step(d, max_outline_depth);
	normal_edge = step(0.35, normal_edge);

	vec3 outc = col;
	if (depth_edge > 0.5) {
		outc = col * (1.0 - outline_strength);
	} else if (normal_edge > 0.5) {
		outc = col * (1.0 + highlight_strength);
	}
	ALBEDO = outc;
}
