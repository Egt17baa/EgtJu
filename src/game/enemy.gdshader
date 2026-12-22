shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
//VARIANT
// All the robots share it: what tells one from another is in their instance uniforms.
// Red of the vertex color: the core of the guardian. Green: its pale plates.

uniform sampler2D albedo_map : source_color, filter_linear_mipmap;
uniform sampler2D emission_map : source_color, filter_linear_mipmap;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
uniform sampler2D orm_map : filter_linear_mipmap;
uniform vec3 calm_color : source_color = vec3(0.1, 0.85, 1.0);
uniform vec3 alert_color : source_color = vec3(1.0, 0.05, 0.01);
uniform vec3 rim_color : source_color = vec3(0.45, 0.68, 0.85);
uniform vec3 dark_paint : source_color = vec3(0.2, 0.225, 0.27);
uniform vec3 pale_paint : source_color = vec3(0.86, 0.84, 0.78);

// From 0 to 1: it is about to attack.
instance uniform float alert = 0.0;
// It has just been hit.
instance uniform float flash = 0.0;
// 1: the paint of the guardian instead of the red one.
instance uniform float painted = 0.0;
// Of its eyes: 0 is off.
instance uniform float power = 1.0;
instance uniform float core_power = 0.0;
#ifdef DISSOLVE
instance uniform float gone = 0.0;
#endif

void fragment() {
	vec3 base = texture(albedo_map, UV).rgb;
	vec3 orm = texture(orm_map, UV).rgb;
#ifdef DISSOLVE
	float grain = fract(sin(dot(floor(UV * 150.0), vec2(12.9898, 78.233))) * 43758.5453);
	if (grain < gone) {
		discard;
	}
	EMISSION = calm_color * 3.0 * smoothstep(gone + 0.18, gone, grain) * step(0.001, gone);
#endif
	// The red paint, new or worn, turns into the other one with its scratches.
	float value = max(base.r, max(base.g, base.b));
	float paint = smoothstep(0.1, 0.45, (base.r - max(base.g, base.b)) / max(value, 0.001));
	vec3 repainted = mix(dark_paint, pale_paint, COLOR.g) * clamp(value * 7.0, 0.35, 1.25);
	// The rooms are dark: without this they would only be seen when they turn red.
	ALBEDO = mix(base * 1.7, repainted, paint * painted);
	AO = orm.r;
	ROUGHNESS = mix(orm.g, 0.5, painted * COLOR.g * paint);
	METALLIC = orm.b * 0.5;
	NORMAL_MAP = texture(normal_map, UV).rgb;

	float glow = texture(emission_map, UV).b;
	float is_core = COLOR.r;
	vec3 eyes = mix(calm_color, alert_color, alert) * glow * power * (3.0 + 5.0 * alert);
	vec3 heart = mix(calm_color, vec3(1.0), 0.35) * core_power * 2.4 * (0.35 + 0.65 * glow);
	EMISSION += mix(eyes, heart, is_core);
	ALBEDO *= 1.0 - is_core * 0.8;
	// Before it shoots all of it burns red, most of all its outline.
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION += rim_color * 0.42 * rim * rim * rim * rim * power * (1.0 - alert);
	EMISSION += alert_color * alert * alert * (0.1 + 1.4 * rim * rim) * (1.0 - is_core);
	EMISSION += vec3(0.75, 0.9, 1.0) * flash * (0.25 + 0.9 * rim);
}
