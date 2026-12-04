shader_type canvas_item;

// AVISO DE CHEFAO: crista vermelha so nas bordas da tela.
// Nada no centro, entao o jogo continua legivel durante o aviso.
// Uma "varredura" de luz desce pelas bordas a cada ciclo.
//
// Otimizado para WebGL2:
// - pow(x, 1.8) -> x*sqrt(x)*sqrt(x) (elimina exp/log)
// - pow(x, 2.2) -> x*x*sqrt(x)
// - freq. onda varredura: 22 -> 16

uniform vec4 cor : source_color = vec4(1.0, 0.10, 0.06, 1.0);
uniform float largura = 0.34;
uniform float pulso = 0.0;
uniform float varredura = 0.0;
uniform float tempo = 0.0;

void fragment() {
	vec2 uv = UV;
	float ar = 1.7777;

	float dx = min(uv.x, 1.0 - uv.x) * ar;
	float dy = min(uv.y, 1.0 - uv.y);
	float d = min(dx, dy);

	// smoothstep + pow aproximado para a borda
	float s1 = 1.0 - smoothstep(0.0, largura, d);
	// OTIMIZADO: pow(x, 1.8) = x * x * sqrt(x)
	float base = s1 * s1 * sqrt(s1);

	// vinheta escura na borda
	float s2 = 1.0 - smoothstep(0.0, largura * 0.45, d);
	// OTIMIZADO: pow(x, 2.2) = x * x * sqrt(x)
	float beirada = s2 * s2 * sqrt(s2);

	// onda de varredura descendo pela tela
	// OTIMIZADO: freq. 22 -> 16
	float onda = sin((uv.y - varredura) * 16.0 - tempo * 3.0) * 0.5 + 0.5;
	float varre = base * onda * 0.55;

	float tremer = 0.78 + 0.22 * sin(tempo * 9.0 + uv.y * 6.0);

	float a = clamp(base * 0.26 + varre * 0.30 + beirada * 0.22, 0.0, 1.0);
	a *= pulso * tremer;

	COLOR = vec4(cor.rgb, a * cor.a);
}
