shader_type spatial;
// Northern lights curtain: additive, waving bands, green to violet.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform float intensity = 0.0;
uniform float seed = 0.0;

void fragment() {
	vec2 uv = UV;
	float t = TIME * 0.6 + seed;
	float wave = sin(uv.x * 7.0 + t + sin(uv.x * 17.0 - t * 1.7) * 0.6);
	float rays = 0.55 + 0.45 * sin(uv.x * 90.0 + wave * 3.0);
	float shape = smoothstep(0.0, 0.25, uv.y) * smoothstep(1.0, 0.35, uv.y + wave * 0.12);
	vec3 col = mix(vec3(0.05, 1.3, 0.45), vec3(0.9, 0.12, 1.2), smoothstep(0.4, 1.0, uv.y));
	ALBEDO = col * shape * rays * intensity;
}
