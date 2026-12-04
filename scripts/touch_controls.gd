extends Node2D
# Controles touch invisiveis: esquerda arrasta = direcional, direita segura = tiro

var player: Node2D = null
var main_ref: Node = null
var move_id := -1
var move_anchor := Vector2.ZERO
var fire_ids := {}

# O botao de PAUSE fica no canto superior direito (main.gd: 348..528 x 12..80).
# Tocar nele tambem caia na zona de tiro e disparava a arma.
const RETANGULO_PAUSE := Rect2(348.0, 12.0, 180.0, 68.0)

func _input(event: InputEvent) -> void:
	if not visible or player == null:
		return
	if event is InputEventScreenTouch:
		# viewport -> coordenadas do jogo
		var p: Vector2 = make_canvas_position_local(event.position)
		if event.pressed:
			# ignora o botao de pause: ele e um Control do HUD e trata o
			# toque na fase de GUI, mas _input roda ANTES dela.
			if RETANGULO_PAUSE.has_point(p):
				return
			# pause agora so pelo botao de pause (pause.png)
			if p.x < 270.0 and move_id < 0:
				move_id = event.index
				move_anchor = p
				player.set("analog", Vector2.ZERO)
			elif p.x >= 270.0:
				fire_ids[event.index] = true
				player.set("fogo_touch", true)
		else:
			if event.index == move_id:
				move_id = -1
				player.set("analog", Vector2.ZERO)
			if fire_ids.has(event.index):
				fire_ids.erase(event.index)
				if fire_ids.is_empty():
					player.set("fogo_touch", false)
	elif event is InputEventScreenDrag:
		if event.index == move_id:
			var p: Vector2 = make_canvas_position_local(event.position)
			player.set("analog", ((p - move_anchor) / 70.0).limit_length(1.0))
