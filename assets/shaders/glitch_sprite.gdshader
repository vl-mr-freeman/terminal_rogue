shader_type canvas_item;

// ================= УПРАВЛЯЕТ СКРИПТ =================
uniform float glitch_intensity : hint_range(0.0, 1.0) = 0.0; // от потерянного HP
uniform float hit_burst : hint_range(0.0, 1.0) = 0.0;        // короткая вспышка при уроне

// ================= ПОЯВЛЕНИЕ / РАСТВОРЕНИЕ (управляет GlitchFx) =================
uniform float materialize : hint_range(0.0, 1.0) = 1.0;  // 1 = на месте, 0 = нет
uniform float fx_glitch : hint_range(0.0, 2.0) = 1.0;    // сила помех во время перехода
uniform float fx_band : hint_range(0.0, 0.5) = 0.15;     // ширина фронта из мусора

// ================= НАСТРОЙКИ =================
uniform float burst_boost = 0.6;        // насколько вспышка добавляет силы
uniform float glitch_fps : hint_range(1.0, 60.0) = 14.0;
uniform float glitch_block : hint_range(1.0, 4.0) = 1.0;
uniform float tear_height : hint_range(1.0, 8.0) = 2.0;   // высота полосы разрыва, px
uniform float tear_max : hint_range(0.0, 16.0) = 6.0;     // макс. сдвиг полосы, px
uniform float tear_amount : hint_range(0.0, 1.0) = 0.7;
uniform float dropout_amount : hint_range(0.0, 1.0) = 0.6; // сколько пикселей выпадает
uniform float glitch_noise : hint_range(0.0, 1.0) = 0.35;  // цифровой мусор вместо выпавших
uniform float echo_amount : hint_range(0.0, 1.0) = 0.5;    // призрачная копия сбоку
uniform float echo_offset = 3.0;                           // сдвиг копии при полной силе, px
uniform float flash_amount : hint_range(0.0, 1.0) = 0.6;   // яркие мигающие полосы
uniform float idle_chance : hint_range(0.0, 1.0) = 0.2;    // вероятность глитча в "спокойный" момент при малой силе

varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// Яркая версия того же оттенка. Тёмные пиксели (контуры) не трогаем.
vec3 bright_of(vec3 c) {
	float mx = max(max(c.r, c.g), c.b);
	return mx > 0.15 ? c / mx : c;
}

void fragment() {
	vec4 tex0 = texture(TEXTURE, UV);
	vec4 result = tex0;

	// прогресс перехода: m = 0 на месте, m = 1 нет; fx = 0 на концах, максимум в середине
	float m  = 1.0 - materialize;
	float fx = pow(max(4.0 * m * (1.0 - m), 0.0), 0.6);

	float s_raw = clamp(glitch_intensity + hit_burst * burst_boost + fx * fx_glitch, 0.0, 1.0);

	if (s_raw > 0.001) {
		float tq = floor(TIME * glitch_fps);

		// Всплески: при малой силе глитч включается не всегда, при большой почти постоянно.
		float gate_p = mix(idle_chance, 1.0, s_raw);
		float gate = step(hash21(vec2(tq, 5.0)), gate_p);
		gate = max(gate, step(0.05, hit_burst));   // при ударе всегда включён
		gate = max(gate, step(0.001, fx));         // во время перехода глитч всегда включён
		float s = s_raw * gate;

		if (s > 0.001) {
			vec2 pc = floor(local_pos / glitch_block);
			float row = floor(local_pos.y / tear_height);
			vec2 rk = vec2(row, tq);

			// у каждой полосы своя сила и свой сдвиг
			float s_eff = clamp(s * (0.7 + 0.6 * hash21(rk)), 0.0, 1.0);

			// ---------- 1. Горизонтальные разрывы ----------
			vec4 tex = tex0;
			float tear_on = step(hash21(rk + 41.0), tear_amount * s);
			float off_px = floor((hash21(rk + 77.0) - 0.5) * 2.0 * tear_max * s_eff * tear_on + 0.5);
			if (off_px != 0.0) {
				vec2 suv = UV + vec2(off_px * TEXTURE_PIXEL_SIZE.x, 0.0);
				tex = (suv.x < 0.0 || suv.x > 1.0) ? vec4(0.0) : texture(TEXTURE, suv);
			}

			// ---------- 2. Эхо: бледная копия того же цвета рядом с силуэтом ----------
			float echo_px = floor(echo_offset * s + 0.5);
			if (echo_px >= 1.0 && tex.a < 0.01) {
				float dir = hash21(vec2(tq, 9.0)) > 0.5 ? 1.0 : -1.0;
				vec4 ghost = texture(TEXTURE, UV + vec2(dir * echo_px * TEXTURE_PIXEL_SIZE.x, 0.0));
				if (ghost.a > 0.01) {
					tex = vec4(ghost.rgb * 0.55, ghost.a * 0.6 * echo_amount);
				}
			}

			if (tex.a >= 0.01) {
				// ---------- 3. Выпадение пикселей и мусор ----------
				float n = hash21(pc + vec2(tq * 17.3, tq * 5.7));
				bool killed = n < s_eff * dropout_amount;
				if (killed) {
					result = vec4(0.0);
					// мусор рисуем только внутри исходного силуэта, цвет = оттенок самого спрайта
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
					// ---------- 4. Яркие мигающие полосы ----------
					float flash = step(hash21(rk + 13.0), 0.2 * s) * flash_amount;
					vec3 col = mix(tex.rgb, bright_of(tex.rgb), flash);
					result = vec4(col, tex.a);
				}
			} else {
				result = vec4(0.0);
			}
		}
	}

	// ---------- 5. Растворение / сборка из мусора ----------
	if (m > 0.0) {
		float tq2 = floor(TIME * glitch_fps);
		vec2 pc2 = floor(local_pos / glitch_block);
		// порог пикселя: в основном постоянный шум + немного мерцания
		float thr = mix(hash21(pc2 + 3.7), hash21(pc2 + vec2(tq2 * 17.3, tq2 * 5.7)), 0.35);
		float band = fx_band * fx;
		float d = thr - m;
		if (d < band) {
			float c = hash21(pc2 * 1.7 + tq2);
			vec3 bri = bright_of(tex0.rgb);
			vec3 nc = mix(tex0.rgb * 0.35, bri, c);
			nc = mix(nc, mix(bri, vec3(1.0), 0.7), step(0.93, c));
			if (d >= 0.0) {
				// фронт: пиксель вот-вот соберётся / рассыплется
				result = tex0.a > 0.01 ? vec4(nc, tex0.a) : vec4(0.0);
			} else {
				result = vec4(0.0);
				// только что растворившиеся пиксели ещё мерцают мусором
				if (d > -band && tex0.a > 0.01 && hash21(pc2 * 2.3 + vec2(tq2 * 3.1, 7.0)) < 0.5) {
					result = vec4(nc, tex0.a);
				}
			}
		}
	}

	COLOR = result;
}