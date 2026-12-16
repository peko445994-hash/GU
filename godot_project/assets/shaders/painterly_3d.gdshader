shader_type spatial;

// 3D Painterly Impasto Oil-Paint Chiaroscuro Shader (PBR + ORM + Sculpted Rim Flash)
// Unifies adult PBR characters, winged obsidian-crimson dragon, and ruined forest props.

uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_tex : source_color, hint_default_white, repeat_enable, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D orm_tex : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform float normal_strength : hint_range(0.0, 2.5) = 0.0;
uniform bool use_orm_tex = false;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec3 albedo_lift = vec3(0.0, 0.0, 0.0);

uniform float roughness_val : hint_range(0.05, 1.0) = 0.78;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.08;

uniform vec4 shadow_tint : source_color = vec4(0.24, 0.30, 0.35, 1.0);
uniform vec4 highlight_tint : source_color = vec4(0.98, 0.92, 0.82, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.84, 0.50, 1.0);
uniform float rim_strength : hint_range(0.0, 2.0) = 0.16;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 emissive_color : source_color = vec4(1.0, 0.44, 0.12, 1.0);
uniform float emissive_strength : hint_range(0.0, 4.0) = 0.0;

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 tex_col = texture(albedo_tex, uv).rgb;
	vec3 base_col = tex_col * albedo_color.rgb + albedo_lift * (1.0 - tex_col * 0.5);
	float flash = clamp(hit_flash, 0.0, 1.0);
	ALBEDO = mix(base_col, vec3(0.96, 0.88, 0.72), flash * 0.28);

	if (use_orm_tex) {
		vec3 orm = texture(orm_tex, uv).rgb;
		AO = mix(1.0, orm.r, 0.65);
		ROUGHNESS = clamp(orm.g * max(roughness_val, 0.35), 0.12, 1.0);
		METALLIC = clamp(orm.b, 0.0, 1.0);
	} else {
		ROUGHNESS = roughness_val;
		METALLIC = metallic_val;
	}

	if (normal_strength > 0.01) {
		NORMAL_MAP = texture(normal_tex, uv).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}

	float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.6) * rim_strength;
	float rim_flash = pow(1.0 - ndotv, 2.1);
	vec3 flash_glow = vec3(1.0, 0.88, 0.62) * (flash * (0.12 + rim_flash * 0.55));
	EMISSION = rim_color.rgb * fresnel * 0.42 + emissive_color.rgb * (emissive_strength * 0.65) + flash_glow;
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float oil_ramp = smoothstep(-0.22, 0.52, ndotl);
	vec3 tone = mix(shadow_tint.rgb, highlight_tint.rgb, oil_ramp);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * tone * 0.62;
}
