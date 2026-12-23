class_name UiDraw
extends RefCounted
## Pezzi di interfaccia disegnati in comune da tutti i pannelli, perché abbiano lo stesso stile:
## cornice di corteccia con due cappellini agli angoli, targhetta di carta per il titolo,
## riga scelta con la barretta color miele, tasti disegnati come piccoli tasti veri.
## Solo colori della Palette, posizioni intere.


## Velo scuro su tutto lo schermo, sotto un pannello.
static func veil(ci: CanvasItem, alpha := 0.72) -> void:
	var c := Palette.INCHIOSTRO_PROFONDO
	c.a = alpha
	ci.draw_rect(Rect2(0, 0, 640, 360), c)


## Pannello con cornice di corteccia; se c'è un titolo, targhetta di carta in alto a sinistra.
static func panel(ci: CanvasItem, r: Rect2, title := "", cap_corners := true) -> void:
	var shadow := Palette.PRUGNA_NOTTE
	shadow.a = 0.8
	ci.draw_rect(Rect2(r.position + Vector2(4, 4), r.size), shadow)
	ci.draw_rect(r, Palette.CORTECCIA)
	ci.draw_rect(r.grow(-1), Palette.NOCCIOLA, false, 1.0)
	var inner := r.grow(-4)
	ci.draw_rect(inner, Palette.INCHIOSTRO)
	ci.draw_rect(inner, Palette.PRUGNA_NOTTE, false, 1.0)
	# venature della corteccia
	for x in range(int(r.position.x) + 7, int(r.end.x) - 6, 11):
		ci.draw_rect(Rect2(x, r.position.y + 1, 3, 1), Palette.HUMUS)
		ci.draw_rect(Rect2(x + 5, r.end.y - 2, 3, 1), Palette.HUMUS)
	# muschio lungo il bordo in basso
	for x in range(int(inner.position.x) + 2, int(inner.end.x) - 2, 7):
		ci.draw_rect(Rect2(x, inner.end.y - 2, 2 + x % 3, 1), Palette.MUSCHIO_SCURO)
	if cap_corners:
		_cap(ci, r.position + Vector2(-3, -6), Palette.ROSA_CANINA)
		_cap(ci, Vector2(r.end.x - 9, r.position.y - 6), Palette.MIELE_SCURO)
	if title != "":
		title_tab(ci, Vector2(r.position.x + 18, r.position.y - 9), title)


## Targhetta di carta con il titolo (font dei titoli).
static func title_tab(ci: CanvasItem, pos: Vector2, title: String) -> void:
	var font := UiFont.title()
	var w := UiFont.width(title, 20) + 20
	var r := Rect2(pos, Vector2(w, 20))
	ci.draw_rect(Rect2(r.position + Vector2(2, 2), r.size), Palette.PRUGNA_NOTTE)
	ci.draw_rect(r, Palette.BIGLIETTO)
	ci.draw_rect(Rect2(r.position.x, r.end.y - 3, r.size.x, 3), Palette.CORTECCIA_CHIARA)
	ci.draw_rect(r, Palette.CORTECCIA, false, 1.0)
	UiFont.draw(ci, Vector2(r.position.x + 10, r.position.y + 16), title, 20, Palette.HUMUS)


## Riga scelta in un elenco: fondo più chiaro, barretta miele e freccina.
static func selection(ci: CanvasItem, r: Rect2, time := 0.0) -> void:
	ci.draw_rect(r, Palette.PRUGNA)
	ci.draw_rect(Rect2(r.position.x, r.position.y, 3, r.size.y), Palette.MIELE)
	var nudge := roundf(sin(time * 6.0))
	var tip := Vector2(r.position.x - 4 + nudge, r.position.y + r.size.y / 2.0)
	ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(-5, -4), tip + Vector2(-5, 4), tip]), Palette.MIELE)


## Separatore verticale a puntini.
static func divider(ci: CanvasItem, x: float, y0: float, y1: float) -> void:
	for y in range(int(y0), int(y1), 4):
		ci.draw_rect(Rect2(x, y, 1, 2), Palette.PRUGNA_CHIARA)


## Suggerimenti dei comandi in fondo: [["Invio", "compra"], ["Esc", "esci"]], con i tasti disegnati.
## Tasti freccia nei suggerimenti: i font non hanno le frecce, si disegnano.
const ARROW_KEYS := {"↑/↓": [Vector2i.UP, Vector2i.DOWN], "←/→": [Vector2i.LEFT, Vector2i.RIGHT],
		"frecce": [Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN, Vector2i.RIGHT]}


