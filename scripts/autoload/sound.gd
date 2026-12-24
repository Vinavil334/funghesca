extends Node
## Musica, ambiente e suoni del gioco (autoload Sound). Che cosa suona dove sta in SoundBank
## (data/audio/suoni.json); qui ci sono i canali e le dissolvenze. Un id che manca non suona e non
## dà errore: un posto senza musica resta in silenzio.

const MUSIC_BUS := "Musica"
const EFFECTS_BUS := "Effetti"
const FADE := 1.2
const SILENCE := -60.0
const VOICES := 10
## Lo stesso suono non riparte prima di tanti millisecondi (un colpo ad area ne farebbe uno a bersaglio).
const MIN_GAP := 60

## Il brano che suona adesso ("" = silenzio).
var music_id := ""
var ambience_id := ""
var _place := ""
var _music: AudioStreamPlayer
var _ambience: AudioStreamPlayer
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _last_played := {}
## Solo per variare i suoni: non tocca la logica del gioco.
var _rng := RandomNumberGenerator.new()


## Crea i canali subito, prima che Options applichi i volumi.
func _init() -> void:
	for bus in [MUSIC_BUS, EFFECTS_BUS]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 1
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = EFFECTS_BUS
		add_child(voice)
		_voices.append(voice)


## Si arriva in un posto: il suo brano e il suo ambiente (o silenzio).
func enter(place: String) -> void:
	_place = place
	var found := SoundBank.place(place)
	play_music(found["musica"])
	_play_ambience(found["ambiente"])


## Finito uno scontro speciale: torna la musica del posto.
func back_to_place() -> void:
	play_music(SoundBank.place(_place)["musica"])


## Cambia brano in dissolvenza. Lo stesso brano continua senza ricominciare.
func play_music(id: String) -> void:
	if id == music_id:
		return
	music_id = id
	_music = _crossfade(_music, "musica", id, MUSIC_BUS)


func _play_ambience(id: String) -> void:
	if id == ambience_id:
		return
	ambience_id = id
	_ambience = _crossfade(_ambience, "ambienti", id, EFFECTS_BUS)


## Un suono breve. Se ha più file ne sceglie uno a caso; "varia" cambia un poco l'altezza.
func play(id: String) -> void:
	var entry := SoundBank.entry("suoni", id)
	if entry.is_empty():
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(id, -MIN_GAP)) < MIN_GAP:
		return
	_last_played[id] = now
	var files: Array = entry["file"]
	var voice := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	voice.stream = load(String(files[_rng.randi_range(0, files.size() - 1)]))
	voice.volume_db = float(entry.get("volume", 0.0))
	var spread := float(entry.get("varia", 0.0))
	voice.pitch_scale = _rng.randf_range(1.0 - spread, 1.0 + spread)
	voice.play()


## I suoni dei menu, uguali in tutti i pannelli: ognuno chiama questa col tasto che ha ricevuto.
func menu(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		play("menu_conferma")
	elif event.is_action_pressed("ui_cancel"):
		play("menu_indietro")
	elif event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down") \
			or event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		play("menu_muovi")


## Spegne piano `old` e accende il brano nuovo, che ricomincia da capo quando finisce.
func _crossfade(old: AudioStreamPlayer, kind: String, id: String, bus: String) -> AudioStreamPlayer:
	if old != null:
		var out := create_tween()
		out.tween_property(old, "volume_db", SILENCE, FADE)
		out.tween_callback(old.queue_free)
	var entry := SoundBank.entry(kind, id)
	if entry.is_empty():
		return null
	var player := AudioStreamPlayer.new()
	player.bus = bus
	player.stream = load(String(entry["file"]))
	player.stream.set("loop", true)
	player.volume_db = SILENCE
	add_child(player)
	player.play()
	create_tween().tween_property(player, "volume_db", float(entry.get("volume", 0.0)), FADE) \
			.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	return player
