class_name Toast
extends Label
## Messaggio breve in basso al centro che svanisce da solo ("Hai raccolto: ...").

var _tween: Tween


func _ready() -> void:
	add_theme_color_override("font_color", Palette.AVENA)
	add_theme_color_override("font_outline_color", Palette.PRUGNA_NOTTE)
	add_theme_constant_override("outline_size", 4)
	add_theme_font_size_override("font_size", 14)
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# i messaggi lunghi vanno a capo e crescono verso l'alto, senza uscire dallo schermo
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	modulate.a = 0.0


func show_message(text_to_show: String) -> void:
	text = text_to_show
	if _tween:
		_tween.kill()
	modulate.a = 1.0
	_tween = create_tween()
	_tween.tween_interval(1.6)
	_tween.tween_property(self, "modulate:a", 0.0, 0.5)
