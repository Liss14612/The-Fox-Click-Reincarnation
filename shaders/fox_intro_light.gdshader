shader_type canvas_item;
render_mode blend_add;

uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float glitch : hint_range(0.0, 1.0) = 0.0;
uniform bool calm = false;
uniform vec2 target = vec2(0.40, 0.36);   // куда падает конус (UV)
uniform vec2 res = vec2(1600.0, 900.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = UV;
	float aspect = res.x / res.y;
	float anim = calm ? 0.0 : 1.0;

	// источник над экраном, слегка качается
	vec2 origin = vec2(target.x + sin(TIME * 0.35) * 0.04 * anim, -0.08);
	vec2 d = (uv - origin) * vec2(aspect, 1.0);
	float len = max(length(d), 0.0001);
	vec2 dir = normalize((target - origin) * vec2(aspect, 1.0));
	float c = dot(d / len, dir);

	// узкое ядро + широкая полутень, затухание по длине
	float core = smoothstep(0.965, 0.995, c);
	float wide = smoothstep(0.80, 0.985, c);
	float along = 1.0 - smoothstep(0.2, 1.35, len);
	float cone = (core * 0.55 + wide * 0.45) * along;

	// общий красный отсвет сверху и пятно света у цели
	float top = pow(clamp(1.0 - uv.y, 0.0, 1.0), 2.5) * 0.35;
	float pd = length((uv - target) * vec2(aspect, 1.0));
	float pool = (1.0 - smoothstep(0.0, 0.45, pd)) * 0.25;

	// редкое мерцание и глитч-полосы (в calm выключены)
	float flick = 1.0 - anim * 0.10 * step(0.965, hash21(vec2(floor(TIME * 14.0), 3.0))) * strength;
	float bars = anim * glitch * step(0.985, hash21(vec2(floor(uv.y * 70.0), floor(TIME * 14.0))));

	float k = strength * (cone + top + pool) * flick;
	vec3 col = vec3(1.0, 0.06, 0.12) * k * 0.55 + vec3(0.9, 0.05, 0.1) * bars * 0.35;
	col = min(col, vec3(0.70, 0.12, 0.18));
	COLOR = vec4(col, 1.0);
}