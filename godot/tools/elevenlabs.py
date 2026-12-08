"""Génère toutes les voix off du jeu avec ElevenLabs, d'un coup, et les range dans le jeu.

Préparation (une seule fois) :
  1. Sur elevenlabs.io : Developers > API Keys > Create API Key.
  2. Colle la clé dans le fichier  elevenlabs_cle.txt  à la racine du projet
     (ce fichier reste sur ton ordinateur : il n'est jamais envoyé sur GitHub).
     Ou bien : variable d'environnement ELEVENLABS_API_KEY.

Commandes (depuis la racine du projet) :
  python godot/tools/elevenlabs.py credits               crédits restants, et ce qu'il faut pour tout générer
  python godot/tools/elevenlabs.py apercus               3 essais de chaque voix (Voice Design), à écouter
  python godot/tools/elevenlabs.py garder moussa 2       garde l'essai n°2 comme voix de Moussa
  python godot/tools/elevenlabs.py utiliser moussa "Nom" ou une voix déjà dans ton compte (nom ou ID)
  python godot/tools/elevenlabs.py generer               génère les répliques qui manquent et les range dans le jeu
  python godot/tools/elevenlabs.py generer --essai       montre ce qui serait généré, sans rien dépenser
  python godot/tools/elevenlabs.py generer moussa_rencontre/alerte --refaire   refaire une réplique

Voix : « narrateur » et « moussa ». Les fichiers bruts vont dans enregistrements/<partie>/,
puis l'outil voix.py les nettoie (silences, volume) et les range dans godot/assets/voix/.
Les textes viennent de godot/assets/voix/voix_off.json, régénéré automatiquement à
partir des dialogues du jeu (comme le brief PROMPT_ELEVENLABS.md).
"""
import argparse
import base64
import glob
import json
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

TOOLS = os.path.dirname(os.path.abspath(__file__))
GODOT = os.path.dirname(TOOLS)
ROOT = os.path.dirname(GODOT)
LINES_FILE = os.path.join(GODOT, "assets", "voix", "voix_off.json")
KEY_FILE = os.path.join(ROOT, "elevenlabs_cle.txt")
API = os.environ.get("ELEVENLABS_API_URL", "https://api.elevenlabs.io").rstrip("/")
MODEL = "eleven_v3"              # accepte les balises audio ([shouts], [whispers]…)
DESIGN_MODEL = "eleven_ttv_v3"   # Voice Design
FORMAT = "mp3_44100_128"
TAGS = re.compile(r"\[[^\]]*\]\s*")

sys.path.insert(0, TOOLS)
import voix  # noqa: E402  (nettoyage et rangement des fichiers)


# --- Réglages locaux -----------------------------------------------------------

def api_key() -> str:
    key = os.environ.get("ELEVENLABS_API_KEY", "").strip()
    if not key and os.path.exists(KEY_FILE):
        key = open(KEY_FILE, encoding="utf-8-sig").read().strip()
    if not key:
        sys.exit("Pas de clé API ElevenLabs.\n"
                 "  1. Sur elevenlabs.io : Developers > API Keys > Create API Key.\n"
                 "  2. Colle-la seule dans le fichier : %s\n"
                 "Ne l'envoie à personne (ni dans une discussion) : elle donne accès à ton compte." % KEY_FILE)
    return key


def choices_file(raw: str) -> str:
    return os.path.join(raw, "voix_choisies.json")


def load_choices(raw: str) -> dict:
    path = choices_file(raw)
    return json.load(open(path, encoding="utf-8")) if os.path.exists(path) else {}


def save_choices(raw: str, choices: dict) -> None:
    os.makedirs(raw, exist_ok=True)
    json.dump(choices, open(choices_file(raw), "w", encoding="utf-8"), ensure_ascii=False, indent=2)


# --- Les répliques ----------------------------------------------------------------

def refresh_lines() -> None:
    """Régénère voix_off.json (et le brief) à partir des dialogues, si Godot est là."""
    found = glob.glob(os.path.join(ROOT, "tools", "godot", "Godot_*_console.exe"))
    if not found:
        return
    result = subprocess.run([found[0], "--headless", "--path", GODOT, "--script", "res://tools/voice_script.gd"],
                            capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=180)
    if result.returncode != 0 or not os.path.exists(LINES_FILE):
        print("Attention : textes non régénérés, j'utilise la dernière version de voix_off.json.")


def load_lines() -> dict:
    if not os.path.exists(LINES_FILE):
        sys.exit("Fichier introuvable : %s (lancer tools/voice_script.gd)." % LINES_FILE)
    return json.load(open(LINES_FILE, encoding="utf-8"))


def voice_keys(data: dict) -> dict:
    """{"narrateur": "Narrateur", "moussa": "Moussa Mbichi"}"""
    return {voice["key"]: speaker for speaker, voice in data["voices"].items()}


