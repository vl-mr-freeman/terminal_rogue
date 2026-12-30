shader_type canvas_item;

// ═══════════════════════════════════════════════════════════════════════
// Единый «матричный» шейдер проекта.
//
// РЕЖИМ (uniform "mode", выпадающий список в инспекторе материала):
//   Tilemap — объёмный тайлсет (TileMapLayer): маска-решётка, грани,
//             дождь по граням, глитч краёв, проявление радиусом.
//   Sprite  — плоский спрайт и элементы UI: глитч-появление/испарение,
//             дождь по пикселям.
// Параметры неиспользуемого режима просто игнорируются; в инспекторе они
// сгруппированы по префиксам Tilemap / Sprite, чтобы не мешать друг другу.
//
// ЦВЕТ ВЕРШИНЫ: в Godot 4 COLOR во fragment() — это УЖЕ текстура, умноженная
// на цвет вершин (modulate). Умножать результат на fragment-COLOR нельзя —
// получится tex * tex * modulate: текстуры «сами себя затемняют» (зелёный
// становится тёмно-зелёным, красный — оливковым), а белый глиф шрифта не
// меняется, из-за чего текст выглядит единственным «правильным» цветом.
// Поэтому настоящий modulate узла (в vertex() COLOR — именно он) передаётся
// отдельным varying и применяется к результату ровно один раз в конце:
//   - текст получает цвет глифов из font_color темы;
//   - спрайты и стайлбоксы — modulate и modulate_color темы;
//   - тайлы — по-тайловую модуляцию.
// Один материал корректно работает и для текста, и для картинок, и для кнопок
// без отдельных «текстовых» материалов и проверок в коде.
// ═══════════════════════════════════════════════════════════════════════

group_uniforms common;

// Режим материала: 0 — Tilemap, 1 — Sprite.
uniform int mode : hint_enum("Tilemap", "Sprite") = 0;
// Общий переключатель дождя для обоих режимов.
uniform bool rain_enabled = true;
// Переопределение времени для UI: скрипты меню подают сюда РЕАЛЬНОЕ время,
// чтобы глитч и дождь анимировались даже при Engine.time_scale = 0 (пауза).
// -1.0 (по умолчанию) = использовать обычное TIME.
uniform float time_override = -1.0;

// Глитч: общие параметры (используются обоими режимами).
uniform float glitch_fps   : hint_range(1.0, 60.0) = 14.0;
uniform float glitch_block : hint_range(1.0, 4.0) = 1.0;
uniform float tear_height  : hint_range(1.0, 8.0) = 3.0;
uniform float tear_max     : hint_range(0.0, 16.0) = 6.0;
uniform float tear_amount  : hint_range(0.0, 1.0) = 0.7;
uniform float glitch_noise : hint_range(0.0, 1.0) = 0.35;

group_uniforms rain;

uniform float pixel_size : hint_range(1.0, 8.0) = 1.0;
uniform float density : hint_range(0.0, 1.0) = 0.5;
uniform float speed_min = 10.0;
uniform float speed_max = 35.0;
uniform float trail_min = 8.0;
uniform float trail_max = 28.0;
uniform float sparkle : hint_range(0.0, 1.0) = 0.6;
uniform float flicker_speed = 6.0;
uniform float rain_levels = 4.0;

group_uniforms colors;

uniform vec4 head_color  : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 trail_color : source_color = vec4(0.1, 1.0, 0.35, 1.0);
uniform vec4 dim_color   : source_color = vec4(0.0, 0.3, 0.25, 1.0);

group_uniforms tilemap;

// Атлас тайлсета.
uniform float tile_w = 48.0;
uniform float tile_h = 24.0;
uniform float cell_h = 54.0;
// Высота вертикального ребра для каждой строки атласа (px). Заполняет скрипт.
uniform float edge_heights[16];
// Шаг колонок атласа (texture_region_size.x). Не путать с tile_w — это ширина
// ромба тайла (tile_size.x); когда в атласе есть зазор между тайлами, они
// различаются, и mod по tile_w смещал грани колонок 1-3 (артефакты).
uniform float atlas_stride_x = 48.0;

