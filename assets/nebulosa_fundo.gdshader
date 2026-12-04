shader_type canvas_item;
// Nebulosa procedural + estrelas cintilantes para o fundo do space.
// Fica ATRAS das artes de cenario (z_index -20) e preenche o "vazio"
// preto com nebulosa colorida e estrelas com parallax proprio.

uniform float scroll : hint_range(0.0, 2000.0) = 0.0;
uniform float tempo : hint_range(0.0, 100.0) = 0.0;
uniform vec3 cor_base = vec3(0.015, 0.008, 0.035);
uniform vec3 cor_nebulosa_a = vec3(0.35, 0.06, 0.45);   // roxo/magenta
uniform vec3 cor_nebulosa_b = vec3(0.05, 0.30, 0.42);   // azul/ciano
uniform vec3 cor_nebulosa_c = vec3(0.45, 0.10, 0.08);   // vermelho/quente
uniform float intensidade_nebulosa : hint_range(0.0, 3.0) = 1.0;
uniform float densidade_estrelas : hint_range(0.0, 1.0) = 0.75;
uniform float brilho_estrelas : hint_range(0.0, 2.0) = 1.0;

// hash barato: 1 sin + 1 dot (antes: 2 fract + 1 dot + 1 mul)
float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec2 hash22(vec2 p) {
	float n = hash21(p);
	return vec2(n, hash21(p + n));
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// 3 oitavas (antes 5): 1 unica chamada, as 3 camadas sao derivadas dela
float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 3; i++) {
		v += amp * vnoise(p);
		p = rot * p * 2.02;
		amp *= 0.5;
	}
	return v;
}

// estrelas: grid com hash por celula, tamanho e brilho variaveis
// loop 2x2 (antes 3x3): menos celulas visitadas, mesmo visual
vec3 estrelas(vec2 uv, float escala, float parallax, float semente) {
	vec3 acc = vec3(0.0);
	vec2 p = uv * escala;
	p.y += scroll * parallax;
	vec2 cel = floor(p);
	vec2 f = fract(p);
	for (int oy = 0; oy <= 1; oy++) {
		for (int ox = 0; ox <= 1; ox++) {
			vec2 o = vec2(float(ox), float(oy));
			vec2 id = cel + o;
			vec2 h = hash22(id + semente);
			// so algumas celulas tem estrela (sparse)
			if (h.x > densidade_estrelas) {
				continue;
			}
			vec2 pos = o + vec2(h.x, h.y);
			float d = length(f - pos);
			float r = mix(0.02, 0.09, hash21(id + 17.3));
			float brilho = hash21(id + 51.7);
			// cintilacao com fase individual
			float tw = 0.55 + 0.45 * sin(tempo * mix(1.0, 4.0, brilho) + brilho * 30.0);
			float a = smoothstep(r, 0.0, d) * mix(0.35, 1.0, brilho) * tw;
			// cor da estrela: maioria branco-azulada, algumas quentes
			vec3 c = mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.85, 0.65), hash21(id + 91.1));
			acc += c * a;
		}
	}
	return acc;
}

void fragment() {
	vec2 uv = UV;

	// --- nebulosa: 1 fbm reamostrado em 3 escalas/offsets ---
	vec2 p1 = vec2(uv.x * 2.4, uv.y * 1.6 - scroll * 0.030) + vec2(0.0, 0.0);
	vec2 p2 = vec2(uv.x * 4.1 + 13.7, uv.y * 2.8 - scroll * 0.055);
	vec2 p3 = vec2(uv.x * 7.3 + 41.2, uv.y * 5.1 - scroll * 0.090);

	// fbm de 3 oitavas tem maximo 0.875: normaliza pra 0..1
	float b = fbm(p1) / 0.875;
	// camadas 2 e 3: reamostragem barata (1 vnoise) misturada com o base
	float n1 = b;
	float n2 = mix(b, vnoise(p2), 0.5);
	float n3 = mix(b, vnoise(p3), 0.4);

	// gradiente vertical: mais quente embaixo, mais frio em cima
	float g = uv.y;

	vec3 neb = vec3(0.0);
	float s1 = smoothstep(0.286, 1.0, n1);
	neb += cor_nebulosa_a * (s1 * s1) * (0.55 + 0.45 * g);
	float s2 = smoothstep(0.400, 1.0, n2);
	neb += cor_nebulosa_b * (s2 * s2 * sqrt(s2)) * (0.60 * (1.0 - g) + 0.20);
	float s3 = smoothstep(0.514, 1.0, n3);
	neb += cor_nebulosa_c * (s3 * s3 * s3 * sqrt(s3)) * (0.30 + 0.55 * g);

	// brilho interno das "nuvens" densas
	float bn = n1 * n2;
	neb += vec3(0.10, 0.05, 0.16) * (bn * sqrt(bn)) * 2.0;

	neb *= intensidade_nebulosa;

	// --- estrelas em 2 profundidades ---
	vec3 st = estrelas(uv, 26.0, 0.075, 0.0)   * 0.70;
	st += estrelas(uv, 44.0, 0.130, 31.7)      * 1.30;
	st *= brilho_estrelas;

	// --- vinheta suave nas bordas pra focar o centro ---
	// Gradiente bem largo e fraco: com o vinheta antigo (0.55) as bordas
	// escureciam forte e o contorno da nebulosa virava um oval visivel.
	vec2 c = uv - vec2(0.5);
	float vinh = 1.0 - smoothstep(0.20, 1.10, length(c * vec2(0.85, 0.55)));
	neb *= mix(0.80, 1.0, vinh);
	st  *= mix(0.88, 1.0, vinh);

	// --- preenchimento de base da nebulosa ---
	// Sem isso o fbm deixa um BURACO escuro no meio da nuvem e o olho le
	// um circulo gigante no centro da tela (a neblina da frente deixava
	// a borda desse buraco ainda mais visivel). Um chao tenue de nebulosa
	// preenche o vazio sem apagar o desenho da nuvem.
	neb += vec3(0.045, 0.022, 0.070);

	vec3 col = cor_base + neb + st;

	COLOR = vec4(col, 1.0);
}
