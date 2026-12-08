extends SceneTree
## Écrit le brief des voix off pour ElevenLabs (assets/voix/PROMPT_ELEVENLABS.md)
## à partir des dialogues et des textes du chapitre, dans l'ordre de l'histoire,
## et crée les dossiers des voix. Le brief explique tout : l'histoire, les voix à
## créer, les réglages, puis chaque fichier à produire (nom, dossier, ton, texte
## avec ses balises de jeu). Les mêmes données, lisibles par un programme, vont
## dans assets/voix/voix_off.json (utilisé par tools/elevenlabs.py).
## Relancer après chaque modification des dialogues ou des textes :
##   tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tools/voice_script.gd

const VOICE_ROOT := "res://assets/voix"
const OUTPUT := "res://assets/voix/PROMPT_ELEVENLABS.md"
const DATA_OUTPUT := "res://assets/voix/voix_off.json"
## Émotion de chaque animation de Moussa : [ton lisible, balise audio ElevenLabs]
const EMOTIONS := {
	"crie": ["crie, autoritaire", "[shouts]"],
	"colere": ["en colère, dur", "[angry]"],
	"decu": ["abattu, la voix basse", "[sighs]"],
	"parle": ["calme, posé", ""],
}
## Ton lisible d'une balise donnée à la main dans un dialogue ("voice_tags")
const TAG_TONES := {"[whispers]": "chuchoté, tendu", "[shouts]": "crie", "[sighs]": "abattu", "[angry]": "en colère"}
const VOICES := {
	"Narrateur": {
		"key": "narrateur",
		"design":"Deep, warm male voice in his fifties. Calm documentary narrator speaking French with a light Central African accent. Slow, measured pace, grave and sober tone, never theatrical. Clean studio recording, no background noise.",
		"fr": "Voix d'homme grave et chaleureuse, la cinquantaine. Narrateur de documentaire, calme, qui parle français avec un léger accent d'Afrique centrale. Rythme lent et posé, ton grave et sobre, jamais théâtral. Enregistrement studio propre, sans bruit de fond.",
		"used": "l'introduction (`introduction/`) et la fin (`a_suivre/`)",
	},
	"Moussa Mbichi": {
		"key": "moussa",
		"design":"Central African man in his fifties, former army captain, speaking French with a Central African accent. Deep, slightly hoarse voice, tired and wary, who can turn commanding and sharp. Natural, grounded delivery, no exaggeration. Clean studio recording, no background noise.",
		"fr": "Homme centrafricain d'une cinquantaine d'années, ancien capitaine de l'armée, qui parle français avec l'accent d'Afrique centrale. Voix grave, un peu rauque, fatiguée et méfiante, qui peut devenir autoritaire et tranchante. Jeu naturel, sans exagération. Enregistrement studio propre, sans bruit de fond.",
		"used": "tous les dialogues (`moussa_…/`)",
	},
}


func _init() -> void:
	var parts := _parts()
	for part: Dictionary in parts:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(VOICE_ROOT.path_join(part["name"])))
	var out := _brief(parts)
	var file := FileAccess.open(OUTPUT, FileAccess.WRITE)
	file.store_string("\n".join(out) + "\n")
	file = FileAccess.open(DATA_OUTPUT, FileAccess.WRITE)
	file.store_string(JSON.stringify(_data(parts), "\t") + "\n")
	print("Brief écrit : %s (%d fichiers, %d caractères)" % [OUTPUT, _count(parts), _characters(parts)])
	quit()


## Pour tools/elevenlabs.py : les voix (description, texte d'aperçu) et, partie
## par partie, chaque fichier avec le texte à envoyer (balises comprises) et le
## texte affiché dans le jeu (pour vérifier que tout est à jour).
func _data(parts: Array) -> Dictionary:
	var voices := {}
	for speaker: String in VOICES:
		voices[speaker] = {"key": VOICES[speaker]["key"], "design": VOICES[speaker]["design"], "preview": _preview(parts, speaker)}
	var exported: Array = []
	for part: Dictionary in parts:
		var lines: Array = []
		for line: Dictionary in part["lines"]:
			lines.append({"file": line["file"], "text": _spoken(line), "source": line["text"]})
		exported.append({"name": part["name"], "speaker": part["speaker"], "lines": lines})
	return {"voices": voices, "parts": exported}


