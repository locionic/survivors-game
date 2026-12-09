shader_type canvas_item;

uniform vec4 ripple_color : source_color = vec4(1.0, 0.55, 0.18, 0.8);
uniform float progress = 0.0;

void fragment() {
	float radius = progress;
	float distance_from_center = length((UV - vec2(0.5)) * 2.0);
	float ring = 1.0 - smoothstep(0.025, 0.065, abs(distance_from_center - radius));
	float fade = 1.0 - progress;
	COLOR = vec4(ripple_color.rgb, ripple_color.a * ring * fade);
}
