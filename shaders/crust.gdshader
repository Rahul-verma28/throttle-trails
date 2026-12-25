shader_type canvas_item;
// Top crust band drawn on a Line2D: UV.y runs across the band (0 = surface side).
uniform vec4 top_col : source_color = vec4(1.0, 0.82, 0.48, 1.0);
uniform vec4 edge_col : source_color = vec4(0.88, 0.58, 0.25, 1.0);
uniform vec4 dark_col : source_color = vec4(0.3, 0.13, 0.07, 1.0);
uniform float flip = 0.0;
uniform float grain = 1.0;

varying vec2 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float v = mix(UV.y, 1.0 - UV.y, flip);
	vec3 col = edge_col.rgb;
	// sunlit bevel on the surface side, shaded underside
	col = mix(top_col.rgb, col, smoothstep(0.08, 0.32, v));
	col = mix(col, edge_col.rgb * 0.78, smoothstep(0.55, 0.9, v));
	col = mix(col, dark_col.rgb, smoothstep(0.9, 1.0, v));
	// packed sand grain and embedded pebbles
	float g = hash(floor(wpos / 3.0));
	col *= 1.0 + (g - 0.5) * 0.16 * grain;
	float n = noise(wpos * 0.08);
	vec2 cell = floor(wpos / 22.0);
	vec2 f = wpos - cell * 22.0;
	vec2 c = vec2(hash(cell), hash(cell + 7.0)) * 14.0 + 4.0;
	float r = 2.0 + hash(cell + 3.0) * 2.5;
	float peb = (1.0 - smoothstep(r - 0.8, r + 0.8, length((f - c) * vec2(1.0, 1.5)))) * step(0.55, hash(cell + 11.0)) * step(0.25, v);
	col = mix(col, mix(edge_col.rgb * 0.62, top_col.rgb * 1.05, step(0.5, hash(cell + 5.0))), peb * grain);
	col *= 0.95 + n * 0.1;
	COLOR = vec4(col, 1.0);
}
