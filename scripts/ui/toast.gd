class_name Toast
extends Label
## Messaggio breve in basso al centro che svanisce da solo ("Hai raccolto: ..."). Se ne arriva un
## altro prima che si sia potuto leggere, aspetta il suo turno. È scritto su una striscia di corteccia
## larga quanto le parole.

## Per quanto un messaggio non si può sostituire (secondi).
const HOLD := 0.9

var _tween: Tween
var _strip := Node2D.new()
var _waiting: Array[String] = []
var _shown_at := -1000.0


func _ready() -> void:
	add_theme_color_override("font_color", Palette.AVENA)
	add_theme_constant_override("line_spacing", 0)
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# traduce Lang: l'etichetta da sola, tornando dall'inglese all'italiano, resterebbe in inglese
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	# i messaggi lunghi vanno a capo e crescono verso l'alto, senza uscire dallo schermo
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	modulate.a = 0.0
	_strip.show_behind_parent = true
	_strip.draw.connect(_draw_strip)
	add_child(_strip)
	resized.connect(_strip.queue_redraw)


## La striscia dietro le parole, larga quanto la riga più lunga.
func _draw_strip() -> void:
	var font := get_theme_font("font")
	var lines := get_line_count()
	var wide := 0.0
	for line in UiFont.wrap_lines(text, size.x, 13):
		wide = maxf(wide, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size("font_size")).x)
	var h := lines * get_line_height() + 12.0
	UiDraw.patch(_strip, "nastro", Rect2(roundf((size.x - wide) / 2.0) - 18, -6, roundf(wide) + 36, h))


func show_message(text_to_show: String) -> void:
	if modulate.a > 0.0 and _now() - _shown_at < HOLD:
		if Lang.t(text_to_show) != text and text_to_show not in _waiting:
			_waiting.append(text_to_show)
		return
	_waiting.erase(text_to_show)
	_show(text_to_show)


func _process(_delta: float) -> void:
	if not _waiting.is_empty() and _now() - _shown_at >= HOLD + text.length() * 0.01:
		_show(_waiting.pop_front())


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _show(text_to_show: String) -> void:
	var chosen: Array = UiFont.pick(13)  # con Testo grande cambia font
	add_theme_font_override("font", chosen[0])
	add_theme_font_size_override("font_size", chosen[1])
	text = Lang.t(text_to_show)
	_strip.queue_redraw()
	_shown_at = _now()
	if _tween:
		_tween.kill()
	modulate.a = 1.0
	_tween = create_tween()
	_tween.tween_interval(maxf(1.6, text.length() * 0.045))
	_tween.tween_property(self, "modulate:a", 0.0, 0.5)
