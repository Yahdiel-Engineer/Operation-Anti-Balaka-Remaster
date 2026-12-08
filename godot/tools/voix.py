"""Prépare les voix off du jeu : enregistrements au micro ou fichiers produits
par une voix de synthèse (ElevenLabs).

Deux façons de faire :
  A. Un fichier par réplique (ElevenLabs) : ranger les fichiers produits dans
     enregistrements/<partie>/ ; soit sous le nom de la réplique (alerte.wav),
     soit dans l'ordre du script (01.wav, 02.wav… ou les noms donnés par le
     logiciel, triés par ordre alphabétique).
  B. Un enregistrement par partie, avec environ 2 secondes de silence entre
     chaque phrase : l'outil découpe les phrases grâce aux silences.

Pour chaque réplique, l'outil convertit le fichier (wav, mp3, m4a, ogg, flac…
tout ce que lit ffmpeg), retire les silences au début et à la fin, nettoie le
son (coupe des graves du micro, réduction du bruit de fond, voix de Moussa un
peu plus grave en option), égalise le volume, et range le résultat sous le bon
nom dans godot/assets/voix/<partie>/.

Exemples (depuis la racine du dépôt) :
  python godot/tools/voix.py enregistrements --tts                     (toutes les parties, méthode A)
  python godot/tools/voix.py enregistrements/moussa_rencontre --tts    (une partie, méthode A)
  python godot/tools/voix.py enregistrements/intro.m4a introduction    (méthode B)
  python godot/tools/voix.py alerte_reprise.wav moussa_rencontre/alerte   (refaire une seule phrase)
  python godot/tools/voix.py enregistrements --tts --essai             (vérifie sans rien écrire)

Les répliques attendues viennent des dialogues et des textes du jeu
(godot/data/...), dans l'ordre du brief assets/voix/PROMPT_ELEVENLABS.md.
"""
import argparse
import glob
import json
import math
import os
import re
import struct
import subprocess
import sys
import tempfile
import wave

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
GODOT = os.path.join(ROOT, "godot")
VOIX = os.path.join(GODOT, "assets", "voix")
RATE = 44100


def find_ffmpeg() -> str:
    found = glob.glob(os.path.join(ROOT, "tools", "ffmpeg", "*", "bin", "ffmpeg.exe"))
    return found[0] if found else "ffmpeg"


FFMPEG = find_ffmpeg()


def expected_lines(section: str) -> list:
    """[(nom du fichier, qui parle, texte)] dans l'ordre du script."""
    text_path = os.path.join(GODOT, "data", "textes", section + ".json")
    if os.path.exists(text_path):
        pages = json.load(open(text_path, encoding="utf-8"))["pages"]
        return [("page_%d" % (i + 1), "Narrateur", "%s. %s" % (p.get("title", ""), p.get("text", "")))
                for i, p in enumerate(pages) if p.get("narration", True)]
    dialogue_path = os.path.join(GODOT, "data", "dialogues", section + ".json")
    if not os.path.exists(dialogue_path):
        sys.exit("Partie inconnue : « %s » (ni texte ni dialogue de ce nom)." % section)
    nodes = json.load(open(dialogue_path, encoding="utf-8"))["nodes"]
    lines = []
    for node_id, node in nodes.items():
        speaker = node.get("speaker", "")
        if speaker == "Stanley":
            continue  # Stanley ne parle pas
        lines.append((node_id, speaker, node.get("text", "")))
    return lines


def run(arguments: list) -> str:
    result = subprocess.run([FFMPEG, "-hide_banner", "-nostdin"] + arguments,
                            capture_output=True, text=True, encoding="utf-8", errors="replace")
    if result.returncode != 0:
        sys.exit("ffmpeg a échoué :\n" + result.stderr[-2000:])
    return result.stderr


def detect_phrases(path: str, threshold_db: float, min_silence: float) -> list:
    """Segments de parole [(début, fin)] séparés par des silences."""
    log = run(["-i", path, "-af", "silencedetect=noise=%gdB:d=%g" % (threshold_db, min_silence), "-f", "null", "-"])
    hours, minutes, seconds = re.search(r"Duration: (\d+):(\d+):([\d.]+)", log).groups()
    duration = int(hours) * 3600 + int(minutes) * 60 + float(seconds)
    starts = [float(x) for x in re.findall(r"silence_start: ([\d.]+)", log)]
    ends = [float(x) for x in re.findall(r"silence_end: ([\d.]+)", log)]
    segments = []
    cursor = 0.0
    for i, start in enumerate(starts):
        if start - cursor > 0.25:  # ignore les bruits très courts (souffle, clic)
            segments.append((cursor, start))
        cursor = ends[i] if i < len(ends) else duration
    if duration - cursor > 0.25:
        segments.append((cursor, duration))
    return segments


