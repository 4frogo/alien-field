shader_type canvas_item;
// Icone de ESCUDO (escudoG.png): quad 2x alto — metade de baixo = arte,
// metade de cima = AR da explosao. O liquido e feito de PARTICULAS de
// plasma (verdes + vermelhas fervendo, 2 escalas) e drena da DIREITA
// PRA ESQUERDA com o dano. Ao ZERAR o vidro ESTOURA (clarao, trincas,
// onda de choque) e o liquido vira particulas que voam pelo ar. Escudo
// CRITICO (ultimo quarto): particulas ficam vermelhas e o liquido
// pulsa. PNG com fundo preto OPUACO — key por CANAL MAXIMO abre o
// fundo; a moldura e desenhada POR CIMA do liquido.

uniform sampler2D tex : source_color, filter_linear;
uniform float nivel : hint_range(0.0, 1.0) = 1.0;
uniform float critico : hint_range(0.0, 1.0) = 0.0;
uniform float explosao : hint_range(0.0, 1.0) = 0.0;
uniform float nivel_exp : hint_range(0.0, 1.0) = 1.0;
uniform float tempo = 0.0;

// ---- GEOMETRIA DA PELE (verde / roxa) ----
// onde a arte fica dentro do quad (x, y, largura, altura em UV do quad).
// O UV do Control comeca NO TOPO, entao y=0.5 e a metade de BAIXO.
uniform vec4 arte_rect = vec4(0.0, 0.5, 1.0, 0.5);
// o "vidro" (buraco onde o liquido mora): semi-eixos e centro, na UV da arte
uniform vec2 vidro_eixo = vec2(0.335, 0.180);
uniform vec2 vidro_centro = vec2(0.5, 0.5);
// 1 = a arte tem ALPHA (chave pelo alfa); 0 = chave pelo canal maximo
uniform float key_alpha : hint_range(0.0, 1.0) = 0.0;
// 1 = acresenta arcos eletricos no liquido (pele roxa)
uniform float eletrico : hint_range(0.0, 1.0) = 0.0;

// ---- CORES DA PELE ----
uniform vec3 cor_liq = vec3(0.24, 1.0, 0.44);
uniform vec3 cor_fund = vec3(0.03, 0.30, 0.11);
uniform vec3 cor_part = vec3(0.80, 1.0, 0.86);
uniform vec3 cor_crit = vec3(1.0, 0.30, 0.24);
uniform vec3 cor_vidro = vec3(0.02, 0.09, 0.05);
uniform vec3 cor_onda = vec3(0.85, 1.0, 0.9);
// PREENCHIMENTO: leito_cor = cor do plasma no fundo do liquido;
// leito_alfa = opacidade base do leito (o quanto ele aparece).
uniform float leito_cor : hint_range(0.0, 1.0) = 0.55;
uniform float leito_alfa : hint_range(0.0, 1.0) = 0.45;

const vec3 VERDE = vec3(0.24, 1.0, 0.44);
const vec3 VERDE_FUND = vec3(0.03, 0.30, 0.11);
const vec3 VERMELHA = vec3(1.0, 0.30, 0.24);
const vec3 BRANCO_PART = vec3(0.80, 1.0, 0.86);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// hash 1D barato (1 sin) para serrilhados
float hash11(float x) {
	return fract(sin(x * 127.1) * 43758.5453);
}

// arco eletrico: trilho serpenteante + serrilhado ruidoso
float arco(vec2 uv, float t, float seed) {
	float trilho = 0.5 + 0.30 * sin(uv.x * (6.0 + seed * 5.0) + seed * 17.0
		+ t * (4.5 + seed * 3.0));
	float serril = (hash11(floor(uv.x * 30.0 + t * 26.0) + seed * 91.0) - 0.5) * 0.16;
	return abs(uv.y - trilho - serril);
}