# --- Ce qu'il faut enregistrer -----------------------------------------------------

## Les parties, dans l'ordre de l'histoire :
## [{name, speaker, about, lines: [{file, tone, tags, text, after}]}]
func _parts() -> Array:
	var parts: Array = []
	var chapter: Dictionary = _json("res://data/chapitres/chapitre1.json")
	for step: Dictionary in chapter.get("steps", []):
		if step.get("type") == "text":
			parts.append(_text_part(step.get("text", "")))
		elif step.get("type") == "zone":
			var mission: Dictionary = _json(step.get("mission", ""))
			var seen := {}
			for marker: String in mission.get("characters", {}):
				# Les règles vont de la fin vers le début de l'histoire : on les inverse
				var rules: Array = mission["characters"][marker].get("dialogues", []).duplicate()
				rules.reverse()
				for rule: Dictionary in rules:
					var id: String = rule.get("dialogue", "")
					if not seen.has(id):
						seen[id] = true
						parts.append(_dialogue_part(id))
	return parts


func _text_part(path: String) -> Dictionary:
	var lines: Array = []
	var pages: Array = _json(path).get("pages", [])
	for i in pages.size():
		var page: Dictionary = pages[i]
		if not page.get("narration", true):
			continue  # page lue en silence (ex. « Fin de la démo »)
		lines.append({"file": "page_%d" % (i + 1), "tone": "narration, posé", "tags": "",
				"text": "%s. %s" % [page.get("title", ""), page.get("text", "")], "after": ""})
	var name := path.get_file().get_basename()
	return {"name": name, "speaker": "Narrateur", "lines": lines, "about": _about(name)}


func _dialogue_part(id: String) -> Dictionary:
	var nodes: Dictionary = _json("res://data/dialogues/%s.json" % id).get("nodes", {})
	var answers := {}  # nœud → réponse du joueur qui y mène (seulement si on n'y arrive que par elle)
	var follows := {}  # nœuds qui suivent directement une autre réplique
	for node_id: String in nodes:
		var node: Dictionary = nodes[node_id]
		follows[node.get("next", "")] = true
		for choice: Dictionary in node.get("choices", []):
			answers[choice.get("next", "")] = str(choice.get("text", ""))
	for node_id: String in follows:
		answers.erase(node_id)
	var lines: Array = []
	var speaker := ""
	for node_id: String in nodes:
		var node: Dictionary = nodes[node_id]
		if node.get("speaker", "") == "Stanley":
			continue  # Stanley ne parle pas : le joueur choisit ses réponses
		speaker = node.get("speaker", speaker)
		var emotion: Array = EMOTIONS.get(node.get("anim", "parle"), EMOTIONS["parle"])
		var tags: String = node.get("voice_tags", emotion[1])
		var tone: String = TAG_TONES.get(tags, emotion[0]) if node.has("voice_tags") else emotion[0]
		lines.append({"file": node_id, "tone": tone, "tags": tags,
				"text": str(node.get("text", "")), "after": answers.get(node_id, "")})
	return {"name": id, "speaker": speaker, "lines": lines, "about": _about(id)}


func _about(id: String) -> String:
	match id:
		"introduction":
			return "L'ouverture du jeu : des pages de texte sur fond noir, chacune avec son ambiance sonore (savane, radio, nuit, attaque…). Un fichier par page, en commençant par le titre de la page. Laisser respirer les phrases : on écoute une histoire."
		"a_suivre":
			return "La fin de la démo, sur fond noir. Un fichier par page, titre compris. Le dernier fichier est un remerciement : un peu plus chaleureux."
		"moussa_rencontre":
			return "Moussa surprend Stanley dans le village brûlé, le met en joue, puis lui raconte ce qu'il a vu et lui confie une arme. Certaines répliques sont des réponses à ce que le joueur vient de choisir : une seule est jouée dans la partie, mais il faut les enregistrer toutes."
		"moussa_attente":
			return "Pendant le combat, si le joueur revient lui parler : Moussa le presse, les Revenants rôdent tout près."
		"moussa_apres_combat":
			return "Après le combat. Moussa est impressionné, puis révèle ce qu'il sait sur le général Malo."
		"moussa_fin":
			return "La nuit tombe, la discussion est finie. Moussa, fatigué, conseille de dormir."
	return ""


