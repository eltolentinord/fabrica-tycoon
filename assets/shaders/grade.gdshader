// Viñeta cálida barata: no lee la textura de pantalla, solo pinta un degradado.
shader_type canvas_item;

uniform vec3 tint : source_color = vec3(0.06, 0.05, 0.03);
uniform float strength : hint_range(0.0, 1.0) = 0.24;
uniform float inner : hint_range(0.0, 1.0) = 0.34;
uniform float outer : hint_range(0.0, 1.0) = 0.8;

void fragment() {
	vec2 uv = UV - 0.5;
	float r = length(uv * vec2(1.0, 0.86));
	float a = smoothstep(inner, outer, r) * strength;
	COLOR = vec4(tint, a);
}
