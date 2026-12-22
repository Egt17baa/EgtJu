shader_type spatial;
// One material for every piece: vertex color, whose alpha says how much it glows.

void fragment() {
	// Squared, the neon keeps its hue instead of burning to white.
	EMISSION = COLOR.rgb * COLOR.rgb * COLOR.a * 1.5;
	ALBEDO = COLOR.rgb * (1.0 - COLOR.a);
	METALLIC = 0.3 * (1.0 - COLOR.a);
	ROUGHNESS = 0.42;
}
