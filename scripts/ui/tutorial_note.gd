class_name TutorialNote
extends Node2D
## Il bigliettino del primo piano guidato: un foglietto di carta appuntato in basso con i tasti di
## quello che Porcino sta spiegando. Sale dal bordo, resta un po' e se ne va da solo (o quando
## arriva il passo dopo). Le parole le dice Porcino nel fumetto: qui ci sono solo i tasti.

const SIZE := 10
const LIFE := 9.0

## [[tasto, cosa fa]]: tasto "" = solo la parola (un passo dentro un menu, "poi Oggetti").
var pairs: Array = []
var muted := false
var _t := 0.0
var _life := 0.0


## Mostra i tasti del passo (`tasti` di tutorial.json): "@azione" diventa il tasto dei comandi.
func show_keys(keys: Array) -> void:
	pairs.clear()
	for pair in keys:
		var key := String(pair[0])
		if key.begins_with("@"):
			key = Options.key(key.substr(1))
		elif Options.using_pad:
			key = PadBindings.hint_name(key)
		pairs.append([key, String(pair[1])])
	_t = 0.0
	_life = LIFE if not pairs.is_empty() else 0.0


func hide_note() -> void:
	_life = minf(_life, _t + 0.3)


func _process(delta: float) -> void:
	if _t < _life:
		_t += delta
		queue_redraw()


func _draw() -> void:
	if muted or _t >= _life or pairs.is_empty():
		return
	var w := 16.0
	for pair in pairs:
		w += _pair_width(pair)
	var appear := clampf(_t / 0.25, 0.0, 1.0)
	var leave := clampf((_life - _t) / 0.3, 0.0, 1.0)
	var slide := roundf((1.0 - appear * leave) * 12.0)
	modulate.a = appear * leave
	# tra il riquadro della squadra (a sinistra) e il menu delle mosse (a destra), sopra gli avvisi
	var r := Rect2(roundf(clampf(283 - w / 2.0, 164, 404 - w)), 290 + slide, roundf(w), 24)
	UiDraw.paper(self, r)
	# la spina che tiene il foglietto
	draw_rect(Rect2(r.position.x + 5, r.position.y - 2, 3, 3), Palette.CORTECCIA)
	draw_rect(Rect2(r.position.x + 6, r.position.y - 1, 1, 1), Palette.CORTECCIA_CHIARA)
	var x := r.position.x + 10
	var base := r.position.y + 16
	for pair in pairs:
		x = _draw_pair(pair, x, base)


func _pair_width(pair: Array) -> float:
	var key := String(pair[0])
	var w := UiFont.width(Lang.t(String(pair[1])), SIZE) + 10
	if key == "":
		return w
	var arrows := _arrows(key)
	return w + (2.0 + arrows.size() * 10.0 if not arrows.is_empty() else UiFont.width(key, SIZE) + 8) + 4


## Un tasto disegnato come quelli dei suggerimenti, ma sulla carta, e la parola in inchiostro.
func _draw_pair(pair: Array, x: float, base: float) -> float:
	var key := String(pair[0])
	if key != "":
		var arrows := _arrows(key)
		var kw := 2.0 + arrows.size() * 10.0 if not arrows.is_empty() else UiFont.width(key, SIZE) + 8
		var kr := Rect2(x, base - SIZE, kw, SIZE + 4)
		draw_rect(Rect2(kr.position + Vector2(0, 1), kr.size), Palette.PRUGNA_NOTTE)
		draw_rect(kr, Palette.PRUGNA_CHIARA)
		draw_rect(Rect2(kr.position, Vector2(kr.size.x, 1)), Palette.TOPINA)
		if arrows.is_empty():
			UiFont.draw(self, Vector2(x + 4, base + 1), key, SIZE, Palette.AVENA)
		else:
			for k in arrows.size():
				UiDraw.arrow(self, kr.position + Vector2(6 + k * 10, kr.size.y / 2.0), arrows[k], Palette.AVENA)
		x += kw + 4
	UiFont.draw(self, Vector2(x, base + 1), String(pair[1]), SIZE, Palette.HUMUS)
	return x + UiFont.width(Lang.t(String(pair[1])), SIZE) + 10


func _arrows(key: String) -> Array:
	return UiDraw.ARROW_KEYS.get(key, [])
