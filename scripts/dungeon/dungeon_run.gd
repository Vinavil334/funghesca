class_name DungeonRun
extends Node2D
## Una spedizione nel dungeon: piano generato, funghetto che cammina a caselle,
## telecamera ravvicinata, minimappa che si scopre, scala verso il piano successivo.
## Frecce o WASD per muoversi (tenendo premuto si continua a camminare), M per la mappa grande,
## R per ricominciare con un nuovo seme.

signal floor_changed(number: int)
signal stepped(cell: Vector2i)

const TILE := FloorView.TILE
const STEP_TIME := 0.16

@onready var floor_view: FloorView = $FloorView
@onready var player: PlayerAvatar = $Player
@onready var camera: Camera2D = $Player/Camera2D
@onready var minimap: Minimap = $Hud/Minimap
@onready var floor_label: Label = $Hud/FloorLabel

var generator := DungeonGenerator.new()
var level: DungeonFloor
var cell := Vector2i.ZERO
var turns := 0
var moving := false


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
	_look_around()
	floor_label.text = "P%d" % GameState.floor_number
	floor_changed.emit(GameState.floor_number)


func _process(_delta: float) -> void:
	if moving:
		return
	var dir := _held_direction()
	if dir != Vector2i.ZERO:
		try_step(dir)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
		GameState.start_expedition()
		new_floor()


## Prova a fare un passo. Un passo è un turno: qui in futuro si muoveranno anche i nemici.
func try_step(dir: Vector2i) -> bool:
	if moving:
		return false
	player.face(dir)
	var target := cell + dir
	if not level.is_walkable(target):
		return false
	moving = true
	cell = target
	turns += 1
	player.set_walking(true)
	var tween := create_tween()
	tween.tween_property(player, "position", _cell_center(cell), STEP_TIME)
	await tween.finished
	player.set_walking(false)
	_look_around()
	stepped.emit(cell)
	moving = false
	if level.get_tile(cell) == DungeonFloor.STAIRS:
		GameState.floor_number += 1
		new_floor()
	return true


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
