class_name CreditsPanel
extends Control
## I crediti, dal titolo: chi ha fatto musica, suoni e font del gioco, con la licenza (SoundBank.credits).
## Su/giù scorre, Esc o Invio chiude.

const LINE := 34.0
const VISIBLE_ROWS := 6

var _first := 0


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)


func open() -> void:
	_first = 0
	visible = true
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	get_viewport().set_input_as_handled()
	Sound.menu(event)
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
		visible = false
	elif event.is_action_pressed("ui_down"):
		_first = mini(_first + 1, maxi(0, SoundBank.credits().size() - VISIBLE_ROWS))
	elif event.is_action_pressed("ui_up"):
		_first = maxi(0, _first - 1)
	queue_redraw()


func _draw() -> void:
	UiDraw.veil(self)
	var r := Rect2(90, 30, 460, 290)
	UiDraw.panel(self, r, "Crediti")
	UiFont.draw(self, r.position + Vector2(24, 40), "Musica, suoni e font di altri autori. Grazie!", 13, Palette.LILLA_GRIGIO)
	var rows := SoundBank.credits()
	for i in mini(VISIBLE_ROWS, rows.size() - _first):
		var row: Dictionary = rows[_first + i]
		var y := r.position.y + 62 + i * LINE
		UiFont.draw(self, Vector2(r.position.x + 24, y), "%s, %s" % [row["titolo"], row["autore"]], 13, Palette.AVENA)
		UiFont.draw(self, Vector2(r.position.x + 24, y + 14), "%s · %s" % [row["licenza"], row["pagina"]], 11, Palette.TOPINA)
	UiDraw.hints(self, Vector2(r.position.x + 20, r.end.y - 8), [["↑/↓", "scorri"], ["Esc", "indietro"]], 10)
