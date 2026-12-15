class_name DungeonRun
extends Node2D
## Una spedizione nel dungeon: piano generato, funghetto che cammina a caselle,
## telecamera ravvicinata, minimappa che si scopre, scala verso il piano successivo.
## I nemici si muovono a ogni passo; se ti raggiungono (o li urti) si apre la battaglia.
## Frecce o WASD per muoversi (tenendo premuto si continua a camminare), M per la mappa grande,
## I o Tab per lo zaino, R per ricominciare con un nuovo seme.

signal floor_changed(number: int)
signal stepped(cell: Vector2i)
signal battle_started
signal battle_ended(outcome: String)

const TILE := FloorView.TILE
const STEP_TIME := 0.16
const BATTLE_SCENE := preload("res://scenes/battle.tscn")
const ENEMIES_PER_FLOOR := 5
const ITEMS_PER_FLOOR := 3

@onready var floor_view: FloorView = $FloorView
@onready var player: PlayerAvatar = $Player
@onready var camera: Camera2D = $Player/Camera2D
@onready var minimap: Minimap = $Hud/Minimap
@onready var floor_label: Label = $Hud/FloorLabel
@onready var enemy_layer: EnemyLayer = $EnemyLayer
@onready var toast: Toast = $Hud/Toast
@onready var inventory_panel: InventoryPanel = $Hud/InventoryPanel

var generator := DungeonGenerator.new()
var level: DungeonFloor
var cell := Vector2i.ZERO
var turns := 0
var moving := false
var foes: FloorEnemies
var loot: FloorItems
var battle: BattleScreen
## Se vero, le battaglie si giocano da sole (registrazioni di prova).
var autoplay_battles := false


func _ready() -> void:
	RenderingServer.set_default_clear_color(Palette.INCHIOSTRO_PROFONDO)
	floor_label.add_theme_color_override("font_color", Palette.AVENA)
	floor_label.add_theme_color_override("font_outline_color", Palette.PRUGNA_NOTTE)
	if GameState.expedition_seed == 0:
		GameState.start_expedition()
	new_floor()


func new_floor() -> void:
	level = generator.generate(GameState.floor_seed())
	cell = level.start
	player.position = _cell_center(cell)
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = level.width * TILE
	camera.limit_bottom = level.height * TILE
	camera.reset_smoothing()
	floor_view.show_floor(level)
	minimap.level = level
	foes = FloorEnemies.new(level, hash([GameState.floor_seed(), "nemici"]), GameData.enemy_ids(), ENEMIES_PER_FLOOR)
	var item_ids: Array[String] = []
	for id in GameData.items():
		if not id.begins_with("_"):
			item_ids.append(id)
	item_ids.sort()
	loot = FloorItems.new(level, hash([GameState.floor_seed(), "oggetti"]), item_ids, ITEMS_PER_FLOOR)
	enemy_layer.foes = foes
	enemy_layer.loot = loot
	enemy_layer.floor_view = floor_view
	enemy_layer.reset()
	_look_around()
	floor_label.text = "P%d" % GameState.floor_number
	floor_changed.emit(GameState.floor_number)


func _process(_delta: float) -> void:
	if moving or battle != null or inventory_panel.visible:
		return
	var dir := _held_direction()
	if dir != Vector2i.ZERO:
		try_step(dir)


func _unhandled_input(event: InputEvent) -> void:
	if battle != null or inventory_panel.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_I, KEY_TAB]:
		inventory_panel.open()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
		GameState.start_expedition()
		new_floor()


## Prova a fare un passo. Un passo è un turno: qui in futuro si muoveranno anche i nemici.
func try_step(dir: Vector2i) -> bool:
	if moving or battle != null:
		return false
	player.face(dir)
	var target := cell + dir
	var bumped := foes.at(target)
	if bumped != null:
		start_battle(bumped)
		return true
	if not level.is_walkable(target):
		return false
	moving = true
	cell = target
	turns += 1
	player.set_walking(true)
	var touching := foes.take_turn(cell)
	var tween := create_tween()
	tween.tween_property(player, "position", _cell_center(cell), STEP_TIME)
	await tween.finished
	player.set_walking(false)
	_look_around()
	var found := loot.pick_up(cell)
	if found != "":
		GameState.add_item(found)
		toast.show_message("Hai raccolto: %s" % GameData.items()[found]["name"])
	stepped.emit(cell)
	moving = false
	if level.get_tile(cell) == DungeonFloor.STAIRS:
		GameState.floor_number += 1
		new_floor()
	elif touching != null:
		start_battle(touching)
	return true


## Apre la schermata di battaglia con il nemico toccato e quelli vicini (al massimo 3).
func start_battle(touched: FloorEnemies.MapEnemy) -> void:
	var group: Array[FloorEnemies.MapEnemy] = [touched]
	for e in foes.near(touched.cell, 3):
		if e != touched and group.size() < 3:
			group.append(e)
	var kinds: Array = []
	for e in group:
		kinds.append(e.kind)
	var state := BattleState.with_party(GameState.build_party(), kinds, GameState.next_battle_seed())
	state.inventory = GameState.inventory
	battle = BATTLE_SCENE.instantiate()
	battle.autoplay = autoplay_battles
	battle.setup(state)
	$BattleLayer.add_child(battle)
	battle_started.emit()
	var result: Array = await battle.finished
	var outcome: String = result[0]
	battle.queue_free()
	battle = null
	if outcome == "win":
		GameState.xp += int(result[1])
		for e in group:
			foes.remove(e)
		# chi è finito a terra si rialza con 1 punto vita
		GameState.store_party(state.combatants.filter(
			func(c: Combatant) -> bool: return c.side == Combatant.Side.HEROES))
	else:
		# per ora la sconfitta fa ripartire la spedizione; poi si tornerà al villaggio
		GameState.start_expedition()
		new_floor()
	battle_ended.emit(outcome)


func _look_around() -> void:
	level.reveal_from(cell)
	floor_view.set_visible_cells(level.visible_cells(cell))
	minimap.player = cell


func _cell_center(c: Vector2i) -> Vector2:
	return Vector2(c * TILE) + Vector2(TILE, TILE) / 2.0


func _held_direction() -> Vector2i:
	if Input.is_action_pressed("ui_left") or Input.is_physical_key_pressed(KEY_A):
		return Vector2i.LEFT
	if Input.is_action_pressed("ui_right") or Input.is_physical_key_pressed(KEY_D):
		return Vector2i.RIGHT
	if Input.is_action_pressed("ui_up") or Input.is_physical_key_pressed(KEY_W):
		return Vector2i.UP
	if Input.is_action_pressed("ui_down") or Input.is_physical_key_pressed(KEY_S):
		return Vector2i.DOWN
	return Vector2i.ZERO
