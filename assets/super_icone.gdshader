shader_type canvas_item;
// barrasuperhold.png com PLASMA ELETRIFICADO enchendo da esquerda pra
// direita com a carga. O quad e 2x mais alto que a arte: metade de baixo
// = icone, metade de cima = AR, onde os raios REALISTAS voam quando a
// carga chega no maximo com o L ainda segurado (pronta).
// Camadas de energia no liquido: nucleo tubular, turbulencia gaseosa,
// faixas rolando, 2 filamentos, 2 ARCOS serrilhados, faiscas com halo,
// rim aceso no tanque, menisco com halo largo e tremida global.
// RELAMPOS: trilho serrilhado, nucleo branco + halo azulado, uma
// ramificacao por raio e estroboscopio (RESTRIKE: novo raio a cada
// ciclo, semente nova). Soltou o tiro: o vidro ESTOURA (clarao +
// trincas + onda de choque) e o liquido vira particulas no ar.

uniform sampler2D tex : source_color, filter_linear;
uniform float carga : hint_range(0.0, 1.0) = 0.0;
uniform float pronto : hint_range(0.0, 1.0) = 0.0;
uniform float tempo = 0.0;
uniform float explosao : hint_range(0.0, 1.0) = 0.0;
uniform float carga_exp : hint_range(0.0, 1.0) = 1.0;

// ---- GEOMETRIA DA PELE (verde / roxa) ----
// UV do Control comeca NO TOPO: y=0.5 e a metade de BAIXO (padrao verde)
uniform vec4 arte_rect = vec4(0.0, 0.5, 1.0, 0.5);
uniform vec2 vidro_eixo = vec2(0.380, 0.215);
uniform vec2 vidro_centro = vec2(0.5, 0.5);
uniform float key_alpha : hint_range(0.0, 1.0) = 0.0;

// ---- CORES DA PELE ----
uniform vec3 cor_baixa = vec3(1.0, 0.90, 0.33);   // carga baixa
uniform vec3 cor_media = vec3(1.0, 0.52, 0.07);   // carga media
uniform vec3 cor_alta = vec3(1.0, 0.14, 0.09);    // carga cheia
uniform vec3 cor_branco = vec3(1.0, 0.97, 0.86);
uniform vec3 cor_azul = vec3(0.42, 0.76, 1.0);    // halo dos raios
uniform vec3 cor_tanque = vec3(0.10, 0.035, 0.02);// tanque vazio
// PREENCHIMENTO: tubo_larg = meia-altura do nucleo brilhante do plasma
// (0.42 = so o miolo; 1.6 = o liquido ilumina o interior INTEIRO do vidro).
// base_liq = alfa base do liquido (o quanto ele "aparece" no fundo).
uniform float tubo_larg : hint_range(0.02, 2.0) = 1.6;
uniform float base_liq : hint_range(0.0, 1.0) = 0.85;
uniform float cor_escura : hint_range(0.0, 1.0) = 0.10; // quanto o plasma apaga nas bordas

const vec3 VERMELHO = vec3(1.0, 0.14, 0.09);
const vec3 LARANJA = vec3(1.0, 0.52, 0.07);
const vec3 AMARELO = vec3(1.0, 0.90, 0.33);
const vec3 BRANCO_QUENTE = vec3(1.0, 0.97, 0.86);
const vec3 AZUL_ELETRICO = vec3(0.42, 0.76, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// distancia de um ponto a um segmento
float dist_seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-5), 0.0, 1.0);
	return length(pa - ba * h);
}

// raio REALISTA: trilho serrilhado de 4 trechos (zigzag com deslocamento
// perpendicular; envelope sin() zera o desvio nas pontas e maxima no meio).
// O desvio vem de um sin() (barato) em vez de hash() por trecho.
float raio_zig(vec2 p, vec2 ini, vec2 fim, float semente, float amp) {
	vec2 dir = fim - ini;
	float comp = max(length(dir), 1e-4);
	vec2 nor = vec2(-dir.y, dir.x) / comp;
	float dmin = 1e9;
	vec2 ant = ini;
	for (int i = 1; i <= 4; i++) {
		float t = float(i) / 5.0;
		float desl = sin(semente * 1.7 + float(i) * 2.3) * 0.5
			* amp * comp * sin(t * 3.14159);
		vec2 pt = ini + dir * t + nor * desl;
		dmin = min(dmin, dist_seg(p, ant, pt));
		ant = pt;
	}
	dmin = min(dmin, dist_seg(p, ant, fim));
	return dmin;
}

