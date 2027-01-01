// What is drawn of the enemies of plated.gdshaderinc. Before it, each one says how it moves by itself, in
// void move(vec3 from, inout vec3 at, inout vec3 normal, inout vec3 tangent), and how much its own lights shine, in
// float own_light(float order).

void vertex() {
	place = CUSTOM0.xyz;
	if (wound > 0.0) {
		VERTEX += dents(place);
	}
	move(place, VERTEX, NORMAL, TANGENT);
}

void fragment() {
	if (is_veiled(FRAGCOORD.xy, -VERTEX.z)) {
		discard;
	}
	float is_lamp = step(0.5, UV2.x);
	vec4 painted = texture(albedo_map, UV);
	vec3 albedo = mix(painted.rgb, vec3(0.01), is_lamp);
	vec3 orm = mix(texture(orm_map, UV).rgb, vec3(1.0, 0.4, 0.0), is_lamp);
	float metallic = orm.b;
	float roughness = orm.g;
	wear_down(0.8 * (1.0 - is_lamp), -VERTEX.z, albedo, roughness);
	float shade = orm.r;
	albedo *= mix(0.55, 1.0, shade);
	// Its paint burns with the warning too, and soon: nothing is left of its color, however bright it is.
	albedo = mix(albedo, alert_color * (0.1 + 0.5 * dot(albedo, vec3(0.3, 0.59, 0.11))), alert * (2.0 - alert) * 0.93);
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float far = smoothstep(4.0, 14.0, -VERTEX.z);
	vec3 light = rim_color * mix(0.05, 0.4, far) * rim * rim * rim * power * (1.0 - alert);
	light += alert_color * alert * alert * (0.13 + 0.8 * rim * rim);
	// What a light gives, or what falls of it on what is around.
	vec3 falls = mix((albedo + 0.03) * painted.a * painted.a * spill, vec3(UV2.x), is_lamp);
	if (is_lamp + painted.a > 0.05) {
		float order = UV2.y;
		float lit = 1.0;
		if (order > OWN) {
			lit = own_light(order);
		} else if (order > EYES) {
			lit = 1.0 + alert;
		} else if (order < WEAPON) {
			lit = loaded(order);
		}
		light += mix(calm_color, alert_color, alert) * falls * lit * power;
	}
	// The rooms are dark: its color must be seen from afar, over what shines on it.
	light += albedo * mix(PAINT_LIGHT, paint_far, far) * shade * power;
	light += vec3(0.75, 0.9, 1.0) * flash * (0.03 + 0.4 * rim * rim);
	show_wounds(place, alert, albedo, metallic, roughness, light);
	ALBEDO = albedo;
	METALLIC = metallic;
	ROUGHNESS = roughness;
	SPECULAR = mix(0.55, 0.25, far);
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0 - is_lamp;
	AO = shade;
	AO_LIGHT_AFFECT = 0.35;
	EMISSION = light;
}