## Triangolino pieno che punta in una direzione, centrato in `at`.
static func arrow(ci: CanvasItem, at: Vector2, dir: Vector2i, color: Color, r := 3.0) -> void:
	var d := Vector2(dir)
	var side := Vector2(-d.y, d.x)
	ci.draw_colored_polygon(PackedVector2Array([at + d * r, at - d * r + side * r, at - d * r - side * r]), color)


## Il segno sopra chi parla in una scena: una freccina che dondola, col bordo scuro perché si legga
## anche sulla neve, e l'espressione della battuta. `head` = sopra la testa di chi parla.
static func speaker_mark(ci: CanvasItem, head: Vector2, expr: String, time: float, line_time: float) -> void:
	if head == Vector2.INF:
		return
	var tip := (head + Vector2(0, -4 + roundf(sin(time * 5.0)))).round()
	ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(-5, -5), tip + Vector2(5, -5), tip + Vector2(0, 2)]), Palette.PRUGNA_NOTTE)
	ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(-3, -4), tip + Vector2(3, -4), tip]), Palette.PANNA)
	if expr != "normale":
		expression_mark(ci, head + Vector2(9, -12), expr, time, line_time)


## Segno di spunta (dungeon completato).
static func check(ci: CanvasItem, at: Vector2, color: Color) -> void:
	ci.draw_polyline(PackedVector2Array([at + Vector2(0, -3), at + Vector2(3, 0), at + Vector2(9, -7)]), color, 2.0)


## Stellina a quattro punte (abilità usabile anche in esplorazione).
static func sparkle(ci: CanvasItem, at: Vector2, color: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -4), at + Vector2(1, -1), at + Vector2(4, 0), at + Vector2(1, 1),
			at + Vector2(0, 4), at + Vector2(-1, 1), at + Vector2(-4, 0), at + Vector2(-1, -1)]), color)


static func hints(ci: CanvasItem, pos: Vector2, pairs: Array, size := 11) -> void:
	var font := UiFont.text()
	var x := pos.x
	var pad: bool = Options.using_pad
	for pair in pairs:
		var key: String = PadBindings.hint_name(pair[0]) if pad else String(pair[0])
		if key == "":
			# solo la parola: il passo dopo dentro un menu ("poi Oggetti")
			UiFont.draw(ci, Vector2(x, pos.y + 1), String(pair[1]), size, Palette.TOPINA)
			x += UiFont.width(String(pair[1]), size) + 12
			continue
		var arrows: Array = ARROW_KEYS.get(key, [])
		var kw := 2.0 + arrows.size() * 10.0 if not arrows.is_empty() else UiFont.width(key, size) + 8
		var kr := Rect2(x, pos.y - size, kw, size + 4)
		ci.draw_rect(Rect2(kr.position + Vector2(0, 1), kr.size), Palette.PRUGNA_NOTTE)
		ci.draw_rect(kr, Palette.PRUGNA_CHIARA)
		ci.draw_rect(Rect2(kr.position, Vector2(kr.size.x, 1)), Palette.TOPINA)
		if arrows.is_empty():
			UiFont.draw(ci, Vector2(x + 4, pos.y + 1), key, size, Palette.AVENA)
		else:
			for k in arrows.size():
				arrow(ci, kr.position + Vector2(6 + k * 10, kr.size.y / 2.0), arrows[k], Palette.AVENA)
		x += kw + 4
		UiFont.draw(ci, Vector2(x, pos.y + 1), String(pair[1]), size, Palette.TOPINA)
		x += UiFont.width(String(pair[1]), size) + 12


## Foglio di carta (bigliettini, lettere della bacheca): carta con l'angolo piegato.
static func paper(ci: CanvasItem, r: Rect2, color := Palette.BIGLIETTO) -> void:
	ci.draw_rect(Rect2(r.position + Vector2(2, 2), r.size), Palette.PRUGNA_NOTTE)
	ci.draw_rect(r, color)
	ci.draw_rect(Rect2(r.position.x, r.end.y - 2, r.size.x, 2), Palette.CORTECCIA_CHIARA)
	var fold := PackedVector2Array([Vector2(r.end.x - 7, r.position.y), r.end - Vector2(0, r.size.y - 7), Vector2(r.end.x - 7, r.position.y + 7)])
	ci.draw_colored_polygon(fold, Palette.CORTECCIA_CHIARA)
	ci.draw_rect(Rect2(r.end.x - 7, r.position.y, 7, 1), Palette.INCHIOSTRO)


## Una puntina colorata.
static func pin(ci: CanvasItem, at: Vector2, color: Color) -> void:
	ci.draw_rect(Rect2(at + Vector2(-2, -2), Vector2(5, 5)), Palette.PRUGNA_NOTTE)
	ci.draw_rect(Rect2(at + Vector2(-2, -3), Vector2(4, 4)), color)
	ci.draw_rect(Rect2(at + Vector2(-1, -2), Vector2(1, 1)), Palette.PANNA)


