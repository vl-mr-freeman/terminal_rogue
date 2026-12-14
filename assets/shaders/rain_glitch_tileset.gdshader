shader_type canvas_item;

// ================= АТЛАС =================
// Каждая строка атласа = один тип тайла (своя высота). Ячейка: tile_w x cell_h, контент прижат к низу.
uniform float tile_w = 48.0;
uniform float tile_h = 24.0;
uniform float cell_h = 54.0;
// Высота вертикального ребра для каждой строки атласа (px). Заполняет скрипт (export edge_heights).
uniform float edge_heights[16];

// ================= ДОЖДЬ =================
uniform float pixel_size : hint_range(1.0, 8.0) = 1.0;
uniform float density : hint_range(0.0, 1.0) = 0.5;
uniform float speed_min = 10.0;
uniform float speed_max = 35.0;
uniform float trail_min = 8.0;
uniform float trail_max = 28.0;
uniform float sparkle : hint_range(0.0, 1.0) = 0.6;
uniform float flicker_speed = 6.0;
uniform float rain_levels = 4.0;

// ================= ЦВЕТА =================
uniform vec4 head_color  : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 trail_color : source_color = vec4(0.1, 1.0, 0.35, 1.0);
uniform vec4 dim_color   : source_color = vec4(0.0, 0.3, 0.25, 1.0);
uniform float line_threshold = 0.5;
uniform float line_boost = 0.8;
uniform float fill_rain  = 0.45;

// ================= СЕТКА (задаёт скрипт) =================
// Ромбовая решётка: клетка = целая пара (a, b), независимо от layout TileSet.
// grid_mask: 1 пиксель = 1 клетка решётки, R = уровень (0 = пусто, 1.. = строка атласа + 1)
uniform sampler2D grid_mask : filter_nearest, repeat_disable;
uniform ivec2 mask_size   = ivec2(0);   // 0 = эффект выключен
uniform ivec2 mask_origin = ivec2(0);   // решёточные координаты левого верхнего пикселя маски
uniform vec2  grid_origin = vec2(0.0);  // мировая позиция центра клетки (0,0)
uniform vec2  cell_u = vec2(24.0, 12.0);   // сдвиг мира при a += 1
uniform vec2  cell_v = vec2(-24.0, 12.0);  // сдвиг мира при b += 1
// Ручная подстройка (px, мир), если ромбы тайлов на земле не совпадают с клетками.
uniform vec2 ground_shift = vec2(0.0);

// ================= ГЛИТЧ =================
uniform bool  glitch_enabled = true;
// Глубина эффекта внутрь тайла (в клетках) от стороны, где нет соседа. 0.5 = половина тайла.
uniform float glitch_edge : hint_range(0.05, 1.0) = 0.5;
// Форма затухания: больше = более длинный и мягкий "хвост"
uniform float glitch_curve : hint_range(1.0, 4.0) = 1.5;
uniform float glitch_intensity : hint_range(0.0, 1.0) = 0.9;
// true: сосед ниже тоже считается "пустотой" (глитчит открытая кромка уступа)
uniform bool  glitch_lower_neighbors = false;
uniform float glitch_fps   : hint_range(1.0, 60.0) = 14.0;
uniform float glitch_block : hint_range(1.0, 4.0) = 1.0;
uniform float tear_height  : hint_range(1.0, 8.0) = 3.0;
uniform float tear_max     : hint_range(0.0, 16.0) = 6.0;
uniform float tear_amount  : hint_range(0.0, 1.0) = 0.7;
uniform float glitch_noise : hint_range(0.0, 1.0) = 0.35;

// 0 выкл | 1 грани | 2 уровень клетки из маски | 3 сила глитча | 4 положение внутри клетки
uniform int debug_mode : hint_enum("Off", "Faces", "Mask level", "Glitch strength", "Cell UV") = 0;

const float PERIOD = 64.0;
const int MAX_LEVELS = 16;   // должно совпадать со скриптом

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// ---------------- ДОЖДЬ ----------------
vec2 rain_drop(vec2 cell, float seed) {
	float cx = cell.x + seed * 91.0;
	if (hash11(cx * 1.7 + 3.1) > density) return vec2(0.0);
	float phase = hash11(cx);
	float speed = mix(speed_min, speed_max, hash11(cx + 11.0));
	float len   = mix(trail_min, trail_max, hash11(cx + 23.0));
	float d = mod(TIME * speed + phase * PERIOD - cell.y, PERIOD);
	if (d > len) return vec2(0.0);
	float trail = 1.0 - d / len;
	trail *= trail;
	float n = hash21(cell + floor(TIME * flicker_speed) * 7.0 + seed * 13.0);
	float keep = step(n * sparkle, trail);
	float head = step(d, 1.0);
	return vec2(max(trail * keep, head), head);
}