def selected_lines(data: dict, wanted: list) -> list:
    """[(partie, réplique, qui parle, texte)] dans l'ordre de l'histoire, filtrées."""
    known = {}
    result = []
    for part in data["parts"]:
        for line in part["lines"]:
            known.setdefault(part["name"], set()).add(line["file"])
            if not wanted or part["name"] in wanted or "%s/%s" % (part["name"], line["file"]) in wanted:
                result.append((part["name"], line["file"], part["speaker"], line["text"]))
    for item in wanted:
        section, _, name = item.partition("/")
        if section not in known or (name and name not in known[section]):
            sys.exit("Inconnu : « %s ». Parties : %s" % (item, ", ".join(known)))
    return result


def for_model(text: str, model: str) -> str:
    """Les balises audio ne marchent qu'avec Eleven v3 et suivants : sinon on les retire."""
    return text if re.match(r"eleven_v[3-9]", model) else TAGS.sub("", text).strip()


# --- API ElevenLabs ------------------------------------------------------------------

def call(method: str, path: str, body=None, query=None, raw=False, optional=False):
    """Appel à l'API. `optional` : en cas de refus, renvoie None au lieu d'arrêter."""
    url = API + path + ("?" + urllib.parse.urlencode(query) if query else "")
    data = json.dumps(body).encode("utf-8") if body is not None else None
    headers = {"xi-api-key": api_key(), "Content-Type": "application/json"}
    for attempt in range(4):
        request = urllib.request.Request(url, data=data, method=method, headers=headers)
        try:
            with urllib.request.urlopen(request, timeout=180) as response:
                content = response.read()
            return content if raw else json.loads(content.decode("utf-8"))
        except urllib.error.HTTPError as error:
            if error.code in (409, 429, 500, 502, 503) and attempt < 3:
                time.sleep(3 * (attempt + 1))  # occupé : on patiente puis on réessaie
                continue
            if optional:
                return None
            explain(error)
        except urllib.error.URLError as error:
            sys.exit("Impossible de joindre ElevenLabs (%s). Vérifie ta connexion internet." % error.reason)


def explain(error: urllib.error.HTTPError) -> None:
    body = error.read().decode("utf-8", errors="replace")
    message = body
    try:
        detail = json.loads(body).get("detail", body)
        if isinstance(detail, dict):
            message = detail.get("message") or detail.get("status") or str(detail)
        elif isinstance(detail, list):
            message = "; ".join(str(item.get("msg", item)) for item in detail)
        else:
            message = str(detail)
    except (ValueError, AttributeError):
        pass
    hint = {
        401: "Clé API refusée : vérifie elevenlabs_cle.txt (clé complète, et droits « Text to Speech » et « Voices »).",
        402: "Plus assez de crédits ou abonnement insuffisant pour cette demande.",
        403: "Accès refusé : la clé n'a pas le droit de faire ça (vérifie ses permissions).",
        404: "Introuvable : la voix choisie a peut-être été supprimée de ton compte.",
        429: "Trop de demandes à la fois : réessaie dans une minute.",
    }.get(error.code, "")
    lower = message.lower()
    if "quota" in lower:
        hint = "Plus assez de crédits ElevenLabs pour ce mois."
    elif "paid plan" in lower:
        hint = ("Réservé aux abonnements payants d'ElevenLabs. Crée plutôt la voix sur le site (Voice Design,"
                " puis « Save »), et indique-la à l'outil :\n"
                "  python godot/tools/elevenlabs.py utiliser <narrateur|moussa> \"nom de la voix\"")
    elif "missing the permission" in lower:
        permission = re.search(r"permission (\w+)", message)
        hint = ("Il manque un droit à la clé API%s. Sur elevenlabs.io : API Keys > modifier la clé (ou en créer"
                " une nouvelle) en autorisant ce droit." % (" (« %s »)" % permission.group(1) if permission else ""))
    sys.exit("ElevenLabs a refusé la demande (erreur %d) : %s\n%s" % (error.code, message[:400], hint))


def remaining_credits():
    """(restants, limite, abonnement), ou None si la clé n'a pas le droit de lire l'abonnement."""
    info = call("GET", "/v1/user/subscription", optional=True)
    if info is None:
        return None
    limit = int(info.get("character_limit", 0))
    used = int(info.get("character_count", 0))
    return limit - used, limit, info.get("tier", "?")


NO_CREDIT_READ = ("Crédits restants inconnus : la clé n'a pas le droit « User : Read » (facultatif ;"
                  " les crédits restent visibles sur elevenlabs.io).")


# --- Commandes -----------------------------------------------------------------------

