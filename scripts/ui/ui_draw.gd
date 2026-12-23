class_name UiDraw
extends RefCounted
## Pezzi di interfaccia disegnati in comune da tutti i pannelli, perché abbiano lo stesso stile:
## tutto è fatto con le cose del bosco (rami, carta strappata, tavolette di legno, tasselli), in
## pixel art come gli sprite. I disegni stanno in art/ui (tools/ui_sprites.py) e si usano a scala 2,
## così i loro pixel sono grandi quanto quelli della mappa.
## Solo colori della Palette, posizioni intere, niente cerchi o poligoni lisci.

const PIECES := preload("res://art/ui/pezzi.png")
const EMOTES := preload("res://art/ui/segni.png")
const SYMBOLS := preload("res://art/ui/simboli.png")
const LEAF_CURSOR := Rect2(0, 0, 8, 8)
const PIECE := 48
const EMOTE := 16
## Righe di segni.png.
const EXPRESSIONS := ["normale", "felice", "arrabbiato", "preoccupato", "sorpreso"]
## Le cornici di pezzi.png: posizione nel foglio e bordi che non si ripetono (lati, sopra e sotto).
const PATCHES := {"pannello": [0, 8, 8], "foglio": [1, 8, 4], "tavoletta": [2, 6, 4], "fumetto": [3, 8, 6], "tasto": [4, 3, 4], "nastro": [5, 8, 4]}

static var _boxes := {}
static var _scaled := {}


## Una cornice di pezzi.png che riempie `r`: gli angoli restano interi, il mezzo si ripete.
## scale = quanti pixel logici vale un pixel del disegno.
static func patch(ci: CanvasItem, kind: String, r: Rect2, scale := 2, tint := Color.WHITE) -> void:
	var key := "%s%d" % [kind, scale]
	if not _boxes.has(key):
		if not _scaled.has(scale):
			var img := PIECES.get_image()
			img.resize(img.get_width() * scale, img.get_height() * scale, Image.INTERPOLATE_NEAREST)
			_scaled[scale] = ImageTexture.create_from_image(img)
		var info: Array = PATCHES[kind]
		var made := StyleBoxTexture.new()
		made.texture = _scaled[scale]
		made.region_rect = Rect2(int(info[0]) * PIECE * scale, 0, PIECE * scale, PIECE * scale)
		made.texture_margin_left = int(info[1]) * scale
		made.texture_margin_right = int(info[1]) * scale
		made.texture_margin_top = int(info[2]) * scale
		made.texture_margin_bottom = int(info[2]) * scale
		made.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		made.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		_boxes[key] = made
	var box: StyleBoxTexture = _boxes[key]
	if tint == Color.WHITE:
		ci.draw_style_box(box, Rect2(r.position.round(), r.size.round()))
		return
	# il colore di uno StyleBox vale per tutti quelli già disegnati: uno sfumato è una copia sua
	var faded: StyleBoxTexture = box.duplicate()
	faded.modulate_color = tint
	ci.draw_style_box(faded, Rect2(r.position.round(), r.size.round()))


## Un simbolo di simboli.png (0 foglia, 1 destra, 2 giù, 3 spunta, 4 stella, 5 sinistra, 6 su).
static func symbol(ci: CanvasItem, index: int, at: Vector2, color := Color.WHITE, scale := 1) -> void:
	ci.draw_texture_rect_region(SYMBOLS, Rect2(at.round(), Vector2(8, 8) * scale), Rect2(index * 8, 0, 8, 8), color)


## Velo scuro su tutto lo schermo, sotto un pannello.
static func veil(ci: CanvasItem, alpha := 0.72) -> void:
	var c := Palette.INCHIOSTRO_PROFONDO
	c.a = alpha
	ci.draw_rect(Rect2(0, 0, 640, 360), c)


## Pannello con la cornice di corteccia; se c'è un titolo, un foglietto appuntato in alto a sinistra.
static func panel(ci: CanvasItem, r: Rect2, title := "", cap_corners := true) -> void:
	var shadow := Palette.INCHIOSTRO_PROFONDO
	shadow.a = 0.6
	ci.draw_rect(Rect2(r.position + Vector2(2, 4), r.size), shadow)
	patch(ci, "pannello", r.grow(2))
	if cap_corners:
		_cap(ci, Vector2(r.end.x - 26, r.position.y - 13), Palette.ROSA_CANINA, Palette.AMANITA_SCURA, 2)
		_cap(ci, Vector2(r.end.x - 40, r.position.y - 6), Palette.MIELE, Palette.MIELE_SCURO, 1)
	if title != "":
		title_tab(ci, Vector2(r.position.x + 18, r.position.y - 9), title)


