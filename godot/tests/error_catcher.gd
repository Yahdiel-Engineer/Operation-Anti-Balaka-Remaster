class_name ErrorCatcher
extends Logger
## Intercepte les erreurs du moteur et des scripts pendant les tests.
## Sans ça, une erreur de script arrête une fonction de test en silence et le
## test peut s'afficher « OK » à tort.

var _mutex := Mutex.new()
var _errors: PackedStringArray = []


## Branche l'intercepteur et vérifie que tous les scripts globaux sont chargés
## (une erreur de syntaxe dans l'un d'eux l'empêche de démarrer).
static func install(tree: SceneTree) -> ErrorCatcher:
	var catcher := ErrorCatcher.new()
	OS.add_logger(catcher)
	# Auto-test : une erreur volontaire doit être interceptée, sinon le filet est troué
	push_error("[auto-test du détecteur d'erreurs : ce message est normal]")
	var caught := catcher.take()
	if caught.size() != 1 or not caught[0].contains("auto-test"):
		catcher._errors.append("le détecteur d'erreurs ne fonctionne pas (%s)" % [caught])
	for autoload in ["GameInput", "GameState", "Settings", "Sfx", "Story", "Music"]:
		if not tree.root.has_node(autoload):
			catcher._errors.append("script global « %s » non chargé (erreur de syntaxe ?)" % autoload)
	return catcher


## Renvoie les erreurs reçues depuis le dernier appel, et vide la liste.
func take() -> PackedStringArray:
	_mutex.lock()
	var result := _errors.duplicate()
	_errors.clear()
	_mutex.unlock()
	return result


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	var text := rationale if not rationale.is_empty() else code
	_mutex.lock()
	_errors.append("%s (%s:%d, %s)" % [text, file.get_file(), line, function])
	_mutex.unlock()
