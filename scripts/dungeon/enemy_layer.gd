class_name EnemyLayer
extends Node2D
## Disegna oggetti e nemici sulla mappa, solo nelle caselle che il giocatore vede (gli oggetti
## anche nelle caselle già esplorate).
## Le posizioni scivolano verso la casella logica, così i passi sono morbidi.

const TILE := FloorView.TILE
const SPRITE := 24

var foes: FloorEnemies
var loot: FloorItems
const ITEMS := preload("res://art/items/items.png")
var floor_view: FloorView
var _shown := {}
var _textures := {}
var _time := 0.0
## Scena prima di un guardiano: sopra chi parla, una freccina e il segno dell'espressione.
var speaker_at := Vector2.INF
var speaker_expr := "normale"
var speaker_line_time := 0.0
## Combattimento sulla mappa: spostamento in pixel (scatto, contraccolpo) e lampeggio quando
## viene colpito, per nemico.
var offsets := {}
var blink := {}
## Lampo chiaro di un attimo quando un colpo arriva (secondi rimasti, per nemico).
var flash := {}
## Chi è stretto dalle radici che lo proteggono (Radice Madre), nemico -> true.
var bound := {}
const GUARDIAN_TEX := preload("res://art/dungeon/guardians.png")
const BINDINGS := Vector2i(4, 1)
## Gambasecca, la mercante del piano: dove sta (Vector2i(-1, -1) = non c'è).
var merchant_cell := Vector2i(-1, -1)
const MERCHANT_TEX := preload("res://art/characters/gambasecca.png")


func _process(delta: float) -> void:
	_time += delta
	if foes == null:
		return
	for e in foes.enemies:
		var target := Vector2(e.cell * TILE) + Vector2(TILE, TILE) / 2.0
		if not _shown.has(e):
			_shown[e] = target
		_shown[e] = _shown[e].move_toward(target, delta * TILE / 0.16)
	for e in blink.keys():
		blink[e] = float(blink[e]) - delta
		if blink[e] <= 0.0:
			blink.erase(e)
	for e in flash.keys():
		flash[e] = float(flash[e]) - delta
		if flash[e] <= 0.0:
			flash.erase(e)
	queue_redraw()


func reset() -> void:
	_shown.clear()
	offsets.clear()
	blink.clear()
	flash.clear()
	bound.clear()


## Il nemico compare subito dov'è adesso, senza scivolarci (è uscito dall'acqua).
func snap(e: FloorEnemies.MapEnemy) -> void:
	if e != null:
		_shown[e] = Vector2(e.cell * TILE) + Vector2(TILE, TILE) / 2.0


## Dove è disegnato un nemico adesso (centro della casella, scivolamenti compresi).
func shown_at(e: FloorEnemies.MapEnemy) -> Vector2:
	return _shown.get(e, Vector2(e.cell * TILE) + Vector2(TILE, TILE) / 2.0) + offsets.get(e, Vector2.ZERO)


func _draw() -> void:
	if foes == null:
		return
	if loot != null:
		var bob := roundf(sin(_time * 3.0))
		for c in loot.items:
			if not floor_view.level.is_explored(c):
				continue
			var center := Vector2(c * TILE) + Vector2(TILE, TILE) / 2.0
			var id: String = loot.items[c]
			if id.begins_with("missione:"):
				_draw_mission_target(Missions.by_id(id.substr(9)), center, bob)
				continue
			var item: Dictionary = GameData.items()[id]
			# l'ombra si stringe quando l'oggetto si alza
			draw_shadow(self, center + Vector2(0, 8), 14 if bob < 0 else 16)
			# icona a grandezza vera (1:1): scalata perderebbe i pixel
			draw_texture_rect_region(ITEMS, Rect2(center + Vector2(-12, -15 + bob), Vector2(SPRITE, SPRITE)), Rect2(int(item["icona"]) * SPRITE, 0, SPRITE, SPRITE))
	if merchant_cell != Vector2i(-1, -1) and floor_view.visible_now.has(merchant_cell):
		# ferma, rivolta in giù; ogni tanto sposta il peso da un piede all'altro
		var mp := Vector2(merchant_cell * TILE) + Vector2(TILE, TILE) / 2.0
		draw_shadow(self, mp + Vector2(0, 9), 18)
		var step := 1 if fmod(_time, 3.0) > 2.6 else 0
		draw_texture_rect_region(MERCHANT_TEX, Rect2(mp.x - SPRITE / 2.0, mp.y - SPRITE / 2.0 - 2, SPRITE, SPRITE), Rect2(step * SPRITE, 0, SPRITE, SPRITE))
	for e in foes.enemies:
		if e.hidden or not floor_view.visible_now.has(e.cell):
			continue
		var p: Vector2 = _shown.get(e, Vector2(e.cell * TILE))
		p = (p + offsets.get(e, Vector2.ZERO)).round()
		# colpito: lampeggia
		if blink.has(e) and not flash.has(e) and int(float(blink[e]) * 20.0) % 2 == 0:
			continue
		draw_shadow(self, p + Vector2(0, 9), 18)
		if e.rare:
			# nemico raro: luccichii che girano attorno
			for k in 3:
				var a := _time * 2.5 + k * TAU / 3.0
				var spark := Palette.LUCCIOLA
				spark.a = 0.6 + 0.4 * sin(_time * 6.0 + k)
				var at := (p + Vector2(cos(a) * 11, sin(a) * 6 - 4)).round()
				draw_rect(Rect2(at, Vector2(1, 1)), spark)
				draw_rect(Rect2(at + Vector2(-1, 0), Vector2(3, 1)), spark * Color(1, 1, 1, 0.5))
		if e.alert > 0:
			# appena scoperto o appena avvistato: un "!" sopra la testa
			draw_rect(Rect2(p + Vector2(-1, -24), Vector2(3, 6)), Palette.PRUGNA_NOTTE)
			draw_rect(Rect2(p + Vector2(0, -23), Vector2(1, 4)), Palette.MIELE)
			draw_rect(Rect2(p + Vector2(-1, -16), Vector2(3, 3)), Palette.PRUGNA_NOTTE)
			draw_rect(Rect2(p + Vector2(0, -15), Vector2(1, 1)), Palette.MIELE)
		if e.is_guardian():
			# alone dorato che pulsa sotto i guardiani
			var glow := Palette.MIELE
			glow.a = 0.35 + 0.2 * sin(_time * 4.0)
			draw_rect(Rect2(p + Vector2(-11, 7), Vector2(22, 5)), glow)
		var tex := _texture_for(e.kind)
		var frame := int(_time * 2.5 + e.cell.x) % 2
		var region := Rect2(frame * SPRITE, 0, SPRITE, SPRITE)
		# gli sprite dei nemici guardano a sinistra: se vanno a destra li specchiamo
		var flip := e.facing == Vector2i.RIGHT
		var dest := Rect2(p.x - SPRITE / 2.0, p.y - SPRITE / 2.0 - 2, SPRITE, SPRITE)
		if flip:
			draw_set_transform(Vector2(p.x * 2, 0), 0.0, Vector2(-1, 1))
		draw_texture_rect_region(tex, dest, region, Color(3, 3, 3) if flash.has(e) else Color.WHITE)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if bound.has(e):
			var piece := BINDINGS + Vector2i(int(_time * 2.0) % 2, 0)
			draw_texture_rect_region(GUARDIAN_TEX, dest, Rect2(piece * SPRITE, Vector2(SPRITE, SPRITE)))
	_draw_speaker()


