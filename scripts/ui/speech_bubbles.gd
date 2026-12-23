class_name SpeechBubbles
extends Node2D
## Fumetti sopra la testa: un eroe (o Gambasecca) dice una battuta breve mentre si gioca, senza
## fermare niente. Un pezzetto di carta coi margini strappati e una codina che punta a chi parla; il testo si scrive lettera per lettera e il fumetto sparisce da solo.
## Si mette in un CanvasLayer: la posizione sullo schermo si ricava ogni volta da quella nel mondo.

const WIDTH := 176.0
const SIZE := 13
const LINE_HEIGHT := 15.0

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
		var h := 14.0 + lines.size() * LINE_HEIGHT
		var r := Rect2(roundf(head.x - w / 2.0 - 11.0), roundf(head.y - h - 10.0), roundf(w + 23.0), h)
		if avoid.has_area() and r.intersects(avoid.grow(4)):
			r.position.x = avoid.position.x - r.size.x - 6.0 if head.x < avoid.get_center().x else avoid.end.x + 6.0
		# dentro lo schermo
		r.position.x = clampf(r.position.x, 4.0, 636.0 - r.size.x)
		r.position.y = maxf(r.position.y, 4.0)
		var fade := clampf((float(b["life"]) - float(b["t"])) / 0.3, 0.0, 1.0)
		var tint := Color(1, 1, 1, fade)
		UiDraw.patch(self, "fumetto", r, 2, tint)
		# la codina verso chi parla, a gradini come il resto del disegno
		var tip_x := roundf(clampf(head.x, r.position.x + 16.0, r.end.x - 16.0))
		var foot := r.end.y - 6.0
		for k in 4:
			var half := 6.0 - k * 2.0
			draw_rect(Rect2(tip_x - half - 2, foot + k * 2, half * 2 + 4, 2 if k else 4), Color(Palette.CORTECCIA, fade))
			if half > 0.0:
				draw_rect(Rect2(tip_x - half, foot + k * 2 - 2, half * 2, 4), Color(Palette.BIGLIETTO, fade))
		draw_rect(Rect2(tip_x - 2, foot + 8, 4, 2), Color(Palette.PRUGNA_NOTTE, fade))
		var ink := Color(Palette.HUMUS, fade)
		var left := typed
		for i in lines.size():
			var line: String = lines[i]
			var part := line.left(maxi(0, left))
			left -= line.length() + 1
			# il testo è già tradotto: si disegna così com'è
			UiFont.draw(self, Vector2(r.position.x + 12, r.position.y + 17 + i * LINE_HEIGHT), part, SIZE, ink)
