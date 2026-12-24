class_name SceneCard
extends Control
## Lo stacco tra due scene del villaggio: lo schermo si fa buio, una riga dice quanto tempo è passato
## ("La mattina dopo") e la scena nuova comincia. Lo usa VillageScenes col campo "stacco" dei momenti.

const FADE := 0.45
## Quanto resta la scritta, come minimo.
const HOLD := 1.0

var _text := ""
var _dark := 0.0


func _init(text: String) -> void:
	_text = text


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Fa buio.
func close() -> void:
	await _fade(1.0)
	await get_tree().create_timer(HOLD).timeout


## Torna la luce, e lo stacco sparisce.
func open() -> void:
	await _fade(0.0)
	queue_free()


func _fade(to: float) -> void:
	var tween := create_tween()
	tween.tween_method(func(value: float) -> void:
		_dark = value
		queue_redraw(), _dark, to, FADE)
	await tween.finished


func _draw() -> void:
	var night := Palette.INCHIOSTRO_PROFONDO
	night.a = _dark
	draw_rect(get_rect(), night)
	var ink := Palette.AVENA
	ink.a = _dark
	UiFont.draw(self, Vector2(0, 184), _text, 20, ink, HORIZONTAL_ALIGNMENT_CENTER, 640)
