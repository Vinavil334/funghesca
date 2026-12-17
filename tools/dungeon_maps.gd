extends SceneTree
## Disegna in PNG alcuni piani generati, per controllare a occhio il generatore senza giocare.
##   godot --headless --path . --script res://tools/dungeon_maps.gd -- /tmp/mappe.png [dungeon=grotta] [semi=1,2,3,4] [schema=anello] [scala=6]
## Ogni piano è un riquadro: pavimento delle stanze, corridoi, ingresso (verde) e scala (miele).
## Lanciato con --script: niente tipi che dipendono dagli autoload (la Palette si legge dal suo script).

const DEFAULT_SEEDS := [1, 2, 3, 4, 5, 6]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := "/tmp/mappe.png"
	var dungeon_id := ""
	var seeds: Array = DEFAULT_SEEDS
	var layout := ""
	var scale := 6
	for a in args:
		if a.begins_with("dungeon="):
			dungeon_id = a.trim_prefix("dungeon=")
		elif a.begins_with("semi="):
			seeds = Array(a.trim_prefix("semi=").split(",")).map(func(s: String) -> int: return int(s))
		elif a.begins_with("schema="):
			layout = a.trim_prefix("schema=")
		elif a.begins_with("scala="):
			scale = int(a.trim_prefix("scala="))
		else:
			out = a
	var shape := {}
	if dungeon_id != "":
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dungeons.json"))
		shape = data[dungeon_id].get("forma", {}).duplicate()
	if layout != "":
		shape["schemi"] = {layout: 1}
	var colors: Dictionary = load("res://scripts/autoload/palette.gd").get_script_constant_map()
	var gen_script: GDScript = load("res://scripts/dungeon/dungeon_generator.gd")
	var levels: Array = []
	for s in seeds:
		var gen = gen_script.new()
		gen.configure(shape)
		levels.append(gen.generate(int(s)))
	var cols := mini(3, levels.size())
	var rows := ceili(levels.size() / float(cols))
	var w: int = levels[0].width * scale
	var h: int = levels[0].height * scale
	var gap := 8
	var img := Image.create(cols * (w + gap) + gap, rows * (h + gap) + gap, false, Image.FORMAT_RGBA8)
	img.fill(colors["INCHIOSTRO_PROFONDO"])
	for k in levels.size():
		var level = levels[k]
		var ox := gap + (k % cols) * (w + gap)
		var oy := gap + (k / cols) * (h + gap)
		for y in level.height:
			for x in level.width:
				var c := Vector2i(x, y)
				var color: Color = colors["PRUGNA_NOTTE"]
				if level.is_walkable(c):
					color = colors["FELCE"] if level.room_at(c).has_area() else colors["NOCCIOLA"]
				if c == level.start:
					color = colors["GERMOGLIO"]
				elif c == level.stairs:
					color = colors["MIELE"]
				img.fill_rect(Rect2i(ox + x * scale, oy + y * scale, scale - (1 if scale > 3 else 0), scale - (1 if scale > 3 else 0)), color)
		print("seme %s: schema %s, %d stanze" % [seeds[k], level.layout, level.rooms.size()])
	img.save_png(out)
	print("salvato ", out)
	quit()
