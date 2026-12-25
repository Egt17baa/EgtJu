shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
//VARIANT
// All the robots share it: what tells one from another is in their instance uniforms.
// Red of the vertex color: the core of the guardian. Green: its pale plates. Blue: the wing
// of the drone that comes loose. CUSTOM0 is where each vertex was before any bone moved it:
// what a hit leaves goes with the metal. With WRECK it is a piece torn from one of them.

uniform sampler2D albedo_map : source_color, filter_linear_mipmap;
uniform sampler2D emission_map : source_color, filter_linear_mipmap;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
uniform sampler2D orm_map : filter_linear_mipmap;
uniform vec3 calm_color : source_color = vec3(0.1, 0.85, 1.0);
uniform vec3 alert_color : source_color = vec3(1.0, 0.05, 0.01);
uniform vec3 rim_color : source_color = vec3(0.45, 0.68, 0.85);
uniform vec3 dark_paint : source_color = vec3(0.2, 0.225, 0.27);
uniform vec3 pale_paint : source_color = vec3(0.86, 0.84, 0.78);
// Its own paint, new: what is painted loses the stains of its texture, and keeps its lines.
uniform vec3 red_paint : source_color = vec3(0.62, 0.11, 0.09);
// Metal with no paint: joints, pipes and what shows where the paint is gone.
uniform vec3 bare_metal : source_color = vec3(0.66, 0.68, 0.72);
// Closer than this to the camera, in metres, it is between it and the player, whom it must
// not hide: see CameraRig. 0: nobody is hidden.
global uniform float veil_depth;
// Closer than this its paint is worn: see Settings. 0: never.
global uniform float wear_near;

// From 0 to 1: it is about to attack.
instance uniform float alert = 0.0;
// It has just been hit.
instance uniform float flash = 0.0;
// 1: the paint of the guardian instead of the red one.
instance uniform float painted = 0.0;
// For the robots that are not red: rgb, the color of some of their panels, over clean metal in
// place of the red; a, from how far off the middle of the model, in metres, a panel takes it
// (0.66: the shields of the sides). a = 0: it is red, as usual.
instance uniform vec4 accent : source_color = vec4(0.0);
// Of its eyes: 0 is off.
instance uniform float power = 1.0;
instance uniform float core_power = 0.0;
#ifdef WRECK
// How much it glows, and what makes it different from the rest. The ones that lie still are
// drawn all at once, and have theirs, and their paint, in INSTANCE_CUSTOM.
instance uniform float heat = 0.0;
instance uniform float seed = 0.0;
#else
// From 0 to 1: how much of its health it has lost.
instance uniform float wound = 0.0;
// The last hits: where, as in CUSTOM0, and how large.
instance uniform vec4 mark_0 = vec4(0.0);
instance uniform vec4 mark_1 = vec4(0.0);
instance uniform vec4 mark_2 = vec4(0.0);
instance uniform vec4 mark_3 = vec4(0.0);
// Of the last one, from 1 to 0.
instance uniform float mark_heat = 0.0;
// Angle of its loose wing.
instance uniform float loose = 0.0;
const vec2 HINGE = vec2(0.66, 0.2);
#endif

varying vec3 place;
varying float paint_kind;
varying float grain;

// Soft spots from 0 to 1, with no seams wherever the texture has them.
float clouds(vec3 at) {
	vec3 cell = floor(at);
	vec3 part = fract(at);
	part = part * part * (3.0 - 2.0 * part);
	vec4 corners = vec4(0.0, 57.0, 113.0, 170.0) + dot(cell, vec3(1.0, 57.0, 113.0));
	vec4 near = mix(fract(sin(corners) * 43758.55), fract(sin(corners + 1.0) * 43758.55), part.x);
	vec2 level = mix(near.xz, near.yw, part.y);
	return mix(level.x, level.y, part.z);
}

#ifndef WRECK
#include "res://src/levels/wear.gdshaderinc"
const float WEAR_METRES = 1.5;

// The metal gives inwards.
vec3 dent(vec4 mark, vec3 from) {
	float near = smoothstep(mark.w, 0.0, distance(from, mark.xyz));
	return normalize(vec3(mark.x, 0.0, mark.z) + 0.001) * near * mark.w * -0.4;
}
#endif

