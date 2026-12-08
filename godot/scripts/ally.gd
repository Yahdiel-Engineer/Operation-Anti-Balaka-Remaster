class_name Ally
extends StaticBody3D
## Personnage allié avec qui on peut parler (ex. le Capitaine Moussa Mbichi).
## Son nom et ses dialogues viennent du fichier de mission ; zone.gd choisit
## le dialogue à lancer selon l'avancée de l'histoire.

signal interacted(ally: Ally)

@export var display_name := "Moussa Mbichi"
@export var rank := "Capitaine"
## Règles de dialogue (voir data/missions/*.json, clé « dialogues »)
var dialogue_rules: Array = []

@onready var name_label: Label3D = $NameLabel
@onready var model: CharacterModel = $Visual/Model

var _player: Node3D


func _ready() -> void:
	add_to_group("allies")
	name_label.text = ("%s %s" % [rank, display_name]).strip_edges()
	# Le jeu est en pause pendant les dialogues : le personnage doit continuer
	# à bouger (respiration, gestes en parlant).
	model.process_mode = Node.PROCESS_MODE_ALWAYS


## Animation « parle » pendant une discussion, « idle » sinon.
func set_talking(talking: bool) -> void:
	model.play("parle" if talking and model.has_animation("parle") else "idle", 0.3)


## Pendant une réplique : s'il parle, il joue l'animation demandée par le
## dialogue (« crie », « colere », « decu »… sinon « parle ») ; sinon il écoute.
func on_line(line: Dictionary) -> void:
	if line.get("speaker", "") != display_name:
		model.play("idle", 0.4)
		return
	var anim: String = line.get("anim", "parle")
	model.play(anim if model.has_animation(anim) else "parle", 0.3, 1.0, true)


## Sa réplique est dite : il arrête de gesticuler et attend, au repos.
func on_line_end(line: Dictionary) -> void:
	if line.get("speaker", "") == display_name:
		model.play("idle", 0.5)


func get_interact_label() -> String:
	return "Parler à %s" % display_name


func interact(_by: Node) -> void:
	interacted.emit(self)


func _process(delta: float) -> void:
	# Se tourne vers Stanley quand il approche
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node3D
		return
	var to_player := _player.global_position - global_position
	to_player.y = 0.0
	if to_player.length() < 7.0 and to_player.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-to_player.x, -to_player.z), clampf(delta * 3.0, 0.0, 1.0))