## Foglietto con il titolo, tenuto da una spina.
static func title_tab(ci: CanvasItem, pos: Vector2, title: String) -> void:
	var r := Rect2(pos, Vector2(title_width(title), 20))
	patch(ci, "foglio", Rect2(r.position - Vector2(2, 4), r.size + Vector2(6, 8)))
	UiFont.draw(ci, Vector2(r.position.x + 14, r.position.y + 14), title, 20, Palette.HUMUS)
	pin(ci, Vector2(r.position.x + 7, r.position.y + 3), Palette.ROSA_CANINA)


## Quanto è largo il foglietto di un titolo.
static func title_width(title: String) -> float:
	return UiFont.width(title, 20) + 26


## Riga scelta in un elenco: fondo più chiaro, barretta miele e una foglia che indica.
static func selection(ci: CanvasItem, r: Rect2, time := 0.0) -> void:
	ci.draw_rect(r, Palette.PRUGNA)
	ci.draw_rect(Rect2(r.position.x, r.position.y, 2, r.size.y), Palette.MIELE)
	var nudge := roundf(sin(time * 6.0))
	symbol(ci, 0, Vector2(r.position.x - 9 + nudge, r.position.y + roundf(r.size.y / 2.0) - 3))


## Separatore verticale a puntini.
static func divider(ci: CanvasItem, x: float, y0: float, y1: float) -> void:
	for y in range(int(y0), int(y1), 4):
		ci.draw_rect(Rect2(x, y, 1, 2), Palette.PRUGNA_CHIARA)


## Suggerimenti dei comandi in fondo: [["Invio", "compra"], ["Esc", "esci"]], con i tasti disegnati.
## Tasti freccia nei suggerimenti: i font non hanno le frecce, si disegnano.
const ARROW_KEYS := {"↑/↓": [Vector2i.UP, Vector2i.DOWN], "←/→": [Vector2i.LEFT, Vector2i.RIGHT],
		"frecce": [Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN, Vector2i.RIGHT]}


## Triangolino a gradini che punta in una direzione, centrato in `at`.
static func arrow(ci: CanvasItem, at: Vector2, dir: Vector2i, color: Color, r := 3.0) -> void:
	var n := int(r) + 1
	var tip := (at + Vector2(dir) * (r / 2.0)).round()
	for k in n:  # dalla punta alla base, ogni riga più larga di due pixel
		var back := tip - Vector2(dir) * k
		if dir.x != 0:
			ci.draw_rect(Rect2(back.x, back.y - k, 1, k * 2 + 1), color)
		else:
			ci.draw_rect(Rect2(back.x - k, back.y, k * 2 + 1, 1), color)


## Il fumettino sopra chi parla in una scena, con dentro i puntini o l'espressione della battuta.
## `head` = sopra la testa di chi parla, in pixel della mappa.
static func speaker_mark(ci: CanvasItem, head: Vector2, expr: String, time: float, line_time: float) -> void:
	if head != Vector2.INF:
		emote(ci, head + Vector2(-7, -15), expr, time, line_time, 1)


## Un segno di segni.png (angolo in alto a sinistra in `at`): salta fuori all'inizio della battuta.
static func emote(ci: CanvasItem, at: Vector2, expr: String, time: float, line_time: float, scale := 2) -> void:
	var frame := int(time * 4.0) % 3
	var hop := roundf(maxf(0.0, sin(minf(line_time * 6.0, PI))) * 3.0)
	var row := maxi(0, EXPRESSIONS.find(expr))
	ci.draw_texture_rect_region(EMOTES, Rect2((at - Vector2(0, hop * scale)).round(), Vector2(EMOTE, EMOTE) * scale),
			Rect2(frame * EMOTE, row * EMOTE, EMOTE, EMOTE))


## Segno di spunta (dungeon completato).
static func check(ci: CanvasItem, at: Vector2, color: Color) -> void:
	symbol(ci, 3, at + Vector2(1, -6), color)


## Stellina a quattro punte (abilità usabile anche in esplorazione).
static func sparkle(ci: CanvasItem, at: Vector2, color: Color) -> void:
	symbol(ci, 4, at - Vector2(3, 3), color)


static func hints(ci: CanvasItem, pos: Vector2, pairs: Array, size := 11) -> void:
	var x := pos.x
	var pad: bool = Options.using_pad
	for pair in pairs:
		var key: String = PadBindings.hint_name(pair[0]) if pad else String(pair[0])
		if key == "":
			# solo la parola: il passo dopo dentro un menu ("poi Oggetti")
			UiFont.draw(ci, Vector2(x, pos.y + 1), String(pair[1]), size, Palette.TOPINA)
			x += UiFont.width(String(pair[1]), size) + 12
			continue
		x += key_cap(ci, Vector2(x, pos.y), key, size) + 4
		UiFont.draw(ci, Vector2(x, pos.y + 1), String(pair[1]), size, Palette.LILLA_GRIGIO)
		x += UiFont.width(String(pair[1]), size) + 12


