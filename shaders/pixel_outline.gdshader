shader_type spatial;
// Full-screen post process for the low-res pixel viewport:
// dark outlines on depth discontinuities, light highlights on crease (normal) edges.
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest;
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

vec3 view_normal(vec2 uv) {
	return normalize(texture(normal_tex, uv).xyz * 2.0 - 1.0);
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec2 uv = SCREEN_UV;
	vec3 col = texture(screen_tex, uv).rgb;
	float d = lin_depth(uv, INV_PROJECTION_MATRIX);
	vec3 n = view_normal(uv);

	vec2 offs[4] = vec2[](vec2(1.0, 0.0), vec2(-1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -1.0));
	float depth_diff = 0.0;
	float normal_edge = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 nuv = uv + offs[i] * px;
		float nd = lin_depth(nuv, INV_PROJECTION_MATRIX);
		depth_diff += clamp(nd - d, 0.0, 10.0);
		vec3 nn = view_normal(nuv);
		vec3 diff = n - nn;
		// bias so only one side of a crease lights up (up-left facing edge)
		float bias = dot(diff, normalize(vec3(1.0, 1.0, 1.0)));
		float not_behind = step(d - 0.02 * d, nd);
		normal_edge += clamp(smoothstep(-0.01, 0.01, bias) * length(diff) * not_behind, 0.0, 1.0);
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
