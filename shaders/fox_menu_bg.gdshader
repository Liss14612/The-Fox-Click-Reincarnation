shader_type canvas_item;

// ---------------------------------------------------------------- UNIFORMS
// Всё ниже задаёт menu_background.gd.

uniform int tier : hint_range(0, 3) = 0;               // 0..3 = T1..T4
uniform float intensity : hint_range(0.0, 1.0) = 0.0;  // (phase-1) % 4 / 3
uniform float t = 0.0;                                  // своё время
uniform bool calm = false;                              // «Снизить визуальный шум»
uniform float scar_amount : hint_range(0.0, 1.0) = 0.0; // 0 = нет шрама
uniform float boot : hint_range(0.0, 1.0) = 1.0;        // 0..1 проявление фона при входе, 1 = готово
uniform vec2 res = vec2(1600.0, 900.0);                 // размер Layer в пикселях
uniform vec2 seal_pos = vec2(0.566, 0.55);              // центр печати (UV)
uniform vec2 fox_pos = vec2(0.83, 0.53);                // центр лиса (UV)
uniform float seal_radius = 146.0;                      // радиус печати, px
uniform vec2 fox_half = vec2(100.0, 135.0);             // полуразмеры лиса, px

// ---------------------------------------------------------------- ПАЛИТРА

const vec3 BG          = vec3(5.0, 0.0, 0.0) / 255.0;      // #050000
const vec3 GRID_DIM    = vec3(44.0, 4.0, 12.0) / 255.0;    // #2c040c
const vec3 LINE_MID    = vec3(74.0, 6.0, 20.0) / 255.0;    // #4a0614
const vec3 LINE_HOT    = vec3(138.0, 10.0, 34.0) / 255.0;  // #8a0a22 (потолок фона)
const vec3 ACCENT_CORE = vec3(196.0, 18.0, 48.0) / 255.0;  // #c41230
const vec3 SCAR_A      = vec3(58.0, 10.0, 20.0) / 255.0;   // #3a0a14
const vec3 SCAR_B      = vec3(138.0, 10.0, 34.0) / 255.0;  // #8a0a22

// ---------------------------------------------------------------- ПАРАМЕТРЫ ТИРОВ (мин → макс по intensity)

const float BR_MIN[4]     = float[4](0.34, 0.44, 0.54, 0.64);
const float BR_MAX[4]     = float[4](0.46, 0.58, 0.72, 0.90);
const float SP_MIN[4]     = float[4](0.20, 0.40, 0.60, 0.70);
const float SP_MAX[4]     = float[4](0.30, 0.55, 0.85, 1.10);
const float PH_MIN[4]     = float[4](0.0, 0.35, 0.9, 1.0);   // пульс, Гц
const float PH_MAX[4]     = float[4](0.0, 0.50, 1.2, 1.6);
const float GL_IV_SLOW[4] = float[4](9.0, 6.5, 5.0, 4.0);    // интервал глитча при intensity = 0 (сек)
const float GL_IV_FAST[4] = float[4](6.0, 4.5, 3.2, 2.2);    // интервал глитча при intensity = 1 (сек)
const float GRAIN[4]      = float[4](0.030, 0.040, 0.050, 0.060);
const float VIGN[4]       = float[4](0.50, 0.45, 0.40, 0.35);
const float GRID_W[4]     = float[4](1.0, 0.85, 0.55, 0.35);
const float TB[4]         = float[4](0.45, 0.65, 0.85, 1.0); // жёсткость луча входа

const float PULSE_AMP = 0.35;

// ---------------------------------------------------------------- ХЕШИ / ШУМ

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
	return vec2(hash21(p), hash21(p + 37.17));
}

float vnoise1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash11(i), hash11(i + 1.0), f);
}

float vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Voronoi: x = расстояние до ближайшей точки, y = до второй. Разность даёт «трещины».
vec2 voronoi(vec2 p, float tt) {
	vec2 ip = floor(p);
	vec2 fp = fract(p);
	float f1 = 8.0;
	float f2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = hash22(ip + g);
			o = 0.5 + 0.45 * sin(tt + 6.2831853 * o);
			vec2 r = g + o - fp;
			float d = dot(r, r);
			if (d < f1) {
				f2 = f1;
				f1 = d;
			} else if (d < f2) {
				f2 = d;
			}
		}
	}
	return vec2(sqrt(f1), sqrt(f2));
}

// Падающие «глифы» 3x5 (hex-поток T2 и дождь 0/1 T4). px — эталонные пиксели.
float glyph_rain(vec2 px, vec2 cs, float fall, float density) {
	float colid = floor(px.x / cs.x);
	float spd_col = 0.4 + hash11(colid * 1.7);
	float py = px.y - t * fall * spd_col;
	vec2 cell = vec2(colid, floor(py / cs.y));
	vec2 loc = vec2(fract(px.x / cs.x), fract(py / cs.y));
	float lit = step(1.0 - density, hash21(cell + 11.0));
	vec2 g = floor(loc * vec2(3.0, 5.0));
	float bit = step(0.5, hash21(cell * 7.3 + g));
	float inside = step(0.15, loc.x) * step(loc.x, 0.85) * step(0.15, loc.y) * step(loc.y, 0.85);
	float trail = pow(1.0 - fract(py / (cs.y * 16.0) + hash11(colid * 3.1)), 2.0);
	return lit * bit * inside * trail;
}

// Осциллограмма (T2).
float wave_line(vec2 rp, float y0, float amp, float freq, float phase) {
	float env = 0.6 + 0.4 * sin(rp.x * freq * 0.37 - phase * 0.6);
	float y = y0 + amp * sin(rp.x * freq + phase) * env;
	y += (vnoise1(rp.x * 0.12 + phase * 3.0) - 0.5) * amp * 0.5;
	return 1.0 - smoothstep(0.0, 1.6, abs(rp.y - y));
}

// ---------------------------------------------------------------- MAIN