## Timbro tondo con una parola (FATTA!, IN CORSO, NUOVA).
static func stamp(ci: CanvasItem, center: Vector2, word: String, color: Color) -> void:
	var font := UiFont.title()
	var w := UiFont.width(word, 16) + 14
	var r := Rect2(center - Vector2(w / 2.0, 10), Vector2(w, 20))
	ci.draw_rect(r, color, false, 2.0)
	ci.draw_rect(r.grow(-3), color, false, 1.0)
	UiFont.draw(ci, Vector2(r.position.x + 7, r.position.y + 15), word, 16, color)


## Barra con bordo (PV, linfa, esperienza).
static func bar(ci: CanvasItem, r: Rect2, ratio: float, color: Color) -> void:
	ci.draw_rect(r.grow(1), Palette.PRUGNA_NOTTE)
	ci.draw_rect(r, Palette.PRUGNA)
	ci.draw_rect(Rect2(r.position, Vector2(roundf(r.size.x * clampf(ratio, 0.0, 1.0)), r.size.y)), color)
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color(1, 1, 1, 0.12))


## Cappellino di fungo all'angolo della cornice.
static func _cap(ci: CanvasItem, at: Vector2, color: Color) -> void:
	ci.draw_rect(Rect2(at + Vector2(1, 0), Vector2(10, 1)), Palette.PRUGNA_NOTTE)
	ci.draw_rect(Rect2(at + Vector2(0, 1), Vector2(12, 4)), Palette.PRUGNA_NOTTE)
	ci.draw_rect(Rect2(at + Vector2(2, 1), Vector2(8, 1)), color)
	ci.draw_rect(Rect2(at + Vector2(1, 2), Vector2(10, 2)), color)
	ci.draw_rect(Rect2(at + Vector2(3, 2), Vector2(2, 1)), Palette.PANNA)
	ci.draw_rect(Rect2(at + Vector2(7, 3), Vector2(1, 1)), Palette.PANNA)
	ci.draw_rect(Rect2(at + Vector2(4, 5), Vector2(4, 4)), Palette.AVENA)
	ci.draw_rect(Rect2(at + Vector2(7, 5), Vector2(1, 4)), Palette.CORTECCIA_CHIARA)


## Il segno di un'espressione (dialoghi): scintille (felice), segno della rabbia (arrabbiato),
## goccia di sudore (preoccupato), punto esclamativo (sorpreso). `at` è il centro del segno;
## `line_time` = secondi dall'inizio della battuta (il segno salta fuori).
static func expression_mark(ci: CanvasItem, at: Vector2, expr: String, time: float, line_time: float) -> void:
	var pop := clampf(line_time * 5.0, 0.0, 1.0)
	match expr:
		"felice":
			UiDraw.sparkle(ci, at + Vector2(0, -2), Palette.LUCCIOLA if sin(time * 6.0) > 0 else Palette.PANNA)
			UiDraw.sparkle(ci, at + Vector2(-10, 8), Palette.PANNA if sin(time * 6.0) > 0 else Palette.LUCCIOLA)
		"arrabbiato":
			# il segno della rabbia: quattro angoli rossi su un tondo scuro, che pulsano
			var r := 5.0 + pop * 2.0 + absf(sin(time * 8.0))
			ci.draw_circle(at, r + 3.0, Palette.PRUGNA_NOTTE)
			for d in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				var c: Vector2 = at + d * 2.0
				var arm := r - 2.0
				ci.draw_rect(Rect2(Vector2(minf(c.x, c.x + d.x * arm), c.y - 1), Vector2(arm, 2)), Palette.CORALLO)
				ci.draw_rect(Rect2(Vector2(c.x - 1, minf(c.y, c.y + d.y * arm)), Vector2(2, arm)), Palette.CORALLO)
		"preoccupato":
			# una goccia di sudore che scivola
			var y := fmod(line_time * 6.0, 10.0)
			var drop := at + Vector2(-2, y - 4)
			ci.draw_colored_polygon(PackedVector2Array([drop + Vector2(0, -4), drop + Vector2(3, 1), drop + Vector2(0, 4), drop + Vector2(-3, 1)]), Palette.RUGIADA)
			ci.draw_rect(Rect2(drop + Vector2(-1, -1), Vector2(1, 2)), Palette.PANNA)
		"sorpreso":
			# un punto esclamativo che salta fuori
			var top := at + Vector2(0, -6 + (1.0 - pop) * 6.0)
			ci.draw_rect(Rect2(top + Vector2(-2, 0), Vector2(4, 9)), Palette.MIELE)
			ci.draw_rect(Rect2(top + Vector2(-2, 11), Vector2(4, 3)), Palette.MIELE)