// Линии и заливка.
uniform float line_threshold = 0.5;
uniform float line_boost = 0.8;
uniform float fill_rain  = 0.45;

group_uniforms tilemap.grid;

uniform sampler2D grid_mask : filter_nearest, repeat_disable;
uniform ivec2 mask_size   = ivec2(0);
uniform ivec2 mask_origin = ivec2(0);
uniform vec2  grid_origin = vec2(0.0);
uniform vec2  cell_u = vec2(24.0, 12.0);
uniform vec2  cell_v = vec2(-24.0, 12.0);
uniform vec2  ground_shift = vec2(0.0);

group_uniforms tilemap.actor_glitch;

// ГЛИТЧ ПОЛА ПОД АКТОРАМИ (G и B каналы grid_mask). TileMapGenerator каждый
// кадр, пока актёр жив, пишет в G-канал силу глитча клеток под ним, а в
// B-канал — фазу последней покраски. Пока клетку красят — она горит в полную
// силу, после ухода актёра за ним остаётся хвост, гаснущий за trail_time.
uniform bool  actor_glitch_enabled = true;
uniform float actor_glitch_amount : hint_range(0.0, 1.0) = 0.5;
uniform float actor_trail_time  : hint_range(0.05, 16.0) = 1.6;
uniform float actor_trail_curve : hint_range(0.25, 4.0) = 1.0;
// Часы маски: TileMapGenerator подаёт своё время (_mask_time), чтобы возраст
// клеток считался без рассинхрона с TIME (пауза, time_scale).
uniform float mask_time = 0.0;

group_uniforms tilemap.faces;

// КАРТА ГРАНЕЙ (кастомные нормали). Дубликат атласа tileset.png: цвет кодирует,
// куда смотрит грань пикселя. Прозрачный пиксель карты = автогенерация грани.
uniform sampler2D face_map : filter_nearest, repeat_disable;
uniform bool use_face_map = false;

group_uniforms tilemap.glitch;

uniform bool  glitch_enabled = true;
uniform float glitch_edge : hint_range(0.05, 1.0) = 0.5;
uniform float glitch_curve : hint_range(1.0, 4.0) = 1.5;
uniform float edge_intensity : hint_range(0.0, 1.0) = 0.9;
uniform bool  glitch_lower_neighbors = false;
// Порог «уступа» в пикселях для glitch_lower_neighbors: сосед считается пустотой,
// только если его тайл ниже собственного минимум на столько (высоты из
// edge_heights, а не номера строк атласа).
uniform float glitch_lower_height : hint_range(0.0, 64.0) = 12.0;

group_uniforms tilemap.reveal;

// Проявление / испарение радиусом (терминал, пад, растворение мира).
uniform bool  reveal_enabled = false;
uniform vec2  reveal_center = vec2(0.0);
uniform float reveal_radius = 0.0;
uniform float reveal_width  = 3.0;
uniform int debug_mode : hint_enum("Off", "Faces", "Mask level", "Glitch strength", "Cell UV") = 0;

group_uniforms sprite;

// Проявление / испарение UI: 1 = на месте, 0 = нет. Двигает MenuScreen.
uniform float materialize : hint_range(0.0, 1.0) = 1.0;
uniform float glitch_intensity : hint_range(0.0, 1.0) = 0.0; // от потерянного HP
uniform float hit_burst : hint_range(0.0, 1.0) = 0.0;
uniform float fx_glitch : hint_range(0.0, 2.0) = 1.0;
uniform float fx_band : hint_range(0.0, 0.5) = 0.15;
uniform float burst_boost = 0.6;
uniform float dropout_amount : hint_range(0.0, 1.0) = 0.6;
uniform float echo_amount : hint_range(0.0, 1.0) = 0.5;
uniform float echo_offset = 3.0;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.6;
uniform float idle_chance : hint_range(0.0, 1.0) = 0.2;
// Яркость дождя на плоском спрайте.
uniform float flat_rain_amount : hint_range(0.0, 1.0) = 0.6;

const float PERIOD = 64.0;
// Период фазы покраски клетки актёром. Должен совпадать с
// ACTOR_TRAIL_PERIOD в TileMapGenerator.
const float TRAIL_PERIOD = 32.0;
const int MAX_LEVELS = 16;   // должно совпадать со скриптом