// ramificacao: versao curta do trilho (3 trechos) - desvia menos
float raio_zig_curto(vec2 p, vec2 ini, vec2 fim, float semente, float amp) {
	vec2 dir = fim - ini;
	float comp = max(length(dir), 1e-4);
	vec2 nor = vec2(-dir.y, dir.x) / comp;
	float dmin = 1e9;
	vec2 ant = ini;
	for (int i = 1; i <= 3; i++) {
		float t = float(i) / 4.0;
		float desl = sin(semente * 1.3 + float(i) * 3.1) * 0.5
			* amp * comp * sin(t * 3.14159);
		vec2 pt = ini + dir * t + nor * desl;
		dmin = min(dmin, dist_seg(p, ant, pt));
		ant = pt;
	}
	dmin = min(dmin, dist_seg(p, ant, fim));
	return dmin;
}

// hash 1D barato (1 sin) para serrilhados
float hash11(float x) {
	return fract(sin(x * 127.1) * 43758.5453);
}

// arco eletrico: trilho serpenteante + serrilhado ruidoso (distancia)
float arco(vec2 uv, float t, float seed) {
	float trilho = 0.5 + 0.30 * sin(uv.x * (6.0 + seed * 5.0) + seed * 17.0
		+ t * (4.5 + seed * 3.0));
	float serril = (hash11(floor(uv.x * 30.0 + t * 26.0) + seed * 91.0) - 0.5) * 0.16;
	return abs(uv.y - trilho - serril);
}

// faisca COM halo: ponto luminoso dentro da celula (nao pixel solto)
// 2 hashes por celula (o 2o hash serve de semente E de posicao)
float faisca_halo(vec2 uv, vec2 dens, float vel, float lim, float t) {
	vec2 p = uv * dens + vec2(t * vel, -t * vel * 1.3);
	vec2 cid = floor(p);
	vec2 lf = fract(p) - 0.5;
	float h1 = hash(cid);
	float h2 = hash(cid + 13.0);
	vec2 off = vec2(h1, h2) - 0.5;
	float d = length(lf - off * 0.6);
	float tw = 0.55 + 0.45 * sin(t * 37.0 + h1 * 80.0);
	return step(lim, h1) * smoothstep(0.34, 0.0, d) * tw;
}

// faisca miuda SEM hash: campo senoidal caro em ALU mas 0 hashes
float faisca_seno(vec2 uv, float t) {
	vec2 p = uv * vec2(72.0, 34.0) + vec2(t * 0.35, -t * 0.45);
	vec2 s = sin(p * 3.0 + vec2(t * 6.0, -t * 4.0));
	float d = length(s) * 0.55;
	return smoothstep(0.62, 0.95, d) * (0.55 + 0.45 * sin(t * 29.0));
}