# --- Le brief ----------------------------------------------------------------------

func _brief(parts: Array) -> PackedStringArray:
	var out := PackedStringArray()
	var total := _count(parts)
	out.append("# Voix off d'« Opération Anti-Balaka » — brief pour ElevenLabs\n")
	out.append("> Généré automatiquement par `godot/tools/voice_script.gd` à partir des textes du jeu :")
	out.append("> ne pas modifier à la main, relancer l'outil après chaque changement de dialogue.\n")

	out.append("## 1. La mission\n")
	out.append("Produire les voix off d'un jeu vidéo en **français** : **%d fichiers audio**, un par réplique," % total)
	out.append("rangés dans **%d dossiers**, chacun sous un nom précis (liste complète en partie 5).\n" % parts.size())
	out.append("Règles pour chaque fichier :")
	out.append("- dire **uniquement le texte de la réplique** : jamais le titre, le numéro ni le nom du fichier ;")
	out.append("- les mots entre crochets (`[shouts]`, `[whispers]`, `[sighs]`, `[angry]`) sont des **balises audio**")
	out.append("  d'Eleven v3 : elles indiquent le jeu et ne se prononcent pas. Les laisser dans le texte collé ;")
	out.append("- les « ... » sont des silences, des hésitations : les respecter ;")
	out.append("- **une réplique = un fichier**, sans musique, sans bruitage, sans ambiance : le jeu ajoute")
	out.append("  lui-même les sons (feu, vent, radio, cris) ;")
	out.append("- son propre, sans écho ni bruit de fond, en MP3 (ou WAV) 44,1 kHz ;")
	out.append("- **toujours la même voix** pour un même personnage, du premier au dernier fichier ;")
	out.append("- nom de fichier : celui indiqué (ex. `alerte.mp3`), dans le dossier indiqué (ex. `moussa_rencontre/`).\n")

	out.append("## 2. L'histoire, pour trouver le ton\n")
	out.append("République centrafricaine, de nos jours. Le général **Willy Malo**, ancien officier d'élite, se dit")
	out.append("sauveur de la nation ; ses hommes brûlent les villages. Pire : ses soldats tombés au combat se")
	out.append("relèvent, devenus des **Revenants**. **Stanley Ndingbe**, étudiant en médecine, a fui son dispensaire")
	out.append("attaqué ; c'est le joueur, et il **ne parle jamais** (aucune voix à créer pour lui). Il rencontre")
	out.append("le capitaine **Moussa Mbichi**, ancien officier de Malo qui a déserté.\n")
	out.append("Ambiance : réalisme de guerre et horreur surnaturelle. Le ton est grave et sobre, jamais exagéré,")
	out.append("jamais comique. Les personnages sont épuisés et ont peur, mais ils tiennent bon.\n")

	out.append("## 3. Les voix à créer (Voice Design)\n")
	out.append("Créer chaque voix une fois dans **Voice Design**, l'enregistrer dans « My Voices », puis s'en")
	out.append("servir pour tous ses fichiers.\n")
	for speaker: String in VOICES:
		var voice: Dictionary = VOICES[speaker]
		out.append("### %s\n" % speaker)
		out.append("Utilisée pour %s.\n" % voice["used"])
		out.append("Description à coller dans Voice Design (en anglais, la langue qu'il comprend le mieux) :")
		out.append("```\n%s\n```" % voice["design"])
		out.append("En français : %s\n" % voice["fr"])
		out.append("Texte d'aperçu (pour écouter la voix avant de la garder) :")
		out.append("```\n%s\n```\n" % _preview(parts, speaker))
	out.append("### Stanley Ndingbe\n")
	out.append("Aucune voix : c'est le joueur, il ne parle pas.\n")

	out.append("## 4. Réglages\n")
	out.append("- **Modèle** : Eleven v3 (ou un modèle plus récent qui accepte les balises audio). Langue : français.")
	out.append("- **Stabilité** : « Natural » ; « Creative » pour les répliques criées si le cri manque de force.")
	out.append("- Générer plusieurs fois si une prise sonne faux (accent qui change, mot mal dit) et garder la plus naturelle.")
	out.append("- Une seule réplique à la fois dans la zone de texte.\n")

	out.append("## 5. Les fichiers à produire (%d)\n" % total)
	var number := 0
	for part: Dictionary in parts:
		var lines: Array = part["lines"]
		out.append("### Dossier `%s/` — voix : %s — %d fichier%s\n" % [part["name"], part["speaker"], lines.size(), "s" if lines.size() > 1 else ""])
		out.append("%s\n" % part["about"])
		for line: Dictionary in lines:
			number += 1
			out.append("**%02d · `%s/%s.mp3`** — ton : %s" % [number, part["name"], line["file"], line["tone"]])
			if not (line["after"] as String).is_empty():
				out.append("(répond au joueur, qui vient de dire : « %s »)" % line["after"])
			out.append("```\n%s\n```\n" % _spoken(line))

	out.append("## 6. Livraison\n")
	out.append("Ranger les fichiers dans le dossier `enregistrements/` à la racine du projet, avec cette arborescence :")
	out.append("```")
	out.append("enregistrements/")
	for part: Dictionary in parts:
		var names := PackedStringArray()
		for line: Dictionary in part["lines"]:
			names.append(line["file"] + ".mp3")
		out.append("├── %s %s" % [(part["name"] + "/").rpad(21), ", ".join(names)])
	out.append("```")
	out.append("Puis, depuis la racine du projet, cette commande nettoie les fichiers (silences au début et à")
	out.append("la fin, volume égalisé) et les range dans le jeu (`godot/assets/voix/`) :")
	out.append("```\npython godot/tools/voix.py enregistrements --tts\n```")
	out.append("Si les fichiers gardent les noms donnés par ElevenLabs, ça marche aussi, à condition de les avoir")
	out.append("générés **dans l'ordre de cette liste** et de supprimer les prises ratées.\n")
	out.append("## 7. Ou tout automatiquement (API ElevenLabs)\n")
	out.append("Tout ce brief peut être exécuté d'un coup par `godot/tools/elevenlabs.py` : il crée les voix,")
	out.append("génère chaque fichier avec son texte et ses balises, vérifie les crédits avant, et range tout")
	out.append("dans le jeu. Mode d'emploi : `godot/assets/voix/LISEZMOI.md`.\n")
	out.append("---\n%d fichiers, %d caractères à générer en tout (environ autant de crédits ElevenLabs, hors nouvelles prises)." % [total, _characters(parts)])
	return out


