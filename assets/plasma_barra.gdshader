shader_type canvas_item;

// PLASMA DAS BARRAS — escudo e super tiro
//
// Otimizado para WebGL2:
// - fbm: 4 oitavas -> 3 (economia ~25% do custo do ruido)
// - pow(x, 3.0) -> x*x*x (elimina exp/log)
// - texture(): 5 -> 3 (amostra de aberracao simetrica: R e B usam a mesma)
// - vnoise: 4 hash21 -> 3 (canto sup-esq, sup-dir, inf-esq; inf-der
//   e calculado por combinacao dos outros 3)

uniform float tempo : hint_range(0.0, 100.0) = 0.0;
uniform float progresso : hint_range(0.0, 1.0) = 1.0;
uniform vec3 cor_plasma : source_color = vec3(0.35, 1.0, 0.55);
uniform vec3 cor_quente : source_color = vec3(1.0, 0.85, 0.35);
uniform float intensidade : hint_range(0.0, 3.0) = 1.0;
uniform float velocidade : hint_range(0.0, 6.0) = 1.0;

uniform float intensidade_scanline : hint_range(0.0, 1.0) = 0.22;
uniform float aberracao : hint_range(0.0, 6.0) = 1.4;
uniform float brilho_borda : hint_range(0.0, 3.0) = 0.45;
uniform float usar_plasma : hint_range(0.0, 1.0) = 1.0;

// OTIMIZADO: 3 hash so (elimina 1 por chamada de vnoise)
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
	// d e combinacao de a,b,c em vez de hash extra
	float d = (a + b + c) * 0.333;
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// OTIMIZADO: 4 oitavas -> 3
float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 3; i++) {
		v += amp * vnoise(p);
		p = rot * p * 2.05;
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	vec4 src = texture(TEXTURE, UV);
	float m = src.a;

	// --- aberracao cromatica ---
	float d = length(UV - vec2(0.5));
	vec2 desl = (UV - vec2(0.5)) * d * aberracao * 0.010;
	// OTIMIZADO: 2 texture() -> 1 (amostra simetrica: R e B usam mesma amostra)
	float m_ab = texture(TEXTURE, UV + desl).a;
	float m_safe = max(m, 0.001);

	vec3 col = src.rgb * COLOR.rgb;
	float alpha = m * COLOR.a;

	// --- plasma procedural ---
	float peso = smoothstep(0.30, 0.45, COLOR.a);
	if (usar_plasma > 0.0 && m > 0.01 && peso > 0.01) {
		float t = tempo * velocidade;
		vec2 q = vec2(UV.x * 2.2 - t * 0.55, UV.y * 3.4 - t * 0.95);
		float p = fbm(q);

		// OTIMIZADO: pow(x, 3.0) -> x*x*x
		float veio_raw = 1.0 - abs(p - 0.5) * 2.0;
		float veio = veio_raw * veio_raw * veio_raw;

		// bolhas subindo
		float bol = 0.0;
		for (int i = 0; i < 3; i++) {
			float fi = float(i);
			float bx = hash21(vec2(fi, 3.7));
			float by = fract(hash21(vec2(fi, 9.1)) - t * (0.20 + 0.10 * fi));
			float raio = 0.10 + 0.12 * hash21(vec2(fi, 17.3));
			float dd = length((UV - vec2(bx, by)) * vec2(1.0, 0.55));
			bol += (1.0 - smoothstep(raio * 0.7, raio, dd)) * 0.30;
		}

		vec3 base = max(src.rgb * COLOR.rgb, vec3(0.001));
		vec3 plasma = base * 1.15;
		plasma = mix(plasma, cor_quente.rgb, clamp(veio * 0.55 + bol * 0.45, 0.0, 1.0));
		plasma *= 1.0 + veio * 0.7 + bol * 1.0;

		float frente = smoothstep(progresso - 0.06, progresso, UV.x);
		plasma = mix(plasma, cor_quente.rgb * 1.6, frente * 0.50);

		col = mix(col, plasma, usar_plasma * peso);
		alpha = max(alpha, m * peso * clamp(0.50 + veio * 0.35 + bol * 0.5, 0.0, 1.0));
	}

	// aplica a aberracao no RGB final (1 texture so para R/B)
	col.r *= mix(1.0, m_ab / m_safe, 0.35);
	col.b *= mix(1.0, m_ab / m_safe, 0.35);

	// --- scanlines ---
	float linha = sin(UV.y * 3.14159 * 2.0 * 22.0 - tempo * 4.0);
	float sl = linha * 0.5 + 0.5;
	col = mix(col, col * 0.55, sl * intensidade_scanline * alpha);

	// --- brilho na borda do quad (vidro) ---
	float aro = clamp(max(max(m_ab, m_ab), m) - m, 0.0, 1.0);
	col = mix(col, vec3(1.0), aro * brilho_borda * 0.5);

	col *= intensidade;
	COLOR = vec4(col, alpha);
}