void fragment() {
	// espaco da arte: o retangulo arte_rect dentro do quad (padrao: metade
	// de baixo; metade de cima = AR onde os raios voam)
	vec2 q = (UV - arte_rect.xy) / arte_rect.zw;
	vec2 uva = clamp(q, vec2(0.0), vec2(1.0));
	float na_arte = step(0.0, q.x) * step(q.x, 1.0)
		* step(0.0, q.y) * step(q.y, 1.0);
	vec4 orna = texture(tex, uva);
	// chave: por ALPHA (arte com transparencia) ou por CANAL MAXIMO
	float oa;
	if (key_alpha > 0.5) {
		oa = smoothstep(0.10, 0.55, orna.a) * na_arte;
	} else {
		float chaves = max(orna.r, max(orna.g, orna.b));
		oa = smoothstep(0.015, 0.045, chaves) * na_arte;
	}

	// tanque: elipse na camara do ornamento
	vec2 e = (uva - vidro_centro) / vidro_eixo;
	float le = length(e);
	float dentro = 1.0 - smoothstep(0.86, 1.0, le);

	// frente ondulante da esquerda (0) pra direita (1)
	float ond = sin(uva.y * 18.0 + tempo * 6.0) * 0.009
		+ sin(uva.y * 41.0 - tempo * 9.5) * 0.005
		+ sin(uva.y * 90.0 + tempo * 14.0) * 0.002;
	float fx = carga + ond * (0.35 + 0.65 * (1.0 - carga));
	float df = fx - uva.x;                   // >0: dentro do liquido
	float liq = smoothstep(-0.003, 0.006, df);
	float deep = clamp(df * 2.4, 0.0, 1.0); // 0 = frente, 1 = fundo

	// cor base do plasma pela carga
	vec3 cor_liq = mix(cor_baixa, cor_media, smoothstep(0.0, 0.55, carga));
	cor_liq = mix(cor_liq, cor_alta, smoothstep(0.55, 1.0, carga));

	// ----- PLASMA (so importa onde tem LIQUIDO) -----
	// todo o bloco pesado (turbulencia, arcos, faiscas, filamentos) e
	// pulado quando a frente do liquido nao cobre o pixel: com o super
	// descarregado (HUD ocioso) isso economiza quase tudo.
	vec3 cl = vec3(0.0);
	float a_liq = 0.0;
	if (liq > 0.004) {
	// nucleo tubular (brilha no meio da altura)
	float tubo = smoothstep(tubo_larg, 0.02, abs(uva.y - 0.5));

	// turbulencia gaseosa
	float w1 = sin(uva.x * 14.0 + tempo * 3.2) * sin(uva.y * 21.0 - tempo * 2.6);
	float w2 = sin((uva.x + uva.y) * 27.0 - tempo * 4.8)
		* sin((uva.x - uva.y) * 33.0 + tempo * 4.1);
	float turb = 0.5 + 0.28 * w1 + 0.22 * w2;

	// faixas de energia rolando pra tras
	float faixa = pow(0.5 + 0.5 * sin(uva.x * 10.0 + uva.y * 4.0 + tempo * 9.0), 4.0);

	// 2 filamentos serpenteando, cintilando
	float f1 = smoothstep(0.030, 0.0,
		abs(uva.y - (0.40 + 0.09 * sin(uva.x * 17.0 + tempo * 8.5))));
	float f2 = smoothstep(0.024, 0.0,
		abs(uva.y - (0.60 + 0.08 * sin(uva.x * 21.0 - tempo * 10.5 + 2.0))));
	float filamentos = (f1 * 0.70 + f2 * 0.55)
		* (0.35 + 0.65 * (0.5 + 0.5 * sin(tempo * 23.0 + uva.x * 6.0)));

	// 2 ARCOS eletricos serrilhados atravessando o liquido
	float da1 = arco(uva, tempo, 0.0);
	float da2 = arco(uva, tempo * 1.25, 1.7);
	float arcos = smoothstep(0.042, 0.0, da1) * 0.55
		+ smoothstep(0.013, 0.0, da1) * 1.15
		+ smoothstep(0.036, 0.0, da2) * 0.45
		+ smoothstep(0.011, 0.0, da2) * 1.00;
	// piscam em fatias de tempo (arco nao fica ligado direto)
	arcos *= 0.30 + 0.70 * (0.35 + 0.65 * hash11(floor(tempo * 13.0) + 5.0));

	// faiscas: 1 escala com hash (celulas) + 1 campo senoidal (sem hash)
	float fa1 = faisca_halo(uva, vec2(54.0, 24.0), 0.0, 0.972, tempo);
	float fa2 = faisca_seno(uva + vec2(0.37, 0.11), tempo * 1.7);
	float faiscas = fa1 * 1.15 + fa2 * 0.75;

	// rim aceso do tanque (vidro eletrificado)
	float anel = smoothstep(0.68, 0.86, le) * dentro
		* (0.35 + 0.30 * sin(tempo * 8.0 + le * 14.0));

	// ------- energia total -------
	float energia = tubo * (0.45 + 0.75 * turb) * (0.50 + 0.55 * (1.0 - deep))
		+ faixa * 0.55
		+ filamentos * 1.0
		+ arcos * liq
		+ faiscas * liq
		+ anel * 0.5;
	energia = max(energia, 0.0);

	// corpo: bordas escuras -> cor viva -> branco quente
	cl = mix(cor_liq * cor_escura, cor_liq, clamp(energia, 0.0, 1.0));
	cl = mix(cl, cor_branco, clamp(energia - 0.82, 0.0, 1.0) * 0.9);
	// overbright: pontos quentes explodem de luz
	cl *= 1.0 + 0.30 * clamp(energia - 1.0, 0.0, 1.0);

	// alpha emissivo mais opaco (plasma e luz, nao tinta)
	a_liq = liq * dentro * clamp(base_liq + energia * 0.72, 0.0, 1.0);
	// faixa quente atrás da frente: o líquido parece "cheio" de plasma
	float profundidade = clamp(df * 6.0, 0.0, 1.0);
	float calha = (1.0 - profundidade) * (0.65 + 0.35 * turb);
	cl = mix(cl, cor_branco * 1.25, calha * 0.55);
	a_liq = max(a_liq, liq * dentro * calha * 0.85);
	}
	// menisco: nucleo branco + halo largo sangrando pra fora (sempre
	// visivel, mesmo sem liquido atras da frente)
	float m_core = smoothstep(0.007, 0.0, abs(df)) * dentro;
	float m_halo = smoothstep(0.065, 0.0, abs(df)) * dentro;
	cl = mix(cl, cor_branco, m_core * 0.9);
	a_liq = max(a_liq, m_core * 0.95);
	a_liq = max(a_liq, m_halo * 0.50);
	// EXPLOSAO: liquido vai pro ar e o vidro estoura (repara no fim)
	float liq_ae = a_liq * (1.0 - smoothstep(0.0, 0.18, explosao));
	float vidro = 1.0 - smoothstep(0.0, 0.06, explosao)
		* (1.0 - smoothstep(0.80, 0.98, explosao));
	// vidro escuro do tanque vazio (legivel sem carga)
	float a1 = 0.28 * dentro * vidro;
	vec3 c = cl * liq_ae + cor_tanque * a1 * (1.0 - liq_ae);
	float a = liq_ae + a1 * (1.0 - liq_ae);
	if (a > 0.001) {
		c /= a;
	}
	// moldura por cima (preto keyado = transparente)
	c = orna.rgb * oa + c * (1.0 - oa);
	a = oa + a * (1.0 - oa);

	// tremida eletrica global enquanto carrega
	c *= 1.0 + 0.05 * sin(tempo * 41.0) * step(0.02, carga) * (1.0 - pronto * 0.5);

	// PRONTA: pulso de brilho neutro ate o tiro sair (RGB removido a pedido)
	c *= 1.0 + 0.24 * pronto * sin(tempo * 9.0);

	// ------------- RAIOS REALISTAS (pronta: L segurado no maximo) -------------
	// RELAMPOS nascendo do liquido e voando pro AR acima do icone:
	// trilho serrilhado de 4 trechos + 1 ramificacao curta, nucleo branco
	// quente com halo azulado, estroboscopio e RESTRIKE (novo raio a
	// cada ciclo de tempo, com semente nova -> caminho sempre diferente)
	if (pronto > 0.02) {
		float flick = 0.60 + 0.55
			* step(0.22, hash11(floor(tempo * 43.0) + 2.0));
		float alpha_r = 0.0;
		vec3 cor_r = vec3(0.0);
		// 3 raios (era 5) + ramificacao curta so quando o brilho vale
		for (int k = 0; k < 3; k++) {
			float fk = float(k);
			float s = floor(tempo * 6.5) * 3.13 + fk * 19.7;
			// nasce em algum ponto do liquido (a camara estah cheia)
			vec2 ini = vec2(0.10 + 0.80 * hash11(s + 1.0),
				0.60 + 0.10 * hash11(s + 2.0));
			// voa pro ar, com inclinacao aleatoria
			float incl = (hash11(s + 3.0) - 0.5) * 0.85;
			vec2 fim = vec2(clamp(0.5 + incl, 0.02, 0.98),
				0.03 + 0.30 * hash11(s + 4.0));
			vec2 dir = fim - ini;
			float comp = max(length(dir), 1e-4);
			vec2 nor = vec2(-dir.y, dir.x) / comp;
			float d = raio_zig(UV, ini, fim, s, 0.30);
			// ramificacao saindo do meio do trilho (so com o brilho alto)
			if (pronto > 0.55) {
				vec2 base = mix(ini, fim, 0.35 + 0.30 * hash11(s + 6.0));
				vec2 bdir = normalize(dir + nor * (hash11(s + 7.0) - 0.5) * 3.2);
				d = min(d, raio_zig_curto(UV, base, base + bdir * comp * 0.30,
					s + 91.0, 0.22));
			}
			float nuc = smoothstep(0.0062, 0.0, d);
			float halo = smoothstep(0.085, 0.004, d) * 0.85;
			vec3 cb = cor_branco * nuc
				+ mix(cor_branco, cor_azul, 0.72) * halo;
			cor_r = max(cor_r, cb);
			alpha_r = max(alpha_r, clamp(nuc + halo, 0.0, 1.0));
		}
		alpha_r *= pronto * flick;
		c = cor_r * alpha_r + c * (1.0 - alpha_r);
		a = alpha_r + a * (1.0 - alpha_r);
	}

	// ---------------- EXPLOSAO DO SUPER ----------------
	// o vidro estoura (clarao + trincas + onda de choque) e o liquido
	// vira particulas que voam pelo ar: cada celha tem direcao propria,
	// nasce do volume cheio e cai com gravidade, sumindo no fim.
	if (explosao > 0.001) {
		float ex = explosao;
		vec2 dd = (uva - vec2(0.5)) * vec2(1.0, 2.0);
		float rr = length(dd);
		float aa = atan(dd.y, dd.x);

		// clarao do estouro (instante zero)
		float flash = smoothstep(0.12, 0.0, ex) * dentro;
		c = mix(c, vec3(1.0), flash * 0.85);
		a = max(a, flash * 0.85);

		// onda de choque expandindo pra fora
		float anel_e = smoothstep(0.025, 0.0, abs(rr - ex * 1.15))
			* (1.0 - smoothstep(0.30, 0.65, ex));
		c = mix(c, vec3(1.0, 0.98, 0.9), anel_e * 0.8);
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

		// particulas: celhas com direcao propria, nascem do volume cheio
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
		vec2 origem = vec2(h4 * carga_exp - 0.5, (h5 - 0.5) * 0.34);
		vec2 pos = origem + rnd * vec2(2.0, 3.4) * dist * ex;
		pos.y += 0.55 * ex * ex; // cai no ar
		vec2 dp = (uva - vec2(0.5) - pos) * vec2(1.0, 2.0);
		float tam = (0.020 + 0.030 * fract(h1 * 91.7 + h2 * 13.3)) * (1.0 - ex * 0.55);
		float part = smoothstep(tam, tam * 0.35, length(dp));
		float vivas = step(fract(h2 * 57.1 + h3 * 31.9), 0.72); // so 72% viram particula
		part *= vivas * (1.0 - ex) * (1.0 - ex);
		vec3 cor_p = mix(mix(cor_baixa, cor_media, smoothstep(0.0, 0.55, carga_exp)),
			cor_branco, clamp(0.75 - ex, 0.0, 1.0));
		c = cor_p * part + c * (1.0 - part);
		a = part + a * (1.0 - part);
	}
	COLOR = vec4(c, a);
}