vec2 rain_flow(vec2 g, float z, int dir) {
	float tw2 = tile_w * 0.5;
	float th2 = tile_h * 0.5;
	float u = (g.x / tw2 + g.y / th2) * 0.5;
	float v = (g.y / th2 - g.x / tw2) * 0.5;
	float id = (dir == 0 ? u : v) * tw2;
	float s  = (dir == 0 ? v : u) * th2 - z;
	vec2 r = rain_drop(floor(vec2(id, s) / pixel_size), float(dir) * 0.37);
	r.x = floor(r.x * rain_levels + 0.5) / rain_levels;
	return r;
}

// ---------------- МАСКА ----------------
// Уровень клетки решётки: 0 = пусто (или вне маски), 1..N = строка атласа + 1
float cell_level(ivec2 c) {
	ivec2 p = c - mask_origin;
	if (p.x < 0 || p.y < 0 || p.x >= mask_size.x || p.y >= mask_size.y) return 0.0;
	return floor(texelFetch(grid_mask, p, 0).r * 255.0 + 0.5);
}

// Расстояние (в клетках) от точки до ближайшей "пустой" клетки в окне 3x3 вокруг своей.
// cuv - координаты точки на земле в клетках решётки (центр клетки = целое число).
// Клетки - квадраты [-0.5..0.5], поэтому поле непрерывно: нет швов на стыках и углах.
float void_distance(vec2 cuv) {
	ivec2 cc = ivec2(floor(cuv + 0.5));
	vec2 cd = cuv - vec2(cc);
	float own = cell_level(cc);
	float best = 1000.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			float l = cell_level(cc + ivec2(i, j));
			bool is_void = l < 0.5 || (glitch_lower_neighbors && l < own - 0.5);
			if (!is_void) continue;
			vec2 q = max(abs(cd - vec2(float(i), float(j))) - 0.5, 0.0);
			best = min(best, length(q));
		}
	}
	return best;
}

// Сила глитча: максимум у пустоты, плавно до нуля на глубине glitch_edge
float glitch_profile(float dist) {
	float t = 1.0 - smoothstep(0.0, max(glitch_edge, 0.001), dist);
	return pow(t, glitch_curve) * glitch_intensity;
}