varying vec2 world_pos;
varying vec2 local_pos;
// Настоящий цвет вершин (modulate * self_modulate * тема). Во fragment() COLOR
// уже содержит выборку текстуры, поэтому modulate приходится забирать здесь.
varying vec4 v_modulate;

void vertex() {
		world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
		local_pos = VERTEX;
		v_modulate = COLOR;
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

// Время для плоского (UI) режима глитча.
float fx_time() {
		return time_override >= 0.0 ? time_override : TIME;
}

vec3 bright_of(vec3 c) {
		float mx = max(max(c.r, c.g), c.b);
		return mx > 0.15 ? c / mx : c;
}

// ---------------- ДОЖДЬ ----------------
vec2 rain_drop(vec2 cell, float seed) {
		float cx = cell.x + seed * 91.0;
		if (hash11(cx * 1.7 + 3.1) > density) return vec2(0.0);
		float phase = hash11(cx);
		float speed = mix(speed_min, speed_max, hash11(cx + 11.0));
		float len   = mix(trail_min, trail_max, hash11(cx + 23.0));
		// fx_time(), а не TIME: TIME замирает при Engine.time_scale = 0, а
		// дождь в меню должен идти даже на паузе (скрипты подают реальное
		// время в time_override). Для мира time_override = -1 → это TIME.
		float d = mod(fx_time() * speed + phase * PERIOD - cell.y, PERIOD);
		if (d > len) return vec2(0.0);
		float trail = 1.0 - d / len;
		trail *= trail;
		float n = hash21(cell + floor(fx_time() * flicker_speed) * 7.0 + seed * 13.0);
		float keep = step(n * sparkle, trail);
		float head = step(d, 1.0);
		return vec2(max(trail * keep, head), head);
}

// Объёмный режим: дождь течёт по граням тайла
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

// Плоский режим: вертикальные струи в локальных пикселях спрайта
vec2 rain_flat(vec2 p) {
		vec2 r = rain_drop(floor(p / pixel_size), 0.0);
		r.x = floor(r.x * rain_levels + 0.5) / rain_levels;
		return r;
}

// ---------------- МАСКА (тайлсет) ----------------
float cell_level(ivec2 c) {
		ivec2 p = c - mask_origin;
		if (p.x < 0 || p.y < 0 || p.x >= mask_size.x || p.y >= mask_size.y) return 0.0;
		return floor(texelFetch(grid_mask, p, 0).r * 255.0 + 0.5);
}

// Физическая высота тайла в клетке (px из edge_heights по строке атласа).
// -1.0 = пустота: клетка вне маски или на ней нет тайла ни на одном слое.
// Уровень в R-канале — это строка атласа + 1, поэтому пол (edge_heights[1] = 0)
// не спутывается с пустотой: пустота только при уровне 0.
float cell_height(ivec2 c) {
		float lvl = cell_level(c);
		if (lvl < 0.5) return -1.0;
		int idx = clamp(int(lvl) - 1, 0, MAX_LEVELS - 1);
		return edge_heights[idx];
}

float actor_cell_level(ivec2 c) {
		ivec2 p = c - mask_origin;
		if (p.x < 0 || p.y < 0 || p.x >= mask_size.x || p.y >= mask_size.y) return 0.0;
		return texelFetch(grid_mask, p, 0).g;
}

// Фаза последней покраски клетки актёром (B-канал); -1.0 = клетку не красили.
float actor_paint_phase(ivec2 c) {
		ivec2 p = c - mask_origin;
		if (p.x < 0 || p.y < 0 || p.x >= mask_size.x || p.y >= mask_size.y) return -1.0;
		return texelFetch(grid_mask, p, 0).b;
}

// 1.0 — клетку красят прямо сейчас; 0.0 — хвост полностью погас.
float actor_trail(ivec2 c) {
		float painted = actor_paint_phase(c);
		if (painted < 0.0) return 0.0;
		// Скрипт пакует фазу в байт с округлением ВНИЗ на 256 ступеней
		// (в текстуре хранится байт/255), поэтому *255/256 — обратное
		// преобразование: свежепокрашенная клетка не окажется «в будущем».
		float age = mod(mask_time / TRAIL_PERIOD - painted * 255.0 / 256.0 + 1.0, 1.0) * TRAIL_PERIOD;
		float k = clamp(1.0 - age / max(actor_trail_time, 0.05), 0.0, 1.0);
		return pow(k, actor_trail_curve);
}

// Билинейная интерполяция силы глитча актёров между центрами клеток
// с учётом затухания хвоста в каждой из них.
float actor_strength(vec2 cuv) {
		vec2 base = floor(cuv);
		vec2 t = cuv - base;
		float a = actor_cell_level(ivec2(base)) * actor_trail(ivec2(base));
		float b = actor_cell_level(ivec2(base) + ivec2(1, 0)) * actor_trail(ivec2(base) + ivec2(1, 0));
		float c = actor_cell_level(ivec2(base) + ivec2(0, 1)) * actor_trail(ivec2(base) + ivec2(0, 1));
		float d = actor_cell_level(ivec2(base) + ivec2(1, 1)) * actor_trail(ivec2(base) + ivec2(1, 1));
		return mix(mix(a, b, t.x), mix(c, d, t.x), t.y);
}

float void_distance(vec2 cuv) {
		ivec2 cc = ivec2(floor(cuv + 0.5));
		vec2 cd = cuv - vec2(cc);
		float own = cell_height(cc);
		float best = 1000.0;
		for (int j = -1; j <= 1; j++) {
				for (int i = -1; i <= 1; i++) {
						// Пустота — только клетки без тайла (края карты, ямы).
						// Режим glitch_lower_neighbors сравнивает ФИЗИЧЕСКИЕ высоты
						// тайлов (edge_heights): раньше сравнивались номера строк
						// атласа, из-за чего obstacle_high глитчил посреди комнаты —
						// пол в маске имел «меньший» уровень, чем препятствие.
						float h = cell_height(cc + ivec2(i, j));
						bool is_void = h < 0.0
								|| (glitch_lower_neighbors && own >= 0.0 && h < own - glitch_lower_height);
						if (!is_void) continue;
						vec2 q = max(abs(cd - vec2(float(i), float(j))) - 0.5, 0.0);
						best = min(best, length(q));
				}
		}
		return best;
}

float glitch_profile(float dist) {
		float t = 1.0 - smoothstep(0.0, max(glitch_edge, 0.001), dist);
		return pow(t, glitch_curve) * edge_intensity;
}

void fragment() {
		vec4 tex0 = texture(TEXTURE, UV);
		vec4 result = vec4(0.0);
		bool hidden = false;

		if (mode == 1) {
				// ═══════════════ ПЛОСКИЙ СПРАЙТ / UI ═══════════════
				result = tex0;
				float m  = 1.0 - materialize;
				float fx = pow(max(4.0 * m * (1.0 - m), 0.0), 0.6);
				float s_raw = clamp(glitch_intensity + hit_burst * burst_boost + fx * fx_glitch, 0.0, 1.0);

				if (s_raw > 0.001) {
						float tq = floor(fx_time() * glitch_fps);
						float gate_p = mix(idle_chance, 1.0, s_raw);
						float gate = step(hash21(vec2(tq, 5.0)), gate_p);
						gate = max(gate, step(0.05, hit_burst));
						gate = max(gate, step(0.001, fx));
						float s = s_raw * gate;

						if (s > 0.001) {
								vec2 pc = floor(local_pos / glitch_block);
								float row = floor(local_pos.y / tear_height);
								vec2 rk = vec2(row, tq);
								float s_eff = clamp(s * (0.7 + 0.6 * hash21(rk)), 0.0, 1.0);

								vec4 tex = tex0;
								float tear_on = step(hash21(rk + 41.0), tear_amount * s);
								float off_px = floor((hash21(rk + 77.0) - 0.5) * 2.0 * tear_max * s_eff * tear_on + 0.5);
								if (off_px != 0.0) {
										vec2 suv = UV + vec2(off_px * TEXTURE_PIXEL_SIZE.x, 0.0);
										tex = (suv.x < 0.0 || suv.x > 1.0) ? vec4(0.0) : texture(TEXTURE, suv);
								}

								float echo_px = floor(echo_offset * s + 0.5);
								if (echo_px >= 1.0 && tex.a < 0.01) {
										float dir = hash21(vec2(tq, 9.0)) > 0.5 ? 1.0 : -1.0;
										vec4 ghost = texture(TEXTURE, UV + vec2(dir * echo_px * TEXTURE_PIXEL_SIZE.x, 0.0));
										if (ghost.a > 0.01) {
												tex = vec4(ghost.rgb * 0.55, ghost.a * 0.6 * echo_amount);
										}
								}

								if (tex.a >= 0.01) {
										float n = hash21(pc + vec2(tq * 17.3, tq * 5.7));
										bool killed = n < s_eff * dropout_amount;
										if (killed) {
												result = vec4(0.0);
												vec2 sp_c = vec2(floor(pc.x / 3.0), pc.y);
												float sp = hash21(sp_c + vec2(tq * 3.1, 91.0 + tq * 11.0));
												float prob = glitch_noise * (0.4 + 0.6 * s_eff);
												if (tex0.a > 0.01 && sp < prob) {
														float c = hash21(pc * 1.7 + tq);
														vec3 dim = tex0.rgb * 0.35;
														vec3 bri = bright_of(tex0.rgb);
														vec3 nc = mix(dim, bri, c);
														nc = mix(nc, mix(bri, vec3(1.0), 0.7), step(0.93, c));
														result = vec4(nc, tex0.a);
												}
										} else {
												float flash = step(hash21(rk + 13.0), 0.2 * s) * flash_amount;
												vec3 col = mix(tex.rgb, bright_of(tex.rgb), flash);
												result = vec4(col, tex.a);
										}
								} else {
										result = vec4(0.0);
								}
						}
				}

				if (m > 0.0) {
						float tq2 = floor(fx_time() * glitch_fps);
						vec2 pc2 = floor(local_pos / glitch_block);
						float thr = mix(hash21(pc2 + 3.7), hash21(pc2 + vec2(tq2 * 17.3, tq2 * 5.7)), 0.35);
						float band = fx_band * fx;
						float d = thr - m;
						if (d < band) {
								float c = hash21(pc2 * 1.7 + tq2);
								vec3 bri = bright_of(tex0.rgb);
								vec3 nc = mix(tex0.rgb * 0.35, bri, c);
								nc = mix(nc, mix(bri, vec3(1.0), 0.7), step(0.93, c));
								if (d >= 0.0) {
										result = tex0.a > 0.01 ? vec4(nc, tex0.a) : vec4(0.0);
								} else {
										result = vec4(0.0);
										if (d > -band && tex0.a > 0.01 && hash21(pc2 * 2.3 + vec2(tq2 * 3.1, 7.0)) < 0.5) {
												result = vec4(nc, tex0.a);
										}
								}
						}
				}

				// ---------- ДОЖДЬ на спрайте (по итоговым видимым пикселям) ----------
				if (rain_enabled && result.a > 0.01) {
						vec2 rr = rain_flat(local_pos);
						vec3 rcol = mix(dim_color.rgb, trail_color.rgb, smoothstep(0.0, 0.7, rr.x));
						rcol = mix(rcol, head_color.rgb, rr.y);
						vec3 lit = result.rgb + rcol * rr.x * flat_rain_amount;
						result.rgb = mix(lit, head_color.rgb, rr.y * flat_rain_amount);
				}

		} else {
				// ═══════════════ ОБЪЁМНЫЙ ТАЙЛСЕТ ═══════════════
				float tw2 = tile_w * 0.5;
				float th2 = tile_h * 0.5;

				// ---------- 1. Какой тайл и где пиксель внутри спрайта ----------
				vec2 atlas_px = UV / TEXTURE_PIXEL_SIZE;
				int idx = clamp(int(floor(atlas_px.y / cell_h)), 0, MAX_LEVELS - 1);
				float H = edge_heights[idx];
				vec2 px = vec2(
						mod(atlas_px.x, atlas_stride_x),
						atlas_px.y - float(idx) * cell_h - (cell_h - tile_h - H)
				);

				// ---------- 2. Грань ----------
				vec2 dd = abs(px - vec2(tw2, th2)) / vec2(tw2, th2);
				bool is_top = H <= 0.0 || dd.x + dd.y <= 1.03;
				int face = is_top ? 0 : (px.x < tw2 ? 1 : 2);
				if (use_face_map) {
						vec4 fm = texelFetch(face_map, ivec2(atlas_px), 0);
						if (fm.a > 0.01) {
								float fr = fm.r * 255.0;
								face = fr < 42.0 ? 0 : (fr < 128.0 ? 1 : 2);
						}
				}

				// ---------- 3. Высота точки над землёй ----------
				float z;
				if (face == 0) {
						z = H;
				} else {
						float y_bot = th2 + H + (face == 1 ? px.x : tile_w - px.x) * (th2 / tw2);
						z = y_bot - px.y;
				}
				vec2 g_ground = world_pos + vec2(0.0, z);

				// ---------- 4. Координаты основания в клетках решётки ----------
				vec2 gp = g_ground + ground_shift;
				if (face == 1) gp += vec2(0.5, -0.25);
				if (face == 2) gp += vec2(-0.5, -0.25);
				float det = cell_u.x * cell_v.y - cell_u.y * cell_v.x;
				float inv_det = abs(det) > 0.0001 ? 1.0 / det : 0.0;
				vec2 gl = gp - grid_origin;
				vec2 cuv = vec2(gl.x * cell_v.y - gl.y * cell_v.x,
								cell_u.x * gl.y - cell_u.y * gl.x) * inv_det;

				// ---------- 4a. Сила глитча от пустоты ----------
				float s = 0.0;
				if (glitch_enabled && mask_size.x > 0 && mask_size.y > 0 && inv_det != 0.0) {
						s = glitch_profile(void_distance(cuv));
				}

				// ---------- 4a-bis. Глитч пола под актёрами (G/B-каналы маски) ----------
				if (actor_glitch_enabled && mask_size.x > 0 && inv_det != 0.0) {
						s = max(s, actor_strength(cuv) * actor_glitch_amount);
				}

				// ---------- 4b. Фронт проявления / испарения ----------
				float reveal_fade = 0.0;
				if (reveal_enabled && inv_det != 0.0) {
						float inside = reveal_radius - length(cuv - reveal_center);
						if (inside <= 0.0) {
								hidden = true;
						} else {
								float t = 1.0 - clamp(inside / max(reveal_width, 0.001), 0.0, 1.0);
								s = max(s, pow(t, glitch_curve));
								reveal_fade = smoothstep(0.75, 1.0, t);
						}
				}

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
						float k = s / max(edge_intensity, 0.001);
						result = vec4(mix(vec3(0.05, 0.15, 0.08), vec3(1.0, 0.1, 0.1), k), tex0.a);
				} else if (debug_mode == 4) {
						vec2 cd = cuv - floor(cuv + 0.5) + 0.5;
						result = vec4(cd, 0.0, tex0.a);
				} else {
						vec4  tex  = tex0;
						// fx_time(): у материалов, прошедших GlitchFx,
						// time_override может быть задан — глитч не должен
						// замирать на застывшем времени.
						float tq   = floor(fx_time() * glitch_fps);
						vec2  pc   = floor(world_pos / glitch_block);
						float s_eff = 0.0;

						if (s > 0.0) {
								float row = floor(world_pos.y / tear_height);
								vec2 rk = vec2(row, tq);
								s_eff = clamp(s * (0.7 + 0.6 * hash21(rk)), 0.0, 1.0);
								s_eff = max(s_eff, reveal_fade);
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
										vec2 r = vec2(0.0);
										if (rain_enabled) {
												r = (face == 0)
														? max(rain_flow(g_ground, H, 0), rain_flow(g_ground, H, 1))
														: rain_flow(g_ground, z, face - 1);
										}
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
		}

		if (hidden) result = vec4(0.0);
		// Modulate применяем ровно один раз (см. шапку файла): для текста это
		// цвет глифов, для спрайтов и стайлбоксов — modulate/modulate_color
		// темы, для тайлов — по-тайловая модуляция. При белом modulate
		// результат идентичен прежнему.
		result.rgb *= v_modulate.rgb;
		result.a *= v_modulate.a;
		COLOR = result;
}