def cmd_credits(args) -> None:
    data = load_lines()
    missing = [line for line in selected_lines(data, []) if not os.path.exists(raw_path(args, line))]
    needed = sum(len(for_model(line[3], args.modele)) for line in missing)
    print("Répliques à générer : %d (%d caractères, soit environ %d crédits)." % (len(missing), needed, needed))
    credits = remaining_credits()
    if credits is None:
        print(NO_CREDIT_READ)
        return
    left, limit, tier = credits
    print("Abonnement « %s » : %d crédits restants sur %d." % (tier, left, limit))
    print("Ça passe." if left >= needed else "Pas assez de crédits pour tout générer d'un coup.")


def cmd_previews(args) -> None:
    data = load_lines()
    keys = voice_keys(data)
    targets = [args.voix] if args.voix else sorted(keys, key=lambda key: key != "narrateur")
    folder = os.path.join(args.enregistrements, "apercus")
    os.makedirs(folder, exist_ok=True)
    index_path = os.path.join(folder, "apercus.json")
    index = json.load(open(index_path, encoding="utf-8")) if os.path.exists(index_path) else {}
    for key in targets:
        if key not in keys:
            sys.exit("Voix inconnue : « %s » (au choix : %s)." % (key, ", ".join(keys)))
        voice = data["voices"][keys[key]]
        print("Création de 3 essais pour la voix « %s »…" % key)
        result = call("POST", "/v1/text-to-voice/design", query={"output_format": FORMAT},
                      body={"voice_description": voice["design"], "model_id": DESIGN_MODEL, "text": voice["preview"]})
        index[key] = []
        for i, preview in enumerate(result.get("previews", [])[:3], start=1):
            path = os.path.join(folder, "%s_%d.mp3" % (key, i))
            open(path, "wb").write(base64.b64decode(preview["audio_base_64"]))
            index[key].append(preview["generated_voice_id"])
            print("  essai %d : %s" % (i, path))
    json.dump(index, open(index_path, "w", encoding="utf-8"), indent=2)
    print("\nÉcoute les essais, puis garde le meilleur, par exemple :")
    print("  python godot/tools/elevenlabs.py garder %s 2" % targets[0])


def cmd_keep(args) -> None:
    data = load_lines()
    keys = voice_keys(data)
    if args.voix not in keys:
        sys.exit("Voix inconnue : « %s » (au choix : %s)." % (args.voix, ", ".join(keys)))
    index_path = os.path.join(args.enregistrements, "apercus", "apercus.json")
    index = json.load(open(index_path, encoding="utf-8")) if os.path.exists(index_path) else {}
    previews = index.get(args.voix, [])
    if not 1 <= args.numero <= len(previews):
        sys.exit("Pas d'essai n°%d pour « %s » : lance d'abord  python godot/tools/elevenlabs.py apercus %s"
                 % (args.numero, args.voix, args.voix))
    speaker = keys[args.voix]
    name = "Anti-Balaka - %s" % speaker
    result = call("POST", "/v1/text-to-voice", body={
        "voice_name": name, "voice_description": data["voices"][speaker]["design"],
        "generated_voice_id": previews[args.numero - 1]})
    choices = load_choices(args.enregistrements)
    choices[args.voix] = {"voice_id": result["voice_id"], "name": name}
    save_choices(args.enregistrements, choices)
    print("Voix « %s » enregistrée dans ton compte ElevenLabs (%s) et choisie pour le jeu." % (args.voix, name))


def cmd_use(args) -> None:
    data = load_lines()
    keys = voice_keys(data)
    if args.voix not in keys:
        sys.exit("Voix inconnue : « %s » (au choix : %s)." % (args.voix, ", ".join(keys)))
    found = call("GET", "/v2/voices", query={"search": args.nom, "page_size": 100}).get("voices", [])
    match = [v for v in found if v.get("voice_id") == args.nom or v.get("name", "").lower() == args.nom.lower()]
    if not match:
        found = found or call("GET", "/v2/voices", query={"page_size": 100}).get("voices", [])
        names = ", ".join("« %s »" % v.get("name") for v in found[:20]) or "aucune"
        sys.exit("Aucune voix nommée « %s » dans ton compte. Voix disponibles : %s" % (args.nom, names))
    choices = load_choices(args.enregistrements)
    choices[args.voix] = {"voice_id": match[0]["voice_id"], "name": match[0].get("name", "")}
    save_choices(args.enregistrements, choices)
    print("Voix « %s » : %s." % (args.voix, match[0].get("name", match[0]["voice_id"])))


def raw_path(args, line: tuple) -> str:
    return os.path.join(args.enregistrements, line[0], line[1] + ".mp3")


