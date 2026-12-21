shader_type canvas_item;

// Glitch shadow: replaces the flat ellipse "Shadow" sprite with a flickering
// circle of glitch blocks under the actor / floor item.
// Base textures: assets/sprites/shadow/shadow_*.png (dithered ellipse, its
// color defines the accent: green = player, red = enemy, white = pickups).

uniform float block_size : hint_range(1.0, 8.0) = 2.0; // side of one glitch block, texels
uniform float flicker_speed : hint_range(0.5, 30.0) = 7.0; // block re-rolls per second
uniform float density : hint_range(0.0, 1.0) = 0.82; // average share of visible blocks
uniform float row_shift_chance : hint_range(0.0, 1.0) = 0.1; // chance of a horizontal glitch row
uniform float row_shift_texels : hint_range(0.0, 8.0) = 2.0; // max horizontal shift of a row
uniform float spark_chance : hint_range(0.0, 1.0) = 0.05; // share of blocks flashing bright
uniform float brightness : hint_range(0.0, 3.0) = 1.15; // overall color multiplier
uniform float alpha_min : hint_range(0.0, 2.0) = 0.5; // dimmest blocks
uniform float alpha_max : hint_range(0.0, 2.0) = 1.05; // brightest blocks
uniform float phase = 0.0; // per-instance desync, set from script

float hash12(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec4 modulate = COLOR;
	vec2 texel = UV / TEXTURE_PIXEL_SIZE;
	vec2 block_id = floor(texel / block_size);
	float tick = floor(TIME * flicker_speed + phase);

	float r = hash12(block_id * 1.37 + vec2(tick * 0.113, tick * 0.317) + vec2(phase, phase * 1.713));

	// occasional horizontal displacement of a whole row of blocks
	vec2 sample_uv = UV;
	float row_hash = hash12(vec2(block_id.y, tick * 0.731) + vec2(phase, phase));
	if (row_hash < row_shift_chance) {
		float shift = hash12(vec2(block_id.y, tick * 1.373) + vec2(phase, phase)) - 0.5;
		sample_uv.x += shift * 2.0 * row_shift_texels * TEXTURE_PIXEL_SIZE.x;
	}

	vec4 tex = texture(TEXTURE, sample_uv);

	// per-block flicker: some blocks vanish for a tick, others pulse
	float keep = step(r, density);
	float alpha = tex.a * keep * mix(alpha_min, alpha_max, fract(r * 7.31));

	// per-block brightness jitter plus rare bright sparks
	float spark = step(1.0 - spark_chance, r);
	vec3 color = tex.rgb * (brightness * mix(0.7, 1.25, fract(r * 3.17)) + spark * 1.2);

	COLOR = vec4(color * modulate.rgb, alpha * modulate.a);
}
