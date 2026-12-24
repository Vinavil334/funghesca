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


## Il nome a schermo di un tasto di tutorial.json: "@azione" diventa il tasto dei comandi, e col
## controller i tasti fissi diventano pulsanti.
static func key_label(key: String) -> String:
	if key.begins_with("@"):
		return Options.key(key.substr(1))
	return PadBindings.hint_name(key) if Options.using_pad else key


## Mostra i tasti del passo (`tasti` di tutorial.json).
func show_keys(keys: Array) -> void:
	pairs.clear()
	for pair in keys:
		pairs.append([key_label(String(pair[0])), String(pair[1])])
	_t = 0.0
	_life = LIFE if not pairs.is_empty() else 0.0


func _process(delta: float) -> void:
	if _t < _life:
		_t += delta
		queue_redraw()


func _draw() -> void:
	if muted or _t >= _life or pairs.is_empty():
		return
	var w := 20.0
	for pair in pairs:
		w += _pair_width(pair)
	var appear := clampf(_t / 0.25, 0.0, 1.0)
	var leave := clampf((_life - _t) / 0.3, 0.0, 1.0)
	var slide := roundf((1.0 - appear * leave) * 12.0)
	modulate.a = appear * leave
	# tra il riquadro della squadra (a sinistra) e il menu delle mosse (a destra), sopra gli avvisi
	var r := Rect2(roundf(clampf(283 - w / 2.0, 164, 404 - w)), 290 + slide, roundf(w), 24)
	UiDraw.paper(self, r)
	UiDraw.pin(self, Vector2(r.position.x + 7, r.position.y + 1), Palette.MIELE_SCURO)
	var x := r.position.x + 14
	var base := r.position.y + 16
	for pair in pairs:
		x = _draw_pair(pair, x, base)


func _pair_width(pair: Array) -> float:
	var key := String(pair[0])
	var w := UiFont.width(Lang.t(String(pair[1])), SIZE) + 10
	if key == "":
		return w
	return w + UiDraw.key_width(key, SIZE) + 4


## Un tasto come quelli dei suggerimenti e la parola in inchiostro.
func _draw_pair(pair: Array, x: float, base: float) -> float:
	var key := String(pair[0])
	if key != "":
		x += UiDraw.key_cap(self, Vector2(x, base), key, SIZE) + 4
	UiFont.draw(self, Vector2(x, base + 1), String(pair[1]), SIZE, Palette.HUMUS)
	return x + UiFont.width(Lang.t(String(pair[1])), SIZE) + 10