def cmd_generate(args) -> None:
    refresh_lines()
    data = load_lines()
    keys = voice_keys(data)
    lines = selected_lines(data, args.repliques)
    todo = [line for line in lines if args.refaire or not os.path.exists(raw_path(args, line))]
    needed = sum(len(for_model(line[3], args.modele)) for line in todo)
    print("%d réplique(s) à générer (%d déjà faites), %d caractères." % (len(todo), len(lines) - len(todo), needed))
    for section, name, speaker, text in todo:
        print("  %s/%s.mp3  [%s]  %s" % (section, name, speaker, for_model(text, args.modele)[:60]))
    if args.essai:
        print("\nEssai seulement : rien n'a été envoyé à ElevenLabs.")
        return
    choices = load_choices(args.enregistrements)
    by_speaker = {speaker: key for key, speaker in keys.items()}
    missing_voices = sorted({by_speaker[line[2]] for line in todo if by_speaker[line[2]] not in choices})
    if missing_voices:
        sys.exit("\nVoix pas encore choisie : %s. D'abord :\n"
                 "  python godot/tools/elevenlabs.py apercus      (puis : garder <voix> <numéro>)\n"
                 "  ou : python godot/tools/elevenlabs.py utiliser <voix> \"nom d'une voix de ton compte\""
                 % ", ".join(missing_voices))
    if todo:
        credits = remaining_credits()
        if credits is None:
            print("\n" + NO_CREDIT_READ + " C'est parti.\n")
        elif credits[0] < needed:
            sys.exit("\nPas assez de crédits : il en faut environ %d, il en reste %d." % (needed, credits[0]))
        else:
            print("\nCrédits restants : %d. C'est parti.\n" % credits[0])
    for i, (section, name, speaker, text) in enumerate(todo, start=1):
        voice_id = choices[by_speaker[speaker]]["voice_id"]
        audio = call("POST", "/v1/text-to-speech/%s" % voice_id, query={"output_format": FORMAT}, raw=True, body={
            "text": for_model(text, args.modele), "model_id": args.modele,
            "voice_settings": {"stability": args.stabilite}})
        path = raw_path(args, (section, name))
        os.makedirs(os.path.dirname(path), exist_ok=True)
        open(path, "wb").write(audio)
        print("  [%d/%d] %s/%s.mp3" % (i, len(todo), section, name))
    # Nettoyage (silences, volume) et rangement dans le jeu, partie par partie
    print("\nRangement dans le jeu :")
    tidy = argparse.Namespace(tts=True, grave_moussa=args.grave_moussa, essai=False, sortie=args.sortie)
    ok = True
    for section in dict.fromkeys(line[0] for line in lines):
        folder = os.path.join(args.enregistrements, section)
        if os.path.isdir(folder):
            ok = voix.from_folder(folder, section, tidy) and ok
    print("Terminé : lance le jeu pour écouter." if ok else "Terminé, avec des problèmes (voir plus haut).")


def main() -> None:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8")  # accents lisibles dans la console Windows
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--enregistrements", default=os.path.join(ROOT, "enregistrements"),
                        help="dossier des fichiers bruts (par défaut enregistrements/)")
    parser.add_argument("--sortie", default=voix.VOIX, help="dossier des voix du jeu (par défaut godot/assets/voix)")
    parser.add_argument("--modele", default=MODEL, help="modèle ElevenLabs (par défaut %s)" % MODEL)
    commands = parser.add_subparsers(dest="commande", required=True)
    commands.add_parser("credits", help="crédits restants et crédits nécessaires")
    previews = commands.add_parser("apercus", help="3 essais de chaque voix à écouter (Voice Design)")
    previews.add_argument("voix", nargs="?", help="narrateur ou moussa (par défaut : les deux)")
    keep = commands.add_parser("garder", help="garder un essai comme voix du jeu")
    keep.add_argument("voix")
    keep.add_argument("numero", type=int)
    use = commands.add_parser("utiliser", help="utiliser une voix déjà dans ton compte")
    use.add_argument("voix")
    use.add_argument("nom", help="nom ou ID de la voix")
    generate = commands.add_parser("generer", help="générer les répliques et les ranger dans le jeu")
    generate.add_argument("repliques", nargs="*", help="parties ou répliques (ex. moussa_fin, moussa_rencontre/alerte)")
    generate.add_argument("--refaire", action="store_true", help="refaire même les répliques déjà générées")
    generate.add_argument("--essai", action="store_true", help="montrer ce qui serait généré, sans rien envoyer")
    generate.add_argument("--stabilite", type=float, default=0.5, help="0 = créatif, 0.5 = naturel, 1 = stable")
    generate.add_argument("--grave-moussa", type=float, default=1.0, help="voix de Moussa plus grave (ex. 0.94)")
    args = parser.parse_args()
    {"credits": cmd_credits, "apercus": cmd_previews, "garder": cmd_keep, "utiliser": cmd_use,
     "generer": cmd_generate}[args.commande](args)


if __name__ == "__main__":
    main()