## Un tasto: un tassello di legno con il nome (o le frecce) inciso. `pos` = inizio della riga di
## testo; restituisce quanto è largo.
static func key_cap(ci: CanvasItem, pos: Vector2, key: String, size := 11) -> float:
	var arrows: Array = ARROW_KEYS.get(key, [])
	var w := key_width(key, size)
	var r := Rect2(pos.x, pos.y - 10, w, 15)
	patch(ci, "tasto", r, 1)
	if arrows.is_empty():
		UiFont.draw(ci, Vector2(pos.x + 5, pos.y + 1), key, size, Palette.AVENA)
	for k in arrows.size():
		arrow(ci, Vector2(r.position.x + 7 + k * 10, r.position.y + 6), arrows[k], Palette.AVENA)
	return w


static func key_width(key: String, size := 11) -> float:
	var arrows: Array = ARROW_KEYS.get(key, [])
	return UiFont.width(key, size) + 9 if arrows.is_empty() else 4.0 + arrows.size() * 10.0


## Foglio di carta (bigliettini, lettere della bacheca) coi margini strappati.
static func paper(ci: CanvasItem, r: Rect2, color := Palette.BIGLIETTO) -> void:
	# la carta del disegno è già color biglietto: un altro colore la tinge
	var tint := Color.WHITE if color == Palette.BIGLIETTO else Color(color.r / Palette.BIGLIETTO.r, color.g / Palette.BIGLIETTO.g, color.b / Palette.BIGLIETTO.b, color.a)
	patch(ci, "foglio", r.grow(2), 2, tint)


## Una puntina colorata.
static func pin(ci: CanvasItem, at: Vector2, color: Color) -> void:
	ci.draw_rect(Rect2(at + Vector2(-2, -2), Vector2(5, 5)), Palette.PRUGNA_NOTTE)
	ci.draw_rect(Rect2(at + Vector2(-2, -3), Vector2(4, 4)), color)
	ci.draw_rect(Rect2(at + Vector2(-1, -2), Vector2(1, 1)), Palette.PANNA)


## Timbro tondo con una parola (FATTA!, IN CORSO, NUOVA).
static func stamp(ci: CanvasItem, center: Vector2, word: String, color: Color) -> void:
	var w := UiFont.width(word, 16) + 15
	var r := Rect2(center - Vector2(w / 2.0, 10), Vector2(w, 20))
	ci.draw_rect(r, color, false, 2.0)
	ci.draw_rect(r.grow(-3), color, false, 1.0)
	UiFont.draw(ci, Vector2(r.position.x + 8, r.position.y + 14), word, 16, color)


## Barra con bordo (PV, linfa, esperienza).
static func bar(ci: CanvasItem, r: Rect2, ratio: float, color: Color) -> void:
	ci.draw_rect(r.grow(1), Palette.PRUGNA_NOTTE)
	ci.draw_rect(r, Palette.PRUGNA)
	ci.draw_rect(Rect2(r.position, Vector2(roundf(r.size.x * clampf(ratio, 0.0, 1.0)), r.size.y)), color)
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color(1, 1, 1, 0.12))


## Un funghetto che cresce sulla cornice; `scale` = pixel logici per pixel del disegno.
static func _cap(ci: CanvasItem, at: Vector2, color: Color, dark: Color, scale: int) -> void:
	var rows := [[Vector2(1, 0), 5, Palette.PRUGNA_NOTTE], [Vector2(0, 1), 7, Palette.PRUGNA_NOTTE], [Vector2(0, 2), 7, Palette.PRUGNA_NOTTE],
			[Vector2(0, 3), 7, Palette.PRUGNA_NOTTE], [Vector2(1, 4), 5, Palette.PRUGNA_NOTTE], [Vector2(1, 5), 5, Palette.PRUGNA_NOTTE],
			[Vector2(2, 1), 3, color], [Vector2(1, 2), 5, color], [Vector2(1, 3), 5, dark], [Vector2(2, 1), 1, Palette.PANNA], [Vector2(4, 2), 1, Palette.PANNA],
			[Vector2(2, 4), 2, Palette.AVENA], [Vector2(4, 4), 1, Palette.CORTECCIA_CHIARA], [Vector2(2, 5), 2, Palette.AVENA], [Vector2(4, 5), 1, Palette.CORTECCIA_CHIARA]]
	for row in rows:
		ci.draw_rect(Rect2(at + row[0] * scale, Vector2(row[1], 1) * scale), row[2])