void fragment() {
	vec2 uv = UV;
	float k = max(res.y / 900.0, 0.5);   // масштаб паттернов относительно 900p
	vec2 rs = res / k;                   // размер экрана в эталонных пикселях
	vec2 p = uv * res;                   // реальные пиксели
	int ti = clamp(tier, 0, 3);
	float ie = clamp(intensity, 0.0, 1.0);
	float anim = calm ? 0.0 : 1.0;

	// --- параметры тира
	float b = mix(BR_MIN[ti], BR_MAX[ti], ie) * (calm ? 0.75 : 1.0);
	float spd = mix(SP_MIN[ti], SP_MAX[ti], ie) * anim;
	float gain = clamp(b * 1.3, 0.0, 1.0);
	float ph = t * spd;   // фаза анимации; в calm = 0

	// --- пульс (calm: дыхание 0.25 Гц, амплитуда ×0.3, только T3/T4)
	float hz = mix(PH_MIN[ti], PH_MAX[ti], ie);
	float amp = PULSE_AMP;
	if (calm) {
		hz = (ti >= 2) ? 0.25 : 0.0;
		amp = PULSE_AMP * 0.3;
	}
	float pulse = 1.0;
	if (hz > 0.0) {
		float s = pow(0.5 + 0.5 * sin(TAU * hz * t), 2.0);
		pulse = 1.0 - amp * (1.0 - s);
	}

	// --- защитная маска отключена: фон не затемняется под UI, печатью, лисом и углом
	float mask = 1.0;

	// --- глитч-срыв + срыв на луче входа (сдвигают только рисунок фона)
	vec2 suv = uv;
	float gl_iv = mix(GL_IV_SLOW[ti], GL_IV_FAST[ti], ie);
	float gcyc = t / gl_iv;
	float gk = floor(gcyc);
	float gf = fract(gcyc) * gl_iv;
	float gact = anim * step(gf, 0.12);
	float gcy = hash11(gk * 3.7);
	float gh = mix(0.04, 0.10, hash11(gk * 9.1));
	float gband = gact * step(abs(uv.y - gcy), gh);
	suv.x += gband * (hash11(gk * 5.3) - 0.5) * 0.06;

	float boot_on = step(boot, 0.999);
	float yf = boot * 1.25 - 0.10;   // положение луча входа (UV y)
	float bfront = boot_on * step(abs(uv.y - yf), 0.04);
	suv.x += bfront * (hash11(floor(uv.y * res.y / 5.0) + floor(t * 25.0)) - 0.5) * 0.05 * TB[ti];

	vec2 rp = suv * rs;   // эталонные пиксели

	vec3 col = BG;

	// --- сетка 64 px (во всех тирах, слабее к T4)
	vec2 gp = rp;
	gp.y += ph * 12.0 * float(ti >= 1);
	vec2 gfr = fract(gp / 64.0);
	vec2 gdd = min(gfr, 1.0 - gfr) * 64.0;
	float gline = 1.0 - smoothstep(0.0, 1.0, min(gdd.x, gdd.y));
	col = max(col, GRID_DIM * gline * clamp(b * 3.0, 0.0, 1.0) * GRID_W[ti] * pulse * mask);

	// ============================================================ T1 TERMINAL
	if (ti == 0) {
		// мёртвые пиксели (с ростом intensity — больше)
		vec2 pc = floor(rp / 3.0);
		float dthr = mix(0.9993, 0.9984, ie);
		float dead = step(dthr, hash21(pc + 5.0));
		float blink = mix(1.0, 0.4 + 0.6 * step(0.0, sin(t * 1.3 + hash21(pc) * 6.2831853)), anim);
		col = max(col, LINE_MID * dead * blink * mask);

		// вспышка сегмента линии сетки (чаще с ростом intensity)
		float ivl = mix(5.0, 3.0, ie);
		float bk = floor(t / ivl);
		float bact = anim * step(fract(t / ivl) * ivl, 0.4);
		float brow = floor(hash11(bk) * 14.0) * 64.0;
		float bline = 1.0 - smoothstep(0.0, 1.0, abs(rp.y - brow));
		float bx0 = hash11(bk * 2.3) * 0.6 * rs.x;
		float bseg = step(bx0, rp.x) * step(rp.x, bx0 + mix(0.25, 0.4, ie) * rs.x);
		col = max(col, LINE_MID * bline * bseg * bact * mask);

		// медленная полоса «роллинга» CRT
		float yr = fract(ph * 0.25) * (rs.y + 240.0) - 120.0;
		float rd = (rp.y - yr) / 70.0;
		float roll = exp(-rd * rd);
		col += vec3(0.035, 0.0, 0.005) * roll * mix(0.6, 1.0, ie) * mask;

		// мигающий курсор терминала
		vec2 cp = vec2(0.60, 0.90) * rs;
		vec2 cd = abs(rp - cp) - vec2(7.0, 12.0);
		float cur = step(max(cd.x, cd.y), 0.0);
		float cblink = calm ? 0.6 : step(0.5, fract(t * 0.9));
		col = max(col, LINE_MID * cur * cblink * mask);
	}

	// ============================================================ T2 SIGNAL
	if (ti == 1) {
		// мёртвые пиксели (реже)
		vec2 pc = floor(rp / 3.0);
		float dead = step(0.9992, hash21(pc + 5.0));
		float blink = mix(1.0, 0.4 + 0.6 * step(0.0, sin(t * 1.3 + hash21(pc) * 6.2831853)), anim);
		col = max(col, LINE_MID * dead * blink * 0.8 * mask);

		// hex-поток справа: с ростом intensity полоса шире и плотнее
		float sedge = mix(0.90, 0.80, ie);
		float strip = smoothstep(sedge, sedge + 0.05, uv.x);
		float gr = glyph_rain(rp, vec2(9.0, 14.0), spd * 100.0, mix(0.45, 0.70, ie));
		col = max(col, LINE_MID * gr * strip * gain * 1.2 * mask);

		// осциллограммы сверху и снизу
		float wamp = mix(6.0, 14.0, ie);
		float w1 = wave_line(rp, 0.07 * rs.y, wamp, 0.018, ph * 9.0);
		float w2 = wave_line(rp, 0.945 * rs.y, wamp * 0.8, 0.026, -ph * 11.0);
		col = max(col, LINE_HOT * (w1 + w2) * gain * 0.75 * pulse * mask);

		// пакеты-импульсы по горизонтальным линиям сетки
		float prow = floor(gp.y / 64.0 + 0.5);
		float onrow = 1.0 - smoothstep(0.0, 1.5, abs(gp.y - prow * 64.0));
		float pgate = step(mix(0.65, 0.35, ie), hash11(prow * 3.17));
		float phead = fract(ph * 0.12 * (0.4 + hash11(prow * 5.3)) + hash11(prow * 7.7)) * (rs.x + 200.0) - 100.0;
		float pd = phead - rp.x;
		float ptail = step(0.0, pd) * clamp(1.0 - pd / 110.0, 0.0, 1.0);
		col = max(col, LINE_HOT * onrow * pgate * ptail * gain * mask);

		// дрейфующие горизонтальные линии
		float hy = uv.y * 6.0 + ph * 0.04;
		float hi = floor(hy);
		float hfr = fract(hy);
		float hdist = min(hfr, 1.0 - hfr) * rs.y / 6.0;
		float hl = (1.0 - smoothstep(0.0, 1.0, hdist)) * step(0.55, hash11(hi * 1.9));
		col = max(col, LINE_MID * hl * gain * 0.6 * pulse * mask);
	}

	// ============================================================ T3 FRACTURE
	if (ti == 2) {
		// трещины: ширина, свечение и охват растут с intensity
		vec2 vv = voronoi(rp / 200.0, ph * 0.3);
		float edge = vv.y - vv.x;
		float cw = mix(0.028, 0.05, ie);
		float crack = 1.0 - smoothstep(0.0, cw, edge);
		float cglow = (1.0 - smoothstep(0.0, cw * 5.0, edge)) * 0.22;
		float gate = step(mix(0.50, 0.28, ie), vnoise2(rp / 150.0));
		// пульс «крови», бегущий по трещинам от печати
		float ds_rp = length(rp - seal_pos * rs);
		float flow = 0.5 + 0.5 * sin(ds_rp * 0.02 - ph * 2.0);
		float cmod = mix(0.65, 1.0, flow);
		col = max(col, LINE_HOT * (crack + cglow) * gate * gain * cmod * pulse * mask);

		// пульс-линии по краям
		float yl = min(min(abs(uv.y - 0.07), abs(uv.y - 0.18)), min(abs(uv.y - 0.82), abs(uv.y - 0.93))) * rs.y;
		float pl = 1.0 - smoothstep(0.0, 1.5, yl);
		col = max(col, LINE_HOT * pl * gain * 0.8 * pulse * mask);

		// сканирующая полоса
		float sx = fract(ph * 0.05);
		float bar = (1.0 - smoothstep(0.0, 0.03, abs(uv.x - sx))) * step(0.0, sin(t * 0.4 + 1.0));
		col = max(col, LINE_MID * bar * gain * 0.6 * mask);
	}

	// ============================================================ T4 APOTHEOSIS
	float acc_ring = 0.0;
	if (ti == 3) {
		vec2 sc = seal_pos * res;
		vec2 fc = fox_pos * res;
		vec2 sv = p - sc;
		float ds = length(sv);

		// расходящиеся кольца от печати
		float rphase = ds / (seal_radius * 0.55) - ph * 0.6;
		float ring = pow(0.5 + 0.5 * cos(TAU * rphase), 10.0);
		ring *= 1.0 - smoothstep(seal_radius * 1.6, seal_radius * 4.5, ds);
		col = max(col, LINE_HOT * ring * gain * 0.85 * pulse * mask);

		// вращающееся пунктирное гало (24 сегмента)
		float ha = atan(sv.y, sv.x);
		float hdash = step(0.45, fract((ha + ph * 0.1) / TAU * 24.0));
		float hring = 1.0 - smoothstep(0.0, 2.0 * k, abs(ds - seal_radius * 2.5));
		col = max(col, LINE_HOT * hring * hdash * gain * pulse * mask);

		// лучи от лиса (острее с ростом intensity)
		vec2 fv = p - fc;
		float flen = length(fv);
		float fang = atan(fv.y, fv.x);
		float rays = pow(0.5 + 0.5 * cos(fang * 20.0 + ph * 0.15), mix(6.0, 12.0, ie));
		rays *= smoothstep(fox_half.y * 1.2, fox_half.y * 3.0, flen) * (1.0 - smoothstep(res.y * 0.5, res.y * 1.4, flen));
		col = max(col, LINE_HOT * rays * gain * 0.6 * pulse * mask);

		// дождь 0/1
		float rain = glyph_rain(rp, vec2(10.0, 16.0), spd * 110.0, mix(0.12, 0.32, ie));
		col = max(col, LINE_MID * rain * gain * 0.7 * (calm ? 0.6 : 1.0) * mask);

		// тонкое кольцо для вспышек accent_core
		float ra = 1.0 - smoothstep(0.0, 1.5 * k, abs(ds - seal_radius * 3.1));
		float seg = step(0.3, vnoise1(ha * 6.0 + ph));
		float flash = pow(0.5 + 0.5 * sin(TAU * max(hz, 0.25) * t), 6.0);
		acc_ring = ra * seg * flash * mix(0.35, 1.0, ie) * (calm ? 0.5 : 1.0) * mask;
	}

	// --- тонкий оттенок в полосе глитч-срыва
	col = max(col, LINE_MID * gband * 0.3 * mask);

	// --- шрам реинкарнации: между печатью и лисом
	if (scar_amount > 0.0) {
		float sa = clamp(scar_amount, 0.0, 1.0);
		float twitch = anim * step(fract(t / 12.0) * 12.0, 0.1);
		float scx = mix(seal_pos.x, fox_pos.x, 0.5) + twitch * 1.5 * k / res.x;
		float jag = (vnoise1(suv.y * 40.0) - 0.5) * (2.0 + 2.0 * sa) * k / res.x;
		float hw = 1.25 * k / res.x;
		float sline = 1.0 - smoothstep(hw * 0.5, hw, abs(suv.x - scx - jag));
		float cont = step(mix(0.60, 0.25, sa), vnoise1(suv.y * 10.0 + 3.0));
		float salpha = mix(0.35, 1.0, sa) * (calm ? 0.6 : 1.0);
		col = max(col, mix(SCAR_A, SCAR_B, sa) * sline * cont * salpha);
	}

	// --- зерно (в calm = 0)
	float gr_amt = GRAIN[ti] * anim;
	float gn = hash21(floor(p / 2.0) + floor(t * 10.0) * 17.0);
	col += vec3(1.0, 0.1, 0.15) * gn * gr_amt * 0.6 * mask;

	// --- проявление фона при входе: всё ниже луча скрыто, на луче яркая линия
	float reveal = 1.0 - boot_on * smoothstep(yf, yf + 0.12, uv.y);
	col = mix(BG, col, reveal);
	float fl = (1.0 - smoothstep(0.0, 2.0 * k, abs(uv.y - yf) * res.y)) * boot_on;
	col = max(col, LINE_HOT * fl * TB[ti]);

	// --- потолок яркости фона
	col = min(col, LINE_HOT);

	// --- вспышки accent_core (единственное исключение из потолка)
	col = max(col, ACCENT_CORE * acc_ring * reveal);

	// --- T4: мерцание перегрузки на поздних фазах
	float flick = 1.0 - 0.18 * step(0.965, hash11(floor(t * 16.0))) * smoothstep(0.6, 1.0, ie) * anim * float(ti == 3);
	col *= flick;

	// --- виньетка
	float vd = length(uv - 0.5);
	col *= 1.0 - VIGN[ti] * smoothstep(0.30, 0.75, vd);

	COLOR = vec4(col, 1.0);
}