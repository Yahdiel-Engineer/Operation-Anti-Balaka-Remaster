# Voix off

Le jeu joue automatiquement les voix rangées ici. Une réplique sans fichier
reste muette : on peut avancer petit à petit.

- **Les textes à faire dire** : `PROMPT_ELEVENLABS.md` (même dossier), le brief
  complet pour ElevenLabs. Il contient l'histoire, les deux voix à créer, les
  réglages, puis chaque fichier à produire : son dossier, son nom, son ton, et
  son texte avec les balises de jeu (`[shouts]`, `[whispers]`…). Il est généré à
  partir des dialogues et des textes du jeu. Après une modification, relancer :
  `tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tools/voice_script.gd`
- **Où vont les voix** : un dossier par partie, un fichier par réplique, par
  exemple `moussa_rencontre/alerte.wav` ou `introduction/page_1.wav`. L'outil
  `voix.py` les range tout seul (voir plus bas).
- **Qui parle** : le **narrateur** (introduction, fin) et **Moussa Mbichi**.
  Stanley ne parle jamais : c'est le joueur, il choisit ses réponses à l'écran.

## Avec ElevenLabs, tout automatique (conseillé)

L'outil `godot/tools/elevenlabs.py` fait tout le brief d'un coup grâce à l'API
ElevenLabs : il crée les voix, génère chaque réplique avec son ton, vérifie
d'abord qu'il reste assez de crédits, et range tout dans le jeu.

**Une seule fois : la clé API**
1. Sur elevenlabs.io (connecté à ton compte) : *Developers* → *API Keys* →
   *Create API Key*. Si on te propose de limiter ses droits, coche au moins
   *Text to Speech*, *Voices* (lecture et écriture), *Voice Generation* et
   *User* (lecture).
2. Crée le fichier `elevenlabs_cle.txt` à la racine du projet (à côté de
   `jouer.bat`) et colle la clé dedans, seule. Ce fichier ne quitte pas ton
   ordinateur (il est exclu de GitHub). **Ne donne ta clé à personne**, même
   pas dans une discussion : elle donne accès à ton compte et à tes crédits.

**Ensuite, depuis la racine du projet** :
```
python godot/tools/elevenlabs.py credits             (crédits restants / nécessaires)
python godot/tools/elevenlabs.py apercus             (3 essais de chaque voix, dans enregistrements/apercus/)
python godot/tools/elevenlabs.py garder narrateur 2  (après écoute : garde l'essai n°2)
python godot/tools/elevenlabs.py garder moussa 1
python godot/tools/elevenlabs.py generer --essai     (ce qui va être généré, sans rien dépenser)
python godot/tools/elevenlabs.py generer             (génère tout et range dans le jeu)
```
- Une voix déjà dans ton compte (créée sur le site, ou prise dans la *Voice
  Library*) : `python godot/tools/elevenlabs.py utiliser moussa "Nom de la voix"`.
- **Offre gratuite** : ElevenLabs refuse `apercus` et `garder` (créer une voix
  par l'API est réservé aux abonnements payants). Crée alors les deux voix sur
  le site : *Voices* → *Voice Design*, colle la description et le texte
  d'aperçu de la partie 3 du brief, génère, écoute, puis *Save* (par exemple
  « Anti-Balaka Narrateur » et « Anti-Balaka Moussa »). Ensuite `utiliser`,
  puis `generer`. Sur l'offre gratuite, les voix ne doivent pas servir à un
  usage commercial et ElevenLabs demande d'être cité.
- Le droit « User : Read » de la clé est facultatif : sans lui, l'outil ne
  peut pas vérifier les crédits restants avant de générer.
- Les répliques déjà générées ne sont pas refaites (pas de crédits gaspillés).
  Pour en refaire une : `generer moussa_rencontre/alerte --refaire`.
- Le brief et les textes sont mis à jour automatiquement à partir des
  dialogues avant chaque génération.
