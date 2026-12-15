class_name EnemyLayer
extends Node2D
## Disegna i nemici sulla mappa, solo quelli nelle caselle che il giocatore vede.
## Le posizioni scivolano verso la casella logica, così i passi sono morbidi.

const TILE := FloorView.TILE
const SPRITE := 24

var foes: FloorEnemies
var floor_view: FloorView
var _shown := {}
var _textures := {}
var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	if foes == null:
		return
	for e in foes.enemies:
		var target := Vector2(e.cell * TILE) + Vector2(TILE, TILE) / 2.0
		if not _shown.has(e):
			_shown[e] = target
		_shown[e] = _shown[e].move_toward(target, delta * TILE / 0.16)
	queue_redraw()


func reset() -> void:
	_shown.clear()


func _draw() -> void:
	if foes == null:
		return
	var shadow := Palette.PRUGNA_NOTTE
	shadow.a = 0.45
	for e in foes.enemies:
		if not floor_view.visible_now.has(e.cell):
			continue
		var p: Vector2 = _shown.get(e, Vector2(e.cell * TILE))
		p = p.round()
		draw_rect(Rect2(p + Vector2(-9, 8), Vector2(18, 3)), shadow)
		var tex := _texture_for(e.kind)
		var frame := int(_time * 2.5 + e.cell.x) % 2
		var region := Rect2(frame * SPRITE, 0, SPRITE, SPRITE)
		# gli sprite dei nemici guardano a sinistra: se vanno a destra li specchiamo
		var flip := e.facing == Vector2i.RIGHT
		var dest := Rect2(p.x - SPRITE / 2.0, p.y - SPRITE / 2.0 - 2, SPRITE, SPRITE)
		if flip:
			draw_set_transform(Vector2(p.x * 2, 0), 0.0, Vector2(-1, 1))
		draw_texture_rect_region(tex, dest, region)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _texture_for(kind: String) -> Texture2D:
	if not _textures.has(kind):
		_textures[kind] = load(GameData.combatants()["enemies"][kind]["sprite"])
	return _textures[kind]