## Texte tel qu'il faut le coller : balise audio, puis la réplique sur une ligne,
## avec une ponctuation simple (« ... » plutôt que « … », pas de tiret long).
func _spoken(line: Dictionary) -> String:
	var text: String = (line["text"] as String).replace("\n", " ").replace("…", "...").replace(" — ", ", ").replace("—", ", ").strip_edges()
	var tags: String = line["tags"]
	return text if tags.is_empty() else "%s %s" % [tags, text]


## Texte d'aperçu d'une voix (100 à 1000 caractères) : ses premières répliques.
func _preview(parts: Array, speaker: String) -> String:
	var text := ""
	for part: Dictionary in parts:
		if part["speaker"] != speaker:
			continue
		for line: Dictionary in part["lines"]:
			if text.length() >= 160:
				return text.strip_edges()
			var spoken: String = (line["text"] as String).replace("\n", " ").replace("…", "...").replace(" — ", ", ")
			text += spoken + " "
	return text.strip_edges()


func _count(parts: Array) -> int:
	var total := 0
	for part: Dictionary in parts:
		total += (part["lines"] as Array).size()
	return total


func _characters(parts: Array) -> int:
	var total := 0
	for part: Dictionary in parts:
		for line: Dictionary in part["lines"]:
			total += _spoken(line).length()
	return total


func _json(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}