void vertex() {
	paint_kind = painted;
#ifdef WRECK
	paint_kind += INSTANCE_CUSTOM.g;
	grain = seed + INSTANCE_CUSTOM.r;
	place = VERTEX;
	// No two of them are bent the same way.
	VERTEX += sin(VERTEX.yzx * 7.0 + grain * 40.0) * 0.045 + sin(VERTEX.zxy * 17.0 + grain * 90.0) * 0.018;
#else
	place = CUSTOM0.xyz;
	grain = 0.0;
	if (wound > 0.0) {
		VERTEX += dent(mark_0, place) + dent(mark_1, place) + dent(mark_2, place) + dent(mark_3, place);
	}
	if (loose != 0.0 && COLOR.b > 0.5) {
		vec2 arm = VERTEX.xy - HINGE;
		mat2 turn = mat2(vec2(cos(loose), sin(loose)), vec2(-sin(loose), cos(loose)));
		VERTEX.xy = HINGE + turn * arm;
		NORMAL.xy = turn * NORMAL.xy;
	}
#endif
}

#ifndef WRECK
// Of a robot that is on top of the camera, what is still seen, and in how many metres it
// becomes whole.
const float LEAST = 0.1;
const float VEIL_EDGE = 1.4;

// Ordered 4x4 pattern, from 1/32 to 31/32, as in debris.gdshader.
float dither(vec2 pixel) {
	uvec2 p = uvec2(pixel) & uvec2(3u);
	uint x = p.x ^ p.y;
	uint rank = ((x & 1u) << 3u) | ((p.y & 1u) << 2u) | (x & 2u) | (p.y >> 1u);
	return (float(rank) + 0.5) / 16.0;
}

// How burnt it is there, and how scraped around it.
vec2 look_at(vec4 mark, float rough) {
	if (mark.w <= 0.0) {
		return vec2(0.0);
	}
	float r = distance(place, mark.xyz) / mark.w + (rough - 0.5) * 0.5;
	return vec2(1.0 - smoothstep(0.35, 1.0, r), smoothstep(0.5, 0.62, r) * (1.0 - smoothstep(0.7, 0.86, r)));
}
#endif

