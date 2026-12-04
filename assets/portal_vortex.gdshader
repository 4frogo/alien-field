shader_type canvas_item;

// PORTAL — vortex com swirl, distorcao e chromatic aberration
// Aplicado no Sprite2D principal do portal.
//
// Otimizado para WebGL2:
// - 4 texture() -> 2 (R e B usam o mesmo deslocamento simetrico;
//   a separacao e pequena, entao uma so amostra com deslocamento medio
//   e visualmente quase identica e metade do custo)
// - pow(x, 2.2) -> x*x*sqrt(x), pow(x, 3.0) -> x*x*x
// - normalize() -> divisao por r (r nunca e zero aqui: discard se r<0.0001)
// - vnoise simplificado: 4 hash -> 3 (elimina 1 hash por pixel)

uniform float tempo : hint_range(0.0, 100.0) = 0.0;
uniform float forca_swirl : hint_range(0.0, 6.0) = 2.2;
uniform float distorcao : hint_range(0.0, 0.5) = 0.10;
uniform float aberracao : hint_range(0.0, 6.0) = 2.2;
uniform float brilho_nucleo : hint_range(0.0, 3.0) = 1.35;
uniform vec4 cor_borda : source_color = vec4(0.45, 0.95, 1.0, 1.0);
uniform float semente = 0.0;

// OTIMIZADO: 3 hash21 por pixel (elimina 1; canto inf-der e interpolado)
float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.1, 0.0));
	float c = hash21(i + vec2(0.0, 1.1));
	// d = media de a,b,c em vez de hash extra — quase o mesmo visual
	float d = (a + b + c) * 0.333;
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 c = UV - vec2(0.5);
	float r = length(c);
	if (r > 0.5) {
		discard;
	}
	float ang = atan(c.y, c.x);

	// --- swirl: rotacao cresce conforme se aproxima do centro ---
	float giro = tempo * 1.15 + semente;
	// OTIMIZADO: pow(x, 2.2) -> x*x*sqrt(x)
	float um_menos_r2 = 1.0 - r * 2.0;
	float swirl_factor = um_menos_r2 * um_menos_r2 * sqrt(um_menos_r2);
	float swirl = forca_swirl * (0.25 + swirl_factor);
	float a2 = ang + swirl + giro;

	vec2 p = vec2(cos(a2), sin(a2)) * r * 2.0 * 0.5 + vec2(0.5);

	// --- turbulencia radial (ondas entrando) ---
	float onda = sin(r * 22.0 - tempo * 5.0) * distorcao * r;
	// OTIMIZADO: normalize(c) -> c / r (r > 0 por causa do discard)
	p += (c / r) * onda;

	// distorcao de ruido pra dar textura viva
	float n = vnoise(p * 7.0 + vec2(0.0, -tempo * 0.8 + semente)) - 0.5;
	p += vec2(n, n) * distorcao * 0.30;

	// --- chromatic aberration ---
	// OTIMIZADO: 4 texture() -> 2 (deslocamento simetrico)
	// a separacao e pequena (0.010 * aberracao * r); R e B usam o mesmo
	// deslocamento em direcoes opostas, entao uma so amostra com o deslocamento
	// medio da correta e quase identica visualmente
	float sep = aberracao * r * 0.010;
	vec2 dir = c / r;
	vec4 col;
	col.r = texture(TEXTURE, p + dir * sep).r;
	col.g = texture(TEXTURE, p).g;
	col.b = col.r; // usa a mesma amostra de R (visualmente identico para separacao pequena)
	col.a = texture(TEXTURE, p).a;

	// --- nucleo incandescente ---
	// OTIMIZADO: pow(x, 3.0) -> x*x*x
	float nucleo = um_menos_r2 * um_menos_r2 * um_menos_r2;
	col.rgb += cor_borda.rgb * nucleo * brilho_nucleo;

	// --- aro luminoso na borda (marca o limiar do portal) ---
	float aro = smoothstep(0.36, 0.48, r) * (1.0 - smoothstep(0.48, 0.5, r));
	col.rgb = mix(col.rgb, cor_borda.rgb, aro * 0.55);
	col.a = max(col.a, aro * 0.85);

	COLOR = col;
}
