shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

// Painterly Brush-Eroded Flame & Steel Slash Shader for 3D Blade Ribbons, Crescents & Rings
uniform sampler2D noise_tex : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform float grain_strength : hint_range(0.0, 2.0) = 1.0;

varying vec4 v_color;
varying vec2 v_uv;

void vertex() {
	v_color = COLOR;
	v_uv = UV;
}

void fragment() {
	vec2 uv_a = vec2(v_uv.x * 2.4 - TIME * 1.15, v_uv.y * 1.6);
	vec2 uv_b = vec2(v_uv.x * 4.2 + TIME * 0.65, v_uv.y * 3.0 + 0.37);
	float n1 = texture(noise_tex, uv_a).r;
	float n2 = texture(noise_tex, uv_b).r;
	float streak = mix(0.42, 1.28, n1 * 0.62 + n2 * 0.38);

	// Razor-sharp outer cutting edge + tapered wispy inner trail
	float edge_profile = smoothstep(0.0, 0.28, v_uv.y) * smoothstep(1.0, 0.86, v_uv.y);
	float blade_core = pow(clamp(v_uv.y, 0.0, 1.0), 3.0);
	float brush = mix(1.0, streak, clamp(grain_strength, 0.0, 1.0));
	float alpha = clamp(v_color.a * (edge_profile * brush * 1.45 + blade_core * 0.85), 0.0, 1.0);

	vec3 hot_core = mix(v_color.rgb, vec3(1.0, 0.97, 0.86), blade_core * 0.72);
	ALBEDO = hot_core * (1.85 + blade_core * 1.35);
	ALPHA = alpha;
}
