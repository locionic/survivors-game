shader_type canvas_item;

uniform vec4 outline_color : source_color = vec4(0.60, 0.72, 0.86, 0.44);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a < 0.1) {
		vec2 px = TEXTURE_PIXEL_SIZE;
		float na = max(
			max(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
			max(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a)
		);
		if (na > 0.2) {
			COLOR = outline_color;
		} else {
			COLOR = vec4(0.0);
		}
	} else {
		COLOR = vec4(clamp(COLOR.rgb * vec3(1.04, 1.07, 1.12) + vec3(0.02, 0.03, 0.05) * COLOR.a, 0.0, 1.0), COLOR.a);
	}
}
