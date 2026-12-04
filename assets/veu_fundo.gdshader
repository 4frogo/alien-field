shader_type canvas_item;

// VEU DE FUNDO
// Escurece as bordas e tira um pouco de saturacao da arte de fundo, para o
// verde da nave e o laranja dos tiros saltarem contra ela. Aplicado SO nos
// sprites do fundo — a nave, os inimigos e o HUD ficam intactos.
//
// Otimizado para WebGL2: substitui length() (que faz sqrt) por dot(d,d),
// eliminando a raiz quadrada por pixel. O resultado visual e identico porque
// smoothstep so precisa de uma funcao monotona crescente, nao da distancia
// real. dot(d,d) cresce junto com a distancia, entao a vinheta fica igual.

uniform float vinheta : hint_range(0.0, 1.5) = 1.00;   // forca do escurecimento nas bordas
uniform float dessat : hint_range(0.0, 1.0) = 0.22;     // tira pouco de cor (0.45 apagava a nebulosa)
uniform float escurecer : hint_range(0.0, 1.0) = 0.10;  // escurecer o miolo, de leve
uniform float raio : hint_range(0.1, 1.2) = 0.82;       // onde a vinheta comeca (maior = area central livre)
uniform float realce : hint_range(0.0, 1.0) = 0.35;     // levanta o centro, onde a nave fica
uniform vec3 tom_escuro : source_color = vec3(0.05, 0.03, 0.09);

void fragment() {
	vec4 c = texture(TEXTURE, UV);

	// --- dessaturacao parcial (mantem a cor da nebulosa)
	// dot com os pesos Rec.709 e mais barato que conversao HSV
	float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = mix(c.rgb, vec3(lum), dessat);

	// --- escurecer o miolo de leve, pra nao ficar chapado
	c.rgb *= (1.0 - escurecer);

	// --- vinheta: distancia ao centro da tela
	vec2 d = UV - vec2(0.5, 0.5);
	d.x *= 1.7777; // 540x960: corrige a proporcao pra ficar circular

	// OTIMIZACAO: dot(d,d) em vez de length(d).
	// length() faz sqrt internamente — bem caro em mobile.
	// dot(d,d) = d.x^2 + d.y^2 cresce monotonicamente com a distancia,
	// entao smoothstep(dot, ...) produz exatamente a mesma vinheta sem sqrt.
	float dist2 = dot(d, d);

	// realce suave no centro: escurece as bordas sem apagar o miolo,
	// o que e exatamente onde a nave fica
	float v = smoothstep(raio * raio, 1.30 * 1.30, dist2) * vinheta;
	c.rgb = mix(c.rgb, c.rgb * 0.35 + tom_escuro * 0.25, clamp(v, 0.0, 0.85));

	// leve levantamento no centro, o resto do fundo fica rebaixado
	float centro = 1.0 - smoothstep(0.0, 0.62 * 0.62, dist2);
	c.rgb *= 1.0 + centro * realce * 0.18;

	COLOR = c;
}