## Obiettivo di una missione sul piano: l'oggetto con un alone, o l'abitante smarrito con il "!".
func _draw_mission_target(m: Dictionary, center: Vector2, bob: float) -> void:
	var glow := Palette.LUCCIOLA
	glow.a = 0.3 + 0.2 * sin(_time * 4.0)
	draw_rect(Rect2(center + Vector2(-10, -12), Vector2(20, 20)), glow)
	draw_shadow(self, center + Vector2(0, 9), 18)
	if m["tipo"] == "soccorri":
		var path: String = GameData.villagers()[m["abitante"]]["sprite"]
		if not _textures.has(path):
			_textures[path] = load(path)
		draw_texture_rect_region(_textures[path], Rect2(center + Vector2(-12, -14), Vector2(SPRITE, SPRITE)), Rect2(0, 0, SPRITE, SPRITE))
		draw_rect(Rect2(center + Vector2(7, -22 + bob), Vector2(2, 5)), Palette.MIELE)
		draw_rect(Rect2(center + Vector2(7, -15 + bob), Vector2(2, 2)), Palette.MIELE)
	else:
		var item: Dictionary = GameData.items()[m["oggetto"]]
		draw_texture_rect_region(ITEMS, Rect2(center + Vector2(-12, -15 + bob), Vector2(SPRITE, SPRITE)), Rect2(int(item["icona"]) * SPRITE, 0, SPRITE, SPRITE))


## Ombra ovale sotto oggetti, scrigni e nemici: un bordo tenue e un nucleo più scuro,
## così le cose si staccano dal pavimento anche sulle texture più fitte. bottom = centro dell'ombra.
static func draw_shadow(canvas: CanvasItem, bottom: Vector2, width: int) -> void:
	var soft := Palette.INCHIOSTRO_PROFONDO
	soft.a = 0.5
	var core := Palette.INCHIOSTRO_PROFONDO
	core.a = 0.6
	var half := width / 2.0
	var at := bottom.round()
	canvas.draw_rect(Rect2(at + Vector2(-half + 2, -2), Vector2(width - 4, 1)), soft)
	canvas.draw_rect(Rect2(at + Vector2(-half, -1), Vector2(width, 3)), soft)
	canvas.draw_rect(Rect2(at + Vector2(-half + 2, 2), Vector2(width - 4, 1)), soft)
	canvas.draw_rect(Rect2(at + Vector2(-half + 3, -1), Vector2(width - 6, 3)), core)


func _draw_speaker() -> void:
	UiDraw.speaker_mark(self, speaker_at, speaker_expr, _time, speaker_line_time)


## Lo sprite di una specie (anche per i ritratti piccoli del combattimento sulla mappa).
func texture_for(kind: String) -> Texture2D:
	return _texture_for(kind)


func _texture_for(kind: String) -> Texture2D:
	if not _textures.has(kind):
		_textures[kind] = load(GameData.combatants()["enemies"][kind]["sprite"])
	return _textures[kind]
