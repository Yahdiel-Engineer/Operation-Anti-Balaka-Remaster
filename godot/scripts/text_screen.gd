extends Control
## Écran de texte de l'histoire (introduction, transitions entre zones) :
## des pages qui apparaissent en fondu sur fond noir.
## Croix / Entrée / clic : continuer.  Start / Échap : passer tout le texte.

## Fichier de pages. Vide = celui de l'étape en cours de l'histoire.
## Chaque page peut avoir son ambiance sonore ("music": "intro_radio" ;
## sinon celle du fichier, sinon le thème), un fond animé ("background": "savane",
## voir StoryBackground) et un danseur à droite ("dancer": true).
@export_file("*.json") var text_path := ""

const DANCER_SCENE := preload("res://scenes/dancer.tscn")
const DEFAULT_MUSIC := "theme"
## La narration baisse un peu l'ambiance, sans l'effacer (elle raconte aussi)
const NARRATION_DUCK_DB := -6.0

## Dossier des voix off (modifiable pour les tests). Narration d'une page :
## assets/voix/<nom du fichier de texte>/page_<n>.wav (ex. introduction/page_1.wav)
var voice_root := Voice.ROOT
## La voix commence après ce délai : on entend d'abord l'ambiance de la page.
var narration_delay := 1.2
## Page lue : on passe seul à la suivante après ce silence.
var auto_next_delay := 2.0

var pages: Array = []
var page_index := -1
var default_music := DEFAULT_MUSIC

var _title: Label
var _body: Label
var _hint: Label
var _tween: Tween
var _finished := false
var dancer: Control = null
var scenery: StoryBackground  ## fond animé de la page ("background": "savane"…)
var _narration: AudioStreamPlayer
var _narration_timer: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = false
	GameInput.set_mouse_captured(false)
	if text_path.is_empty():
		text_path = Story.current_step().get("text", "")
	var data := Story.load_json(text_path)
	pages = data.get("pages", [])
	default_music = data.get("music", DEFAULT_MUSIC)
	_build()
	_narration = AudioStreamPlayer.new()
	_narration.bus = Settings.VOICE_BUS
	_narration.finished.connect(_on_narration_finished)
	add_child(_narration)
	GameInput.device_changed.connect(func(_pad: bool) -> void: _refresh_hint())
	next_page()


## Page suivante (ou fin de l'écran après la dernière page).
func next_page() -> void:
	if _finished:
		return
	page_index += 1
	if page_index >= pages.size():
		_finish()
		return
	var page: Dictionary = pages[page_index]
	_title.text = page.get("title", "")
	_body.text = page.get("text", "")
	_title.modulate.a = 0.0
	_body.modulate.a = 0.0
	_show_dancer(page.get("dancer", false))
	scenery.show_style(page.get("background", ""))
	Music.play(page.get("music", default_music))
	_play_narration()
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_title, "modulate:a", 1.0, 0.7)
	_tween.tween_property(_body, "modulate:a", 1.0, 0.9)
	_refresh_hint()


## Zombie qui danse (Thriller) à droite de l'écran, texte décalé à gauche.
func _show_dancer(show_it: bool) -> void:
	if show_it and dancer == null:
		dancer = DANCER_SCENE.instantiate()
		dancer.modulate.a = 0.0
		UI.place(dancer, Control.PRESET_CENTER_RIGHT, -540, -330, -80, 310)
		add_child(dancer)
	if dancer:
		dancer.visible = show_it
		if show_it:
			create_tween().tween_property(dancer, "modulate:a", 1.0, 1.2)
	var right := 40.0 if show_it else 700.0
	var left := -760.0 if show_it else -700.0
	UI.place(_title, Control.PRESET_CENTER, left, -170, right, -100)
	UI.place(_body, Control.PRESET_CENTER, left + 40.0 if show_it else -560.0, -70, right - 40.0 if show_it else 560.0, 190)


func skip() -> void:
	print("[Histoire] Texte passé")
	_finish()


func _unhandled_input(event: InputEvent) -> void:
	if _finished:
		return
	if event.is_action_pressed("pause"):
		skip()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("interact") \
			or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed):
		if _tween and _tween.is_running():
			_tween.kill()  # affiche la page entière d'un coup
			_title.modulate.a = 1.0
			_body.modulate.a = 1.0
		else:
			next_page()
	else:
		return
	get_viewport().set_input_as_handled()


## Voix off de la page, si elle a été enregistrée : elle démarre après un court
## silence (l'ambiance s'installe), l'ambiance baisse un peu dessous, et la page
## suivante vient seule quand la voix a fini.
func _play_narration() -> void:
	_narration.stop()
	if _narration_timer:
		_narration_timer.kill()  # le joueur a changé de page avant la fin
	var voice := Voice.find(voice_root, text_path.get_file().get_basename(), "page_%d" % (page_index + 1))
	_narration.stream = voice
	Music.set_ducked(voice != null, NARRATION_DUCK_DB)
	if voice:
		_after(narration_delay, _narration.play)


func _on_narration_finished() -> void:
	_after(auto_next_delay, next_page)


## Lance `action` après `delay` secondes ; annulé si la page change entre-temps
## (minuteur lié à l'écran : rien ne reste en attente quand il disparaît).
func _after(delay: float, action: Callable) -> void:
	_narration_timer = create_tween()
	_narration_timer.tween_interval(maxf(delay, 0.001))
	_narration_timer.tween_callback(action)


func is_narrating() -> bool:
	return _narration.playing


func _finish() -> void:
	if _finished:
		return
	_finished = true
	if _narration_timer:
		_narration_timer.kill()
	_narration.stop()
	Music.set_ducked(false)
	Story.complete_step()


func _refresh_hint() -> void:
	_hint.text = "%s Continuer        %s Passer" % [GameInput.prompt("accept"), GameInput.prompt("pause")]


func _build() -> void:
	var background := ColorRect.new()
	background.color = Color(0.02, 0.015, 0.01)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	scenery = StoryBackground.new()
	add_child(scenery)

	_title = UI.label("", 48, UI.OCHRE, false)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.place(_title, Control.PRESET_CENTER, -700, -170, 700, -100)
	add_child(_title)

	_body = UI.label("", 26, UI.TEXT, false)
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_theme_constant_override("line_spacing", 10)
	UI.place(_body, Control.PRESET_CENTER, -560, -70, 560, 190)
	add_child(_body)

	_hint = UI.label("", 18, UI.MUTED, false)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UI.place(_hint, Control.PRESET_BOTTOM_RIGHT, -700, -64, -40, -32)
	add_child(_hint)