void fragment() {
	vec4 result = vec4(0.0);
	float tw2 = tile_w * 0.5;
	float th2 = tile_h * 0.5;

	// ---------- 1. Какой тайл и где пиксель внутри спрайта ----------
	vec2 atlas_px = UV / TEXTURE_PIXEL_SIZE;
	int idx = clamp(int(floor(atlas_px.y / cell_h)), 0, MAX_LEVELS - 1);
	float H = edge_heights[idx];
	vec2 px = vec2(
		mod(atlas_px.x, tile_w),
		atlas_px.y - float(idx) * cell_h - (cell_h - tile_h - H)
	);

	// ---------- 2. Грань ----------
	vec2 dd = abs(px - vec2(tw2, th2)) / vec2(tw2, th2);
	bool is_top = H <= 0.0 || dd.x + dd.y <= 1.03;
	int face = is_top ? 0 : (px.x < tw2 ? 1 : 2);   // 0 верх, 1 левая, 2 правая

	// ---------- 3. Высота точки над землёй ----------
	float z;
	if (face == 0) {
		z = H;
	} else {
		float y_bot = th2 + H + (face == 1 ? px.x : tile_w - px.x) * (th2 / tw2);
		z = y_bot - px.y;
	}
	vec2 g_ground = world_pos + vec2(0.0, z);   // проекция на землю (для дождя и клетки)

	// ---------- 4. Координаты точки основания в клетках решётки ----------
	vec2 gp = g_ground + ground_shift;
	// для стен сдвигаем на 0.5 px внутрь тайла, чтобы не лежать ровно на границе клеток
	if (face == 1) gp += vec2(0.5, -0.25);
	if (face == 2) gp += vec2(-0.5, -0.25);

	float det = cell_u.x * cell_v.y - cell_u.y * cell_v.x;
	float inv_det = abs(det) > 0.0001 ? 1.0 / det : 0.0;
	vec2 gl = gp - grid_origin;
	vec2 cuv = vec2(gl.x * cell_v.y - gl.y * cell_v.x,
	                cell_u.x * gl.y - cell_u.y * gl.x) * inv_det;

	// ---------- 4a. Сила глитча ----------
	float s = 0.0;
	if (glitch_enabled && mask_size.x > 0 && mask_size.y > 0 && inv_det != 0.0) {
		s = glitch_profile(void_distance(cuv));
	}

	vec4 tex0 = texture(TEXTURE, UV);

	if (debug_mode == 1) {
		result = vec4(face == 0 ? 1.0 : 0.0, face == 1 ? 1.0 : 0.0, face == 2 ? 1.0 : 0.0, tex0.a);
	} else if (debug_mode == 2) {
		ivec2 cc = ivec2(floor(cuv + 0.5));
		float l = cell_level(cc);
		vec3 col = l < 0.5 ? vec3(0.03)
			: 0.5 + 0.5 * cos(6.28318 * (l * 0.18 + vec3(0.0, 0.33, 0.67)));
		col *= 0.75 + 0.25 * mod(float(cc.x + cc.y), 2.0);
		result = vec4(col, tex0.a);
	} else if (debug_mode == 3) {
		float k = s / max(glitch_intensity, 0.001);
		result = vec4(mix(vec3(0.05, 0.15, 0.08), vec3(1.0, 0.1, 0.1), k), tex0.a);
	} else if (debug_mode == 4) {
		// положение внутри клетки: R = x, G = y. Градиент должен повторяться в каждом ромбе
		vec2 cd = cuv - floor(cuv + 0.5) + 0.5;
		result = vec4(cd, 0.0, tex0.a);
	} else {
		vec4  tex  = tex0;
		float tq   = floor(TIME * glitch_fps);
		vec2  pc   = floor(world_pos / glitch_block);
		float s_eff = 0.0;

		if (s > 0.0) {
			// каждая строка получает свою силу и свой сдвиг -> полосатые помехи
			float row = floor(world_pos.y / tear_height);
			vec2 rk = vec2(row, tq);
			s_eff = clamp(s * (0.7 + 0.6 * hash21(rk)), 0.0, 1.0);
			// горизонтальный разрыв; величина сдвига растёт с силой -> плавное начало
			float tear_on = step(hash21(rk + 41.0), tear_amount * s);
			float off_px = floor((hash21(rk + 77.0) - 0.5) * 2.0 * tear_max * s_eff * tear_on + 0.5);
			if (off_px != 0.0) {
				float sx = px.x + off_px;
				tex = (sx < 0.0 || sx >= tile_w)
					? vec4(0.0)
					: texture(TEXTURE, UV + vec2(off_px * TEXTURE_PIXEL_SIZE.x, 0.0));
			}
		}

		if (tex.a >= 0.01) {
			float line_mask = smoothstep(line_threshold - 0.15, line_threshold + 0.15, tex.g);

			// ---------- 5. Выпадение пикселей и цифровой мусор ----------
			bool killed = false;
			if (s_eff > 0.0) {
				float n = hash21(pc + vec2(tq * 17.3, tq * 5.7));
				// заливка исчезает раньше линий
				float kill = mix(min(s_eff * 1.6, 1.0), s_eff, line_mask);
				if (n < kill) {
					killed = true;
					vec2 sp_c = vec2(floor(pc.x / 3.0), pc.y);
					float sp = hash21(sp_c + vec2(tq * 3.1, 91.0 + tq * 11.0));
					float prob = glitch_noise * 4.0 * s_eff * (1.0 - s_eff);
					if (tex0.a > 0.01 && sp < prob) {
						float c = hash21(pc * 1.7 + tq);
						vec3 nc = mix(dim_color.rgb, trail_color.rgb, c);
						nc = mix(nc, head_color.rgb, step(0.92, c));
						result = vec4(nc, 1.0);
					}
				}
			}

			if (!killed) {
				// ---------- 6. Дождь ----------
				vec2 r = (face == 0)
					? max(rain_flow(g_ground, H, 0), rain_flow(g_ground, H, 1))
					: rain_flow(g_ground, z, face - 1);
				float rain = r.x;
				float head = r.y;
				vec3 rain_col = mix(dim_color.rgb, trail_color.rgb, smoothstep(0.0, 0.7, rain));
				rain_col = mix(rain_col, head_color.rgb, head);

				// ---------- 7. Линии и заливка ----------
				vec3 line_col = tex.rgb + rain_col * rain * line_boost;
				line_col = mix(line_col, head_color.rgb, head);
				vec3 fill_col = tex.rgb + rain_col * rain * fill_rain;
				result = vec4(mix(fill_col, line_col, line_mask), tex.a);
			}
		}
	}
	COLOR = result;
}