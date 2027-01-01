shader_type sky;
/// What lights the things that move in a level with two lights: from one panorama to the other.

uniform sampler2D first : filter_linear, repeat_enable;
uniform sampler2D second : filter_linear, repeat_enable;
uniform float day = 0.0;

void sky() {
	COLOR = mix(texture(first, SKY_COORDS).rgb, texture(second, SKY_COORDS).rgb, day);
}