def is_section(name: str) -> bool:
    return any(os.path.exists(os.path.join(GODOT, "data", kind, name + ".json")) for kind in ("textes", "dialogues"))


def chain(speaker: str, grave_moussa: float, tts: bool) -> str:
    filters = ["highpass=f=80"]  # graves du micro (souffle, chocs)
    if not tts:
        filters.append("afftdn=nf=-25")  # bruit de fond (inutile pour une voix de synthèse)
    if "Moussa" in speaker and abs(grave_moussa - 1.0) > 0.001:
        filters.append("rubberband=pitch=%g:formant=preserved" % grave_moussa)
    filters.append("loudnorm=I=-18:LRA=7:TP=-2")  # volume égalisé
    filters.append("aresample=%d" % RATE)
    return ",".join(filters)


def measure(path: str) -> tuple:
    with wave.open(path) as w:
        frames = w.readframes(w.getnframes())
        samples = struct.unpack("<%dh" % (len(frames) // 2), frames)
        duration = w.getnframes() / w.getframerate()
    peak = max(abs(s) for s in samples) / 32768 if samples else 0
    rms = math.sqrt(sum(s * s for s in samples) / max(1, len(samples))) / 32768
    return duration, 20 * math.log10(max(peak, 1e-9)), 20 * math.log10(max(rms, 1e-9))


AUDIO = (".wav", ".mp3", ".m4a", ".ogg", ".opus", ".flac", ".aac", ".wma", ".webm")
# Silences retirés au début et à la fin d'une réplique (il en reste un tout petit peu)
TRIM = ("silenceremove=start_periods=1:start_threshold=-50dB:start_silence=0.05,areverse,"
        "silenceremove=start_periods=1:start_threshold=-50dB:start_silence=0.15,areverse")


def natural_key(name: str) -> list:
    """« prise 2 » avant « prise 10 » : les nombres sont comparés comme des nombres."""
    return [int(part) if part.isdigit() else part.lower() for part in re.split(r"(\d+)", name)]


def audio_files(folder: str) -> list:
    names = [f for f in os.listdir(folder) if f.lower().endswith(AUDIO) and os.path.isfile(os.path.join(folder, f))]
    return [os.path.join(folder, f) for f in sorted(names, key=natural_key)]


def write_line(source: str, out: str, speaker: str, args, start=None, end=None, trim=False) -> None:
    window = ["-ss", "%.3f" % max(0.0, start - 0.12), "-to", "%.3f" % (end + 0.2)] if start is not None else []
    filters = (TRIM + "," if trim else "") + chain(speaker, args.grave_moussa, args.tts)
    run(["-y"] + window + ["-i", source, "-af", filters, "-ac", "1", "-c:a", "pcm_s16le", out])


def report(out: str, text: str) -> None:
    duration, peak, rms = measure(out)
    print("  %-18s %4.1f s  crête %5.1f dB  moyenne %5.1f dB  « %s »" % (os.path.basename(out), duration, peak, rms, text[:50]))


def from_folder(folder: str, section: str, args) -> bool:
    """Méthode A : un fichier par réplique. Renvoie False si quelque chose ne va pas."""
    lines = expected_lines(section)
    files = audio_files(folder)
    by_name = {os.path.splitext(os.path.basename(f))[0].lower(): f for f in files}
    named = [(line, by_name[line[0].lower()]) for line in lines if line[0].lower() in by_name]
    print("Partie « %s » : %d réplique(s) attendue(s), %d fichier(s) dans %s" % (section, len(lines), len(files), folder))
    if named:  # fichiers nommés comme les répliques (alerte.wav…)
        pairs = named
        missing = [line[0] for line in lines if line[0].lower() not in by_name]
        used = [source for _, source in named]
        unknown = [os.path.basename(f) for f in files if f not in used]
        if missing:
            print("  Pas encore de fichier pour : " + ", ".join(missing))
        if unknown:
            print("  Fichiers ignorés (nom inconnu) : " + ", ".join(unknown))
    else:  # dans l'ordre du script
        if len(files) != len(lines):
            print("  Le nombre ne correspond pas : il faut un fichier par réplique, dans l'ordre du script,"
                  " ou des fichiers nommés comme les répliques (ex. %s.wav)." % lines[0][0])
            return False
        pairs = list(zip(lines, files))
    for (name, speaker, text), source in pairs:
        print("  %-28s -> %s.wav" % (os.path.basename(source), name))
    if args.essai or not pairs:
        return True
    out_folder = os.path.join(args.sortie, section)
    os.makedirs(out_folder, exist_ok=True)
    print()
    for (name, speaker, text), source in pairs:
        out = os.path.join(out_folder, name + ".wav")
        write_line(source, out, speaker, args, trim=True)
        report(out, text)
    print("%d fichier(s) écrit(s) dans %s\n" % (len(pairs), out_folder))
    return True


def from_recording(path: str, section: str, single: str, args) -> bool:
    """Méthode B : un enregistrement découpé grâce aux silences (ou une seule phrase)."""
    lines = expected_lines(section)
    if single:
        lines = [line for line in lines if line[0] == single] or sys.exit("Réplique inconnue : %s/%s" % (section, single))
    with tempfile.TemporaryDirectory() as temp:
        source = os.path.join(temp, "source.wav")
        run(["-y", "-i", path, "-ac", "1", "-ar", str(RATE), "-c:a", "pcm_s16le", source])
        segments = detect_phrases(source, args.seuil, args.silence)
        if single and segments:
            segments = [(segments[0][0], segments[-1][1])]
        print("Partie « %s » : %d phrase(s) attendue(s), %d trouvée(s) dans l'enregistrement."
              % (section + ("/" + single if single else ""), len(lines), len(segments)))
        for i, (start, end) in enumerate(segments):
            print("  %2d. %6.1f s -> %6.1f s  (%4.1f s)  %s" % (i + 1, start, end, end - start, lines[i][0] if i < len(lines) else "?"))
        if len(segments) != len(lines):
            print("\nLe nombre ne correspond pas. Pistes : laisser des silences plus nets entre les phrases,"
                  " ou régler --seuil (ex. -32 si le fond est bruyant) et --silence (ex. 0.7).")
            return False
        if args.essai:
            return True
        out_folder = os.path.join(args.sortie, section)
        os.makedirs(out_folder, exist_ok=True)
        print()
        for (name, speaker, text), (start, end) in zip(lines, segments):
            out = os.path.join(out_folder, name + ".wav")
            write_line(source, out, speaker, args, start, end)
            report(out, text)
        print("\n%d fichier(s) écrit(s) dans %s" % (len(lines), out_folder))
    return True


def main() -> None:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")  # accents lisibles dans la console Windows
        sys.stderr.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("enregistrement", help="un fichier audio, un dossier de répliques, ou le dossier enregistrements/")
    parser.add_argument("partie", nargs="?", help="ex. introduction, moussa_rencontre, ou moussa_rencontre/alerte"
                        " (pour un dossier : son nom, par défaut)")
    parser.add_argument("--tts", action="store_true", help="voix de synthèse (ElevenLabs) : pas de réduction de bruit")
    parser.add_argument("--grave-moussa", type=float, default=1.0, help="hauteur de la voix de Moussa (0.94 = un peu plus grave)")
    parser.add_argument("--seuil", type=float, default=-38.0, help="niveau en dB sous lequel c'est du silence")
    parser.add_argument("--silence", type=float, default=1.0, help="durée minimale d'un silence entre deux phrases (s)")
    parser.add_argument("--sortie", default=VOIX, help="dossier des voix (par défaut godot/assets/voix)")
    parser.add_argument("--essai", action="store_true", help="vérifie et affiche, sans rien écrire")
    args = parser.parse_args()

    source = args.enregistrement.rstrip("/\\")
    if not os.path.exists(source):
        sys.exit("Introuvable : %s" % source)
    ok = True
    if os.path.isdir(source):
        if args.partie:
            jobs = [(source, args.partie.partition("/")[0])]
        elif is_section(os.path.basename(source)):
            jobs = [(source, os.path.basename(source))]
        else:  # dossier qui contient un sous-dossier par partie
            jobs = [(os.path.join(source, d), d) for d in sorted(os.listdir(source))
                    if os.path.isdir(os.path.join(source, d)) and is_section(d)]
            if not jobs:
                sys.exit("Aucun dossier de partie dans %s (attendu : introduction, moussa_rencontre…)." % source)
        for folder, section in jobs:
            if not is_section(section):
                sys.exit("Partie inconnue : « %s »." % section)
            ok = from_folder(folder, section, args) and ok
    else:
        if not args.partie:
            sys.exit("Pour un fichier, préciser la partie (ex. moussa_rencontre).")
        section, _, single = args.partie.partition("/")
        if not is_section(section):
            sys.exit("Partie inconnue : « %s » (ni texte ni dialogue de ce nom)." % section)
        ok = from_recording(source, section, single, args)
    if args.essai and ok:
        print("Essai seulement : rien n'a été écrit.")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
