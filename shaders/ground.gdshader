shader_type canvas_item;
// Ground body: patterned fill based on world position.

uniform vec4 body : source_color = vec4(0.75, 0.44, 0.25, 1.0);
uniform vec4 dark : source_color = vec4(0.56, 0.3, 0.16, 1.0);
uniform int pattern = 0;
uniform float top_y = 0.0;
// rendered detail tile (tools/blender/tt_ground.py): lit rocks, shells, bones... over the pattern
uniform sampler2D detail : source_color, repeat_enable, filter_linear_mipmap;
uniform float detail_on = 0.0;
uniform float detail_size = 640.0;

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// soft round spots on a jittered grid
float spots(vec2 p, float cell, float r) {
	vec2 g = floor(p / cell);
	vec2 f = p - g * cell;
	vec2 c = vec2(hash(g), hash(g + 17.0)) * cell * 0.6 + cell * 0.2;
	float s = hash(g + 3.0) * 0.6 + 0.6;
	return 1.0 - smoothstep(r * s - 1.5, r * s + 1.5, length(f - c));
}

void fragment() {
	vec2 p = wpos;
	float depth = clamp((p.y - top_y) / 1400.0, 0.0, 1.0);
	vec3 col = mix(body.rgb, dark.rgb, depth * 0.55);
	if (pattern == 0) {
		// layered rock strata of uneven thickness
		float w = p.y + noise(p * vec2(0.003, 0.015)) * 70.0 + noise(p * 0.02) * 10.0;
		float b = fract(w / 64.0);
		float layer_id = floor(w / 64.0);
		float tone = hash(vec2(layer_id, 3.0));
		col = mix(col, dark.rgb, tone * 0.35);
		col = mix(col, body.rgb * 1.18, smoothstep(0.0, 0.06, b) * (1.0 - smoothstep(0.06, 0.14, b)) * 0.5);
		col = mix(col, dark.rgb * 0.8, smoothstep(0.86, 1.0, b) * 0.45);
		// diagonal cracks broken into segments
		float k = abs(fract((p.x * 0.55 + p.y) / 190.0 + noise(p * 0.008) * 0.35) - 0.5);
		float crack = (1.0 - smoothstep(0.004, 0.011, k)) * step(0.52, noise(p * 0.0065 + 4.0));
		col = mix(col, dark.rgb * 0.55, crack * 0.85);
		float k2 = abs(fract((-p.x * 0.4 + p.y) / 260.0 + noise(p * 0.01) * 0.3) - 0.5);
		col = mix(col, dark.rgb * 0.6, (1.0 - smoothstep(0.003, 0.009, k2)) * step(0.6, noise(p * 0.005 + 9.0)) * 0.7);
		col = mix(col, body.rgb * 1.15, spots(p, 90.0, 5.0) * 0.45);
	} else if (pattern == 1) {
		// sand with pebbles
		col = mix(col, dark.rgb, spots(p, 70.0, 7.0) * 0.5);
		col = mix(col, vec3(1.0), spots(p + 31.0, 120.0, 4.0) * 0.25);
	} else if (pattern == 2) {
		// ice: diagonal cracks + light
		float d = fract((p.x + p.y * 0.6) / 140.0);
		col = mix(col, vec3(0.9, 0.96, 1.0), smoothstep(0.0, 0.03, d) * (1.0 - smoothstep(0.03, 0.06, d)) * 0.5);
		col = mix(col, dark.rgb, spots(p, 110.0, 10.0) * 0.3);
	} else if (pattern == 3) {
		// spooky soil with bones and stones
		col = mix(col, dark.rgb, spots(p, 80.0, 9.0) * 0.6);
		col = mix(col, vec3(0.85, 0.82, 0.75), spots(p + 50.0, 220.0, 5.0) * 0.5);
	} else if (pattern == 4) {
		// rooftop tiles
		vec2 g = fract(p / vec2(60.0, 30.0));
		float line = step(g.y, 0.08) + step(g.x, 0.04);
		col = mix(col, dark.rgb, clamp(line, 0.0, 1.0) * 0.6);
		float win = step(0.75, hash(floor(p / vec2(60.0, 30.0))));
		col = mix(col, vec3(1.0, 0.85, 0.4), win * 0.25 * step(0.2, g.x) * step(0.25, g.y));
	} else {
		// moon craters
		float c1 = spots(p, 160.0, 26.0);
		float c2 = spots(p + 40.0, 160.0, 20.0);
		col = mix(col, dark.rgb, c1 * 0.4);
		col = mix(col, body.rgb * 1.12, c2 * 0.25 * (1.0 - c1));
	}
	col *= 0.94 + noise(p * 0.05) * 0.08;
	if (detail_on > 0.5) {
		// deeper = darker, like the body (the tile wraps in x and y, so no row offsets)
		vec4 d = texture(detail, p / detail_size);
		col = mix(col, d.rgb * (1.0 - depth * 0.35), d.a);
	}
	COLOR = vec4(col, 1.0);
}
