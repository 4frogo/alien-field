extends Control
# CONTADOR DE PONTOS — vitrine de vidro no MEIO do rodape, entre o icone
# do SUPER (esquerda, x 16..180) e o do ESCUDO (direita, x 360..524).
#
# O que ele faz:
#  - numero com separador de milhar (12.500) em horror.ttf
#  - a CONTAGEM ROLA ate o valor final (nao salta de 100 para 5000)
#  - POP a cada ganho: o numero da um pulo, pisca em dourado, e a vitrine
#    solta um halo verde
#
# O tamanho da fonte se ajusta sozinho: 6 digitos cabem na pílula, 8
# encolhem a fonte em vez de vazar para fora do painel.

const LARG := 164.0
const ALT := 164.0
# a pílula fica na MESMA faixa das outras duas: metade de baixo dos icones
# (y global 866..948)
const PILULA_Y := 78.0
const PILULA_H := 86.0
const MARGEM := 8.0

var _fonte: Font = null
var _valor := 0
var _mostrado := 0.0
var _pop := 0.0

var _sb_pilula := StyleBoxFlat.new()
var _sb_anel := StyleBoxFlat.new()

func _ready() -> void:
	if ResourceLoader.exists("res://assets/horror.ttf"):
		_fonte = load("res://assets/horror.ttf") as Font
	_sb_pilula.bg_color = Color(0.015, 0.05, 0.035, 0.74)
	_sb_pilula.set_corner_radius_all(16)
	_sb_pilula.set_border_width_all(1)
	_sb_pilula.border_color = Color(0.25, 1.0, 0.45, 0.30)
	_sb_anel.bg_color = Color(0, 0, 0, 0)
	_sb_anel.set_corner_radius_all(16)
	_sb_anel.set_border_width_all(2)
	_sb_anel.border_color = Color(0.45, 1.0, 0.6, 0.0)

func definir(v: int) -> void:
	if v == _valor:
		return
	_valor = v
	# pop: a escala e o brilho duram ~0,3 s
	_pop = 1.0

func _process(delta: float) -> void:
	if _pop > 0.0:
		_pop = maxf(0.0, _pop - delta * 3.4)
	# rolagem do numero: chega rapido no alvo e trava em cima
	if not is_equal_approx(_mostrado, float(_valor)):
		_mostrado = lerpf(_mostrado, float(_valor), clampf(delta * 13.0, 0.0, 1.0))
		if absf(_mostrado - float(_valor)) < 0.6:
			_mostrado = float(_valor)
	queue_redraw()

# 12.500 em vez de 12500: separa os grupos de 3 a partir da direita
func _formatar(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	var cont := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		cont += 1
		if cont % 3 == 0 and i > 0:
			out = "." + out
	return ("-" if n < 0 else "") + out

# encolhe a fonte ate o texto caber na pílula
func _tamanho_para_caber(txt: String) -> int:
	if _fonte == null:
		return 34
	var lim := LARG - MARGEM * 2.0 - 26.0
	var fs := 42
	while fs > 14:
		var w := _fonte.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if w <= lim:
			return fs
		fs -= 2
	return fs

func _draw() -> void:
	var r := Rect2(MARGEM, PILULA_Y, LARG - MARGEM * 2.0, PILULA_H)
	# halo verde atras do numero no momento do pop
	if _pop > 0.0:
		var halo := Color(0.35, 1.0, 0.55, 0.16 * _pop)
		draw_circle(Vector2(r.get_center().x, r.get_center().y + 14.0), 52.0, halo)
	# a pilula de vidro
	_sb_pilula.border_color = Color(0.25, 1.0, 0.45, 0.30 + 0.45 * _pop)
	draw_style_box(_sb_pilula, r)
	# fio de luz na borda de cima (vidro)
	draw_line(
		Vector2(r.position.x + 16.0, r.position.y + 1.0),
		Vector2(r.end.x - 16.0, r.position.y + 1.0),
		Color(0.6, 1.0, 0.7, 0.16 + 0.4 * _pop), 1.0, true)
	if _fonte == null:
		return

	# --- rotulo "PONTOS" com espacamento entre letras ---
	var cap := "PONTOS"
	var tam_cap := 15
	var esp := 3.0
	var w_total := 0.0
	for i in cap.length():
		w_total += _fonte.get_string_size(cap[i], HORIZONTAL_ALIGNMENT_LEFT, -1, tam_cap).x + esp
	w_total -= esp
	var x := r.get_center().x - w_total * 0.5
	var y_cap := r.position.y + 27.0
	for i in cap.length():
		var w := _fonte.get_string_size(cap[i], HORIZONTAL_ALIGNMENT_LEFT, -1, tam_cap).x
		draw_string(_fonte, Vector2(x, y_cap), cap[i], HORIZONTAL_ALIGNMENT_LEFT, -1, tam_cap,
			Color(0.45, 1.0, 0.62, 0.75))
		x += w + esp

	# --- numero ---
	var txt := _formatar(int(round(_mostrado)))
	var fs := _tamanho_para_caber(txt)
	var w_num := _fonte.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	# pop: 1.0 -> 1.30 -> 1.0 (senoide na curva do pop)
	var esc := 1.0 + 0.30 * sin(_pop * PI)
	var cor := Color(0.88, 1.0, 0.92).lerp(Color(1.0, 0.93, 0.55), _pop)
	var base := Vector2(r.get_center().x, r.end.y - 19.0)
	draw_set_transform(base, 0.0, Vector2(esc, esc))
	draw_string(_fonte, Vector2(-w_num * 0.5, 0.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, cor)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# --- anel que se expande no pop ---
	if _pop > 0.0:
		var cres := (1.0 - _pop) * 16.0
		_sb_anel.border_color = Color(0.5, 1.0, 0.65, 0.5 * _pop)
		draw_style_box(_sb_anel, r.grow(cres))
