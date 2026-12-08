class_name Voice
extends RefCounted
## Voix off enregistrées : cherche le fichier audio d'une réplique ou d'une
## page de texte, en .ogg, .wav ou .mp3.
##
## Rangement : assets/voix/<dialogue>/<réplique>.<ext>
##   ex. assets/voix/moussa_rencontre/alerte.wav
## Pages de texte : assets/voix/<texte>/page_<n>.<ext>
##   ex. assets/voix/introduction/page_1.wav
## Tant qu'un fichier manque, la réplique reste muette (texte seul).

const ROOT := "res://assets/voix"
const EXTENSIONS := ["ogg", "wav", "mp3"]


## Renvoie le son de `folder/name` (sans extension) ou null s'il n'existe pas.
static func find(root: String, folder: String, name: String) -> AudioStream:
	for extension: String in EXTENSIONS:
		var path := root.path_join(folder).path_join("%s.%s" % [name, extension])
		if ResourceLoader.exists(path):
			return load(path) as AudioStream
	return null