void fragment() {
	// espaco da arte: o retangulo arte_rect dentro do quad (padrao: metade
	// de baixo, 2x mais alto que a arte -> metade de cima = AR da explosao)
	vec2 q = (UV - arte_rect.xy) / arte_rect.zw;
	vec2 uva = clamp(q, vec2(0.0), vec2(1.0));
	float na_arte = step(0.0, q.x) * step(q.x, 1.0)
		* step(0.0, q.y) * step(q.y, 1.0);
	vec4 orna = texture(tex, uva);
	// chave: por ALPHA (arte com transparencia) ou por CANAL MAXIMO
	// (preto puro = fundo; tom colorido do metal fica SOLIDO)
	float oa;
	if (key_alpha > 0.5) {
		oa = smoothstep(0.10, 0.55, orna.a) * na_arte;
	} else {
		float chaves = max(orna.r, max(orna.g, orna.b));
		oa = smoothstep(0.015, 0.045, chaves) * na_arte;
	}

	// "vidro" interno: elipse no buraco da moldura
	vec2 e = (uva - vidro_centro) / vidro_eixo;
	float d = length(e);
	float dentro = 1.0 - smoothstep(0.88, 1.0, d);

	// frente ondulante: liquido ancorado na ESQUERDA; o dano drena da
	// direita pra esquerda (fx: 1.0 cheio -> 0.0 vazio)
	float onda = sin(uva.y * 11.0 + tempo * 2.8) * 0.012
		+ sin(uva.y * 23.0 - tempo * 4.1) * 0.006;
	float fx = nivel + onda * (0.30 + 0.70 * (1.0 - nivel));
	float liq = smoothstep(fx + 0.006, fx - 0.004, uva.x);

	// ---- PARTICULAS de plasma: 1 camada com grid maior (verde+vermelha fervendo) ----
	float dens = 0.0;
	vec3 cor_dens = vec3(0.0);
	{
		vec2 grade = vec2(36.0, 18.0);
		vec2 p = uva * grade + vec2(tempo * 0.115, tempo * 0.050);
		vec2 cid = floor(p);
		vec2 lf = fract(p) - 0.5;
		float h0 = hash(cid);
		float h1 = hash(cid + 7.0);
		float h2 = hash(cid + 13.0);
		float h3 = hash(cid + 5.0);
		float h4 = hash(cid + 9.0);
		vec2 off = vec2(h1, h2) - 0.5;
		// fervura: cada particula treme no lugar (reusa hash direto como seed)
		vec2 tremer = vec2(sin(tempo * 5.3 + h3 * 40.0),
			cos(tempo * 4.7 + hash(cid + 3.0) * 40.0)) * 0.13;
		float dd = length(lf - off * 0.72 - tremer);
		float tam = 0.15 + 0.20 * h3;
		float nucleo = smoothstep(tam, tam * 0.35, dd);
		float halo = smoothstep(tam * 2.6, tam * 0.5, dd) * 0.42;
		// verde ou vermelha (~26%); CRITICO empurra a mistura pro vermelho
		vec3 cp = mix(cor_liq, cor_crit,
			step(0.74 - 0.45 * critico, h4));
		cp = mix(cp, cor_part, nucleo * 0.5);
		float brl = nucleo + halo;
		dens = brl;
		cor_dens = cp;
	}

	// corpo: leito fraco do liquido, mais vivo perto da frente
	float leito = liq * dentro;
	float prof = clamp(1.0 - (fx - uva.x) * 3.0, 0.0, 1.0); // 1 = na frente
	vec3 cl = mix(cor_fund, cor_liq, prof * leito_cor);
	// particulas por cima do leito
	cl = mix(cl, cor_dens, clamp(dens * 1.25, 0.0, 1.0));
	// brilho atrás da frente: enche melhor o vidro, como um líquido
	// de plasma denso, não só pontos soltos
	float calha = liq * dentro * clamp((fx - uva.x) * 5.0, 0.0, 1.0);
	cl = mix(cl, cor_liq * 1.35, calha * 0.45);
	cl *= 1.0 + calha * 0.35;

	// menisco na frente (nucleo + halo); CRITICO esquenta a cor dele
	vec3 cor_men = mix(cor_part, vec3(1.0, 0.62, 0.55), critico);
	float m_core = smoothstep(0.008, 0.0, abs(uva.x - fx)) * dentro;
	float m_halo = smoothstep(0.055, 0.0, abs(uva.x - fx)) * dentro;
	cl = mix(cl, cor_men, m_core * 0.85);
	// CRITICO: liquido pulsa em brilho ate o escudo ser recomprado
	cl *= 1.0 + 0.32 * critico * (0.5 + 0.5 * sin(tempo * 9.0));

	// BARRA CHEIA: raios elétricos difundindo pelo vidro (pele verde e roxa).
	// É o sinal visual de "escudo no máximo".
	float cheia = smoothstep(0.88, 0.99, nivel);
	if (cheia > 0.02) {
		float da1 = arco(uva, tempo * 1.6, 0.0);
		float da2 = arco(uva, tempo * 2.1, 1.7);
		float raios = smoothstep(0.040, 0.0, da1) * 0.85
			+ smoothstep(0.014, 0.0, da1) * 1.35
			+ smoothstep(0.034, 0.0, da2) * 0.70
			+ smoothstep(0.012, 0.0, da2) * 1.15;
		raios *= liq * dentro * cheia
			* (0.35 + 0.65 * hash(vec2(floor(tempo * 11.0), 5.0)));
		cl = mix(cl, cor_part * 1.3, clamp(raios, 0.0, 1.0) * 0.90);
		// rim aceso contornando o vidro cheio
		float aro = smoothstep(0.68, 0.88, d) * dentro * cheia;
		cl = mix(cl, cor_part * 1.2, aro * 0.55);
	}

	// ARCOS ELETRICOS no liquido (pele roxa): 2 trilhos serrilhados
	// atravessando o plasma, piscando em fatias de tempo
	if (eletrico > 0.5) {
		float da1 = arco(uva, tempo * 1.3, 0.0);
		float da2 = arco(uva, tempo * 1.8, 1.7);
		float arcos = smoothstep(0.030, 0.0, da1) * 0.70
			+ smoothstep(0.011, 0.0, da1) * 1.05
			+ smoothstep(0.026, 0.0, da2) * 0.55
			+ smoothstep(0.010, 0.0, da2) * 0.90;
		arcos *= liq * dentro
			* (0.25 + 0.75 * hash(vec2(floor(tempo * 13.0), 5.0)));
		cl = mix(cl, cor_part, clamp(arcos, 0.0, 1.0) * 0.85);
	}

	// EXPLOSAO: liquido some cedo e o vidro estoura (repara no fim)
	float liq_exp = 1.0 - smoothstep(0.0, 0.18, explosao);
	float vidro = 1.0 - smoothstep(0.0, 0.06, explosao)
		* (1.0 - smoothstep(0.80, 0.98, explosao));
	// vidro escuro de fundo (container legivel com escudo vazio)
	float a1 = 0.30 * dentro * vidro;
	// liquido por cima do vidro
	float a2 = clamp(leito * max(leito_alfa, 0.60) + dens * leito * 1.05
		+ m_core * 0.85 + m_halo * 0.35, 0.0, 1.0) * liq_exp;
	vec3 c = cl * a2 + cor_vidro * a1 * (1.0 - a2);
	float a = a2 + a1 * (1.0 - a2);
	if (a > 0.001) {
		c /= a;
	}
	// moldura por cima (preto keyado vira transparente)
	c = orna.rgb * oa + c * (1.0 - oa);
	a = oa + a * (1.0 - oa);

	// ---------------- EXPLOSAO DO ESCUDO ----------------
	// o vidro estoura (clarao + trincas + onda de choque) e o liquido
	// vira particulas que voam pelo ar, caindo com gravidade
	if (explosao > 0.001) {
		float ex = explosao;
		vec2 dd = (uva - vec2(0.5)) * vec2(1.0, 2.0);
		float rr = length(dd);
		float aa = atan(dd.y, dd.x);

		// clarao do estouro (instante zero)
		float flash = smoothstep(0.12, 0.0, ex) * dentro;
		c = mix(c, vec3(1.0), flash * 0.85);
		a = max(a, flash * 0.85);

		// onda de choque expandindo pra fora (esverdeada)
		float anel_e = smoothstep(0.025, 0.0, abs(rr - ex * 1.15))
			* (1.0 - smoothstep(0.30, 0.65, ex));
		c = mix(c, cor_onda, anel_e * 0.8);
		a = max(a, anel_e * 0.8);

		// trincas radiais serrilhadas (3 raios)
		float setor = floor((aa + 3.14159) / 2.0944);
		float ang_set = (setor - 1.0) * 2.0944
			+ (hash(vec2(setor, 7.0)) - 0.5) * 0.9;
		float dist_ang = abs(aa - ang_set) * rr;
		float serr = (hash(vec2(floor(rr * 42.0), setor)) - 0.5) * 0.06;
		float trinca = smoothstep(0.018, 0.0, abs(dist_ang - serr))
			* smoothstep(0.58, 0.12, rr);
		trinca *= smoothstep(0.01, 0.06, ex) * (1.0 - smoothstep(0.25, 0.60, ex));
		c = mix(c, vec3(1.0), trinca * 0.9);
		a = max(a, trinca * 0.9);

		// particulas: nascem do volume do liquido e voam pelo ar
		vec2 pc = uva * vec2(34.0, 17.0);
		vec2 cid = floor(pc);
		// 5 hashes por celula (era 7): os valores derivados reusam os mesmos
		float h1 = hash(cid + 1.1);
		float h2 = hash(cid + 4.7);
		float h3 = hash(cid + 8.3);
		float h4 = hash(cid + 12.9);
		float h5 = hash(cid + 15.3);
		vec2 rnd = vec2(h1, h2) - 0.5;
		float dist = 0.35 + 0.85 * h3;
		vec2 origem = vec2(h4 * nivel_exp - 0.5, (h5 - 0.5) * 0.34);
		vec2 pos = origem + rnd * vec2(2.0, 3.4) * dist * ex;
		pos.y += 0.55 * ex * ex; // cai no ar
		vec2 dp = (uva - vec2(0.5) - pos) * vec2(1.0, 2.0);
		float tam = (0.020 + 0.030 * fract(h1 * 91.7 + h2 * 13.3)) * (1.0 - ex * 0.55);
		float part = smoothstep(tam, tam * 0.35, length(dp));
		float vivas = step(fract(h2 * 57.1 + h3 * 31.9), 0.72); // so 72% viram particula
		part *= vivas * (1.0 - ex) * (1.0 - ex);
		vec3 cor_p = mix(cor_liq, cor_crit, step(0.6, hash(cid + 31.0)));
		cor_p = mix(cor_p, cor_part, clamp(0.75 - ex, 0.0, 1.0));
		c = cor_p * part + c * (1.0 - part);
		a = part + a * (1.0 - part);
	}
	COLOR = vec4(c, a);
}