void fragment() {
#ifndef WRECK
	if (-VERTEX.z < veil_depth
			&& dither(FRAGCOORD.xy) > mix(LEAST, 1.0, smoothstep(veil_depth - VEIL_EDGE, veil_depth, -VERTEX.z))) {
		discard;
	}
#endif
	vec3 base = texture(albedo_map, UV).rgb;
	vec3 orm = texture(orm_map, UV).rgb;
	vec3 relief = texture(normal_map, UV).rgb;
	float value = max(base.r, max(base.g, base.b));
	float paint = smoothstep(0.1, 0.45, (base.r - max(base.g, base.b)) / max(value, 0.001));
	// From a far smaller copy of the texture: how light it is around here, without its fine lines.
	vec3 around = textureLod(albedo_map, UV, 4.0).rgb;
	float fine = clamp(value / max(max(around.r, max(around.g, around.b)), 0.02), 0.7, 1.25);
	// White stripes and marks are paint too; what is dark and not red is bare.
	// The pale plates of the guardian are painted all over, whatever their texture had.
	float plate = paint_kind * COLOR.g;
	paint = max(paint, plate);
	fine = mix(fine, clamp(fine, 0.84, 1.1), plate);
	float naked = (1.0 - paint) * (1.0 - smoothstep(0.12, 0.3, dot(base, vec3(0.2126, 0.7152, 0.0722))));
	vec3 coat = mix(red_paint, mix(dark_paint, pale_paint, COLOR.g), paint_kind) * fine;
	float steel = 0.0;
#ifndef WRECK
	if (accent.a > 0.0) {
		steel = paint * step(abs(place.x), accent.a);
		coat = mix(accent.rgb, bare_metal * 0.75, steel) * fine;
	}
#endif
	// The rooms are dark: without this they would only be seen when they turn red.
	ALBEDO = mix(base * 1.7, coat, paint);
	ALBEDO = mix(ALBEDO, bare_metal * clamp(value * 3.0 + 0.2, 0.24, 0.62), naked);
	AO = orm.r;
	// Each with its own shine: glossy paint, duller metal in the joints.
	ROUGHNESS = mix(orm.g, 0.26 + 0.18 * orm.g, paint);
	ROUGHNESS = mix(ROUGHNESS, clamp(orm.g * 0.75, 0.24, 0.55), naked);
	METALLIC = mix(mix(orm.b * 0.6, 0.15, paint), 0.85, max(naked, steel));
#ifndef WRECK
	// The same for the whole draw, as derivatives need: inside what depends on the pixel they are not defined.
	if (wear_near > 0.0) {
		vec3 flat_normal = cross(dFdx(place), dFdy(place));
		float near = 1.0 - smoothstep(wear_near * 0.5, wear_near, -VERTEX.z);
		if (near > 0.0) {
			vec4 wear = read_wear(lay(place, flat_normal, WEAR_METRES).at, -VERTEX.z);
			float edge = clamp(length(relief.rg * 2.0 - 1.0) * 1.6 - 0.12, 0.0, 1.0);
			// Only its edges lose the paint.
			float chip = chipped(wear, 0.55 * edge) * smoothstep(0.05, 0.3, edge) * near;
			float dirt = clamp((1.0 - orm.r) * (0.3 + 0.5 * wear.a) + wear.a * 0.08, 0.0, 1.0) * near;
			ALBEDO = mix(ALBEDO, bare_metal * (0.6 + 0.5 * wear.g), chip);
			ALBEDO = mix(ALBEDO, ALBEDO * 1.5 + 0.03, wear.r * near * 0.45);
			ALBEDO *= 1.0 - 0.5 * dirt;
			METALLIC = mix(METALLIC, 0.85, chip);
			ROUGHNESS = clamp(mix(ROUGHNESS, 0.3, chip) * mix(1.0, 0.65 + 0.7 * wear.g, near) + dirt * 0.25, 0.1, 1.0);
		}
	}
#endif
	NORMAL_MAP = relief;
	NORMAL_MAP_DEPTH = 1.15;

	float glow = texture(emission_map, UV).b;
	float is_core = COLOR.r;
	vec3 eyes = mix(calm_color, alert_color, alert) * glow * power * (3.0 + 5.0 * alert);
	vec3 heart = mix(calm_color, vec3(1.0), 0.35) * core_power * 2.4 * (0.35 + 0.65 * glow);
	EMISSION += mix(eyes, heart, is_core);
	ALBEDO *= 1.0 - is_core * 0.8;
	// Before it shoots all of it burns red, most of all its outline.
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// It tells it from the room from afar; up close it would be the outline of a drawing.
	float outline = mix(0.12, 0.55, smoothstep(3.0, 14.0, -VERTEX.z));
	EMISSION += rim_color * outline * rim * rim * rim * power * (1.0 - alert);
	EMISSION += alert_color * alert * alert * (0.1 + 1.4 * rim * rim) * (1.0 - is_core);
	EMISSION += vec3(0.75, 0.9, 1.0) * flash * (0.03 + 0.4 * rim * rim);
#ifdef WRECK
	// Soot over bare metal: a dead thing, not another robot.
	float soot = smoothstep(0.15, 0.8, clouds(place * 1.6 + grain * 19.0));
	float scratch = smoothstep(0.55, 0.8, clouds(place * vec3(5.0, 17.0, 5.0) + grain * 7.0));
	// The paint has burnt: what is left of its color is not that of a robot, nor of scrap.
	ALBEDO = mix(vec3(dot(ALBEDO, vec3(0.3, 0.59, 0.11))), ALBEDO, 0.45);
	vec3 bare = vec3(0.34, 0.35, 0.37) * clamp(value * 5.0, 0.25, 1.0);
	ALBEDO = mix(mix(ALBEDO * 0.75, bare, 0.35 + 0.65 * scratch), vec3(0.018, 0.017, 0.017), 0.15 + 0.75 * soot);
	METALLIC = mix(0.6, 0.1, soot);
	ROUGHNESS = mix(0.42, 0.9, soot);
	// Only its torn edges are hot, and not for long.
	EMISSION = vec3(1.0, 0.66, 0.22) * heat * smoothstep(0.55, 0.95, clouds(place * 1.4 + grain * 31.0)) * 1.4;
#else
	if (wound > 0.0) {
		float rough = clouds(place * 9.0);
		vec2 last = look_at(mark_0, rough);
		vec2 all = max(max(last, look_at(mark_1, rough)), max(look_at(mark_2, rough), look_at(mark_3, rough)));
		float soot = smoothstep(1.0 - 0.75 * wound, 1.2 - 0.75 * wound, clouds(place * 2.2) + rough * 0.4);
		ALBEDO = mix(ALBEDO, vec3(0.5, 0.5, 0.52), all.y * (1.0 - all.x) * 0.85);
		ALBEDO *= (1.0 - 0.93 * all.x) * (1.0 - 0.8 * soot);
		METALLIC = mix(METALLIC, 0.7, all.y * (1.0 - all.x));
		ROUGHNESS = mix(ROUGHNESS, 0.9, max(all.x, soot));
		EMISSION *= 1.0 - all.x * (1.0 - alert);
		EMISSION += vec3(1.0, 0.72, 0.28) * mark_heat * last.y * 1.6;
	}
#endif
}
