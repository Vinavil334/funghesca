class_name SpeechBubbles
extends Node2D
## Fumetti sopra la testa: un eroe (o Gambasecca) dice una battuta breve mentre si gioca, senza
## fermare niente. Carta come i biglietti della bacheca, bordo di corteccia, una codina che punta a
## chi parla; il testo si scrive lettera per lettera e il fumetto sparisce da solo.
## Si mette in un CanvasLayer: la posizione sullo schermo si ricava ogni volta da quella nel mondo.

const WIDTH := 150.0
const SIZE := 11

## [{"follow": Node2D o null, "at": Vector2 (mondo), "text", "t", "life"}]
var bubbles: Array[Dictionary] = []
## Vero quando non si deve disegnare (dialoghi, pannelli aperti).
var muted := false
## Un riquadro dello schermo da non coprire (la targhetta delle azioni): i fumetti si spostano di lato.
var avoid := Rect2()


## Fa dire `text` a chi sta in `follow` (un nodo nel mondo, ci resta sopra se si muove), o sopra
## il punto `at` del mondo. Un fumetto nuovo sopra lo stesso nodo prende il posto del vecchio.
func say(text: String, follow: Node2D = null, at := Vector2.ZERO) -> void:
	var shown := Lang.t(text)
	bubbles = bubbles.filter(func(b: Dictionary) -> bool: return b["follow"] == null or b["follow"] != follow)
	bubbles.append({"follow": follow, "at": at, "text": shown, "t": 0.0, "life": life_of(shown)})
	if bubbles.size() > 2:
		bubbles.pop_front()


## Per quanti secondi resta un fumetto con questo testo: il tempo di leggerlo.
static func life_of(text: String) -> float:
	return 2.2 + text.length() * 0.045


func clear() -> void:
	bubbles.clear()


func _process(delta: float) -> void:
	for b in bubbles:
		b["t"] += delta
	bubbles = bubbles.filter(func(b: Dictionary) -> bool: return b["t"] < b["life"] and (b["follow"] == null or is_instance_valid(b["follow"])))
	queue_redraw()


func _draw() -> void:
	if muted:
		return
	var view := get_viewport().get_canvas_transform()
	for b in bubbles:
		var world: Vector2 = (b["follow"] as Node2D).global_position if b["follow"] != null else b["at"]
		var head := (view * (world + Vector2(0, -14))).round()
		var text: String = b["text"]
		var typed := mini(text.length(), int(float(b["t"]) * 70.0))
		var lines := UiFont.wrap_lines(text, WIDTH, SIZE)
		var w := 0.0
		for line in lines:
			w = maxf(w, UiFont.width(line, SIZE))
		var h := 8.0 + lines.size() * 13.0
		var r := Rect2(roundf(head.x - w / 2.0 - 7.0), roundf(head.y - h - 9.0), roundf(w + 14.0), h)
		if avoid.has_area() and r.intersects(avoid.grow(4)):
			r.position.x = avoid.position.x - r.size.x - 6.0 if head.x < avoid.get_center().x else avoid.end.x + 6.0
		# dentro lo schermo
		r.position.x = clampf(r.position.x, 4.0, 636.0 - r.size.x)
		r.position.y = maxf(r.position.y, 4.0)
		var fade := clampf((float(b["life"]) - float(b["t"])) / 0.3, 0.0, 1.0)
		modulate.a = 1.0
		var paper := Palette.BIGLIETTO
		paper.a = fade
		var edge := Palette.CORTECCIA
		edge.a = fade
		var shadow := Palette.PRUGNA_NOTTE
		shadow.a = 0.7 * fade
		draw_rect(Rect2(r.position + Vector2(2, 2), r.size), shadow)
		draw_rect(r, paper)
		draw_rect(r, edge, false, 1.0)
		# la codina verso chi parla
		var tip_x := clampf(head.x, r.position.x + 6.0, r.end.x - 6.0)
		var tail := PackedVector2Array([Vector2(tip_x - 4, r.end.y - 1), Vector2(tip_x + 4, r.end.y - 1), Vector2(tip_x, r.end.y + 6)])
		draw_colored_polygon(tail, paper)
		draw_line(Vector2(tip_x - 4, r.end.y), Vector2(tip_x, r.end.y + 6), edge, 1.0)
		draw_line(Vector2(tip_x + 4, r.end.y), Vector2(tip_x, r.end.y + 6), edge, 1.0)
		var ink := Palette.HUMUS
		ink.a = fade
		var left := typed
		for i in lines.size():
			var line: String = lines[i]
			var part := line.left(maxi(0, left))
			left -= line.length() + 1
			# il testo è già tradotto: si disegna così com'è
			UiFont.draw(self, Vector2(r.position.x + 7, r.position.y + 13 + i * 13), part, SIZE, ink)