- Options : `--stabilite 0` (plus expressif) à `1` (plus stable), `--grave-moussa 0.94`.

## Avec ElevenLabs, à la main sur le site

ElevenLabs transforme un texte en fichier audio ; il ne crée pas les dossiers
lui-même. Le brief `PROMPT_ELEVENLABS.md` dit exactement quoi produire, et
l'outil `voix.py` range tout dans le jeu.

1. **Créer les deux voix** dans *Voice Design* (partie 3 du brief : la
   description à coller et un texte d'aperçu), puis les garder dans *My Voices*.
2. **Une réplique à la fois** dans *Text to Speech* : choisir la voix, le modèle
   Eleven v3, coller le texte du bloc (balises comprises), générer, télécharger.
3. **Enregistre le fichier** dans `enregistrements/<partie>/` à la racine du
   projet, par exemple `enregistrements/moussa_rencontre/alerte.mp3`. Pour les
   noms, au choix :
   - le nom indiqué dans le brief (`alerte.mp3`, `village.mp3`…) : on peut
     alors faire une partie seulement, ou refaire une seule réplique ;
   - ou garder les noms donnés par ElevenLabs, à condition d'avoir généré
     **dans l'ordre du brief** et d'avoir supprimé les prises ratées.
4. **Ranger dans le jeu** (depuis la racine du projet) :
   ```
   python godot/tools/voix.py enregistrements --tts --essai     (vérifier, sans rien écrire)
   python godot/tools/voix.py enregistrements --tts             (tout ranger)
   python godot/tools/voix.py enregistrements/moussa_fin --tts  (une seule partie)
   ```
   Option `--grave-moussa 0.94` : voix de Moussa un peu plus grave.
5. **Lance le jeu** : les voix sont prises en compte tout de suite.

Commence par une partie courte (`moussa_fin`, une seule phrase) pour régler
la voix, puis l'introduction.

## Avec ta propre voix (au micro)

Un enregistrement par partie, dans n'importe quel format (téléphone, PC…) :
lis les phrases dans l'ordre du brief (sans les balises entre crochets) en laissant **2 secondes de silence**
entre chaque, puis :
```
python godot/tools/voix.py enregistrements/moussa_rencontre.m4a moussa_rencontre --grave-moussa 0.94
python godot/tools/voix.py reprise.m4a moussa_rencontre/alerte     (refaire une seule phrase)
```
L'outil découpe les phrases grâce aux silences et vérifie qu'il en trouve le
bon nombre (sinon il dit quoi régler : `--seuil`, `--silence`).
Conseils de prise : une pièce calme (rideaux, couvertures = moins d'écho),
micro à 20–30 cm de la bouche, toujours à la même distance.

## Ce que fait l'outil `godot/tools/voix.py`

Pour chaque réplique, il :
1. convertit le fichier (grâce à ffmpeg, dans `tools/ffmpeg/`) ;
2. retire les silences au début et à la fin (ou découpe un long enregistrement) ;
3. nettoie le son : coupe des graves du micro, réduction du bruit de fond
   (sauf avec `--tts`, inutile pour une voix de synthèse), voix de Moussa un
   peu plus grave si on le demande, volume égalisé ;
4. range le résultat sous le bon nom dans `assets/voix/<partie>/`.

## Ce que fait le jeu avec les voix

Les voix passent par la piste audio « Voix » (réglable dans les Options), qui
leur applique un traitement de studio, sans toucher aux fichiers : coupe des
graves, présence, compression, un peu d'espace (réverbération légère),
limiteur.

- **Dialogues** : le texte s'écrit au rythme de la voix, Moussa gesticule tant
  qu'il parle, et la musique s'efface derrière lui.
- **Narration** : chaque page a son ambiance sonore (savane, radio,
  dispensaire, attaque, piste, fuite). La voix commence après un court
  instant, l'ambiance baisse un peu dessous, et la page suivante vient seule
  quand la voix a fini.
