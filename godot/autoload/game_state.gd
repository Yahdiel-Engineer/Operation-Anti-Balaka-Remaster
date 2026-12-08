extends Node
## État de la partie partagé par tout le jeu : choix du joueur (« drapeaux »),
## objectif en cours et actions déclenchées par les dialogues.
## C'est aussi ce qu'on sauvegardera plus tard.

signal objective_changed(text: String)
signal flag_changed(flag: String, value: Variant)
signal action_requested(action: String)

var flags := {}
var objective := ""


func reset() -> void:
	flags.clear()
	objective = ""


## Remet les drapeaux tels qu'ils étaient (au dernier point de sauvegarde).
func restore(saved_flags: Dictionary) -> void:
	flags = saved_flags.duplicate(true)
	objective = ""


func set_flag(flag: String, value: Variant = true) -> void:
	flags[flag] = value
	print("[Histoire] %s = %s" % [flag, value])
	flag_changed.emit(flag, value)


func get_flag(flag: String, default: Variant = false) -> Variant:
	return flags.get(flag, default)


func set_objective(text: String) -> void:
	objective = text
	print("[Histoire] Objectif : %s" % text)
	objective_changed.emit(text)


## Demande au jeu d'exécuter une action (ex. « spawn_revenants » depuis un dialogue).
func request_action(action: String) -> void:
	print("[Histoire] Action : %s" % action)
	action_requested.emit(action)
