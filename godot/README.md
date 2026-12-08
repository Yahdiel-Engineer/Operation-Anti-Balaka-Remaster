# Opération Anti-Balaka — version Godot

**Chapitre 1 — La fuite** (en construction). Aujourd'hui jouable : menu
principal, introduction, puis le village dévasté où Stanley rencontre le
Capitaine Moussa Mbichi, reçoit un AK-47 et affronte les premiers Revenants
du général Willy Malo.

Moteur : **Godot 4.7.2** (gratuit, version portable dans `../tools/godot/`).

## Lancer

Depuis la racine du dépôt :

- **Jouer** : double-clic sur `jouer.bat`
- **Ouvrir l'éditeur Godot** : double-clic sur `editeur.bat`
- **Tests** (sans fenêtre) :
  ```
  tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path godot --fixed-fps 60 res://tests/test_runner.tscn
  tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path godot --fixed-fps 60 res://tests/e2e_flow.tscn
  ```
  Le premier lance 44 tests ciblés. Le second joue le parcours complet avec les
  vrais changements de scène : menu → nouvelle partie → introduction → village
  → mort et reprise → fin du chapitre → menu → Continuer. Les deux échouent à la
  moindre erreur de script (`tests/error_catcher.gd`), même si les vérifications
  passent. `res://tests/quit_check.tscn` vérifie que quitter le jeu ne laisse
  aucun son en mémoire (la sortie ne doit contenir ni « leaked » ni
  « still in use »).
- **Recomposer la musique** (après avoir modifié `tools/generate_music.gd`) :
  ```
  tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tools/generate_music.gd
  ```
  (ajouter `-- intro_radio combat` pour ne refaire que ces morceaux).
- **Textes des voix off** (après avoir modifié un dialogue ou un texte) :
  ```
  tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tools/voice_script.gd
  ```

## Commandes

| Action      | Clavier / souris               | Manette Xbox | Manette PlayStation |
|-------------|--------------------------------|--------------|---------------------|
| Se déplacer | ZQSD (WASD sur clavier QWERTY) | Stick gauche | Stick gauche        |
| Regarder    | Souris (ou flèches)            | Stick droit  | Stick droit         |
| Tirer       | Clic gauche                    | RT           | R2                  |
| Recharger   | R                              | X            | Carré               |
| Parler      | E                              | X (face à quelqu'un) | Carré (face à quelqu'un) |
| Sauter      | Espace                         | A            | Croix               |
| Courir      | Maj                            | L3           | L3                  |
| Pause       | Échap                          | Start        | Options             |
| Valider (menus, dialogues) | Entrée / Espace | A         | Croix               |
| Retour (menus) | Échap                       | B            | Rond                |

Les touches affichées à l'écran (et le tableau du menu pause) s'adaptent
automatiquement : clavier, manette Xbox, ou manette PlayStation (DualSense,
DualShock), reconnue à son nom. Les **Options** (menu principal ou pause)
règlent la sensibilité souris et manette, l'axe vertical inversé, les volumes
(général, musique, effets) et le plein écran ; elles sont enregistrées dans
`user://options.cfg`.

## Personnages, musique et voix

- **Personnages** : `assets/personnages/` reçoit les modèles et animations
  Mixamo (voir `assets/personnages/LISEZMOI.md` pour la liste exacte et les
  réglages de téléchargement). `scripts/character_model.gd` les charge, les met
  à l'échelle et réunit les animations ; sans fichiers, le modèle provisoire
  reste affiché.
- **Musique et ambiance** : générées par `tools/generate_music.gd` dans
  `assets/musique/` : `theme` (menu et fin, balafon), `ambiance_village`
  (exploration : pas de musique, mais un village sinistré : feu qui couve,
  braises, charpentes qui cèdent, coups de feu lointains, petits oiseaux,
  grillons, vent), `combat` (percussions, basse pulsée), et une ambiance par
  page de l'introduction : `intro_savane` (cigales, vent), `intro_radio`
  (discours du général dans une radio qui grésille), `intro_dispensaire`
  (nuit, groupe électrogène, horloge, crapauds, chien), `intro_attaque`
  (camions, rafales, feu, cœur qui bat), `intro_route` (aube, mouches, camion
  qui brûle, grognements), `intro_fuite` (pas, souffle, nuit, cri au loin).
  L'autoload `Music` les enchaîne en fondu ; chaque mission choisit ses
  morceaux (clé `music`), chaque page de texte aussi. La musique baisse pendant
  les dialogues (et un peu sous la narration). Pour utiliser de vrais
  enregistrements, il suffit de déposer `theme.ogg` (ou .wav) et les autres à
  la place.

- **Voix off** : `assets/voix/` (voir `assets/voix/LISEZMOI.md`). Seuls le
  narrateur et Moussa parlent : Stanley, c'est le joueur, il choisit ses
  réponses. Le brief pour ElevenLabs (voix à créer, réglages, chaque fichier
  avec son texte) est dans `assets/voix/PROMPT_ELEVENLABS.md` ; `tools/elevenlabs.py`
  génère toutes les voix d'un coup par l'API ElevenLabs, et `tools/voix.py` range les fichiers
  produits. Une réplique ou une page de texte joue sa voix si le fichier
  existe ; le texte suit le rythme de la voix, le personnage ne gesticule que
  pendant qu'il parle, et une page lue passe seule à la suivante.

## Comment le jeu est organisé

```
Menu principal ──Nouvelle partie / Continuer──▶ Story (déroulé du chapitre)
                                                   │
             data/chapitres/chapitre1.json : liste des étapes
                                                   │
      ┌────────────────────────────┬──────────────┴───────────┐
  étape « text »               étape « zone »             fin du chapitre
  text_screen.tscn             zone.tscn                  → menu principal
  (data/textes/*.json)         (data/missions/*.json)
```

- **Story** (`autoload/story.gd`) enchaîne les étapes avec un fondu au noir et
  **sauvegarde automatiquement au début de chaque étape** (`user://sauvegarde.json`).
  Une étape peut aussi avoir des **points de sauvegarde** en cours de route
  (action `checkpoint` dans un dialogue) : dans le village, juste après la
  rencontre avec Moussa. Mourir, ou « Continuer » depuis le menu, reprend au
  dernier point de sauvegarde, avec l'arme, l'objectif et les ennemis en cours.
  Les choix faits depuis sont annulés.
- **Une zone** (`scenes/zone.tscn` + `scripts/zone.gd`) lit sa **mission** :
  la carte, Stanley armé ou non, les personnages et leurs dialogues, les vagues
  d'ennemis et les objectifs. Aucun texte d'histoire n'est écrit dans le code.

```
godot/
├── project.godot
├── autoload/                 scripts globaux, toujours chargés
│   ├── game_input.gd         commandes clavier / souris / manette, noms des boutons
│   ├── game_state.gd         drapeaux de l'histoire (choix du joueur), objectif
│   ├── settings.gd           options du joueur
│   ├── sfx.gd                bruitages (générés par le code pour l'instant)
│   ├── music.gd              musique : un morceau par ambiance, fondus enchaînés
│   └── story.gd              chapitre, étapes, fondus, sauvegarde
├── scenes/
│   ├── main_menu.tscn        menu principal (le village tourne en fond)
│   ├── text_screen.tscn      écrans de texte de l'histoire
│   ├── zone.tscn             zone jouable : carte + Stanley + interface
│   ├── player.tscn           Stanley (caméra, AK-47)
│   ├── revenant.tscn         ennemi (modèle provisoire)
│   └── ally.tscn             personnage avec qui parler (modèle provisoire)
├── scripts/
│   ├── zone.gd               applique la mission, réagit aux actions des dialogues
│   ├── level.gd              construit la carte en 3D depuis le fichier texte
│   ├── player.gd             déplacement, tir, interaction, santé
│   ├── revenant.gd           IA : errer → poursuivre → frapper
│   ├── ally.gd               personnage avec qui parler
│   ├── hud.gd                santé, munitions, objectif, viseur, messages
│   ├── dialogue_box.gd       dialogues à choix (lit les JSON)
│   ├── pause_menu.gd         menu pause
│   ├── options_menu.gd       panneau d'options (menu principal et pause)
│   ├── main_menu.gd          menu principal
│   ├── text_screen.gd        pages de texte en fondu
│   ├── character_model.gd    personnage animé Mixamo (ou modèle provisoire)
│   └── ui.gd                 styles communs des menus (couleurs, boutons)
├── assets/
│   ├── personnages/               modèles Mixamo (revenant/, moussa/)
│   └── musique/                   theme, ambiance_village, combat, intro_*
├── tools/generate_music.gd   compositeur des musiques
├── data/
│   ├── chapitres/chapitre1.json   les étapes du chapitre, dans l'ordre
│   ├── textes/*.json              pages des écrans de texte
│   ├── missions/*.json            une mission par zone
│   ├── levels/*.txt               cartes (un caractère = une case de 2 m)
│   └── dialogues/*.json           répliques et choix
└── tests/                    tests ciblés, parcours complet, captures d'écran
```

## Écrire l'histoire sans coder

- **Ajouter une étape au chapitre** : une ligne dans `data/chapitres/chapitre1.json`,
  de type `text` (avec un fichier de pages) ou `zone` (avec une mission).
- **Un écran de texte** (`data/textes/*.json`) : une liste de pages
  `{"title": "…", "text": "…"}`.
- **Une carte** (`data/levels/*.txt`) : `#` mur, `H` case, `B` case brûlée,
  `T` arbre, `c` caisse, `.` sol. Toute autre lettre est un **repère** utilisé
  par la mission : `P` départ de Stanley, `M` Moussa, `R` Revenants…
- **Une mission** (`data/missions/*.json`) :
  - `level` : la carte ; `armed` : Stanley commence armé ou non ;
  - `start_objective` : premier objectif affiché ;
  - `music` : morceaux d'exploration et de combat (`explore`, `combat`) ;
  - `characters` : pour chaque repère, le nom, le grade et les **règles de
    dialogue**. La première règle dont le drapeau `if` est vrai l'emporte ;
  - `waves` : vagues d'ennemis (repère, objectif avec `{killed}` / `{total}`,
    et ce qui se passe quand la vague est éliminée) ;
  - `end_message` : titre affiché à la fin de la zone.
- **Un dialogue** (`data/dialogues/*.json`) : chaque nœud a `speaker` et
  `text`, puis `next` (nœud suivant ou `"end"`) ou `choices`. `set` retient un
  choix du joueur (ex. `"confiance_moussa": 1`) et `action` déclenche un
  événement : `give_weapon`, `spawn:<vague>`, `checkpoint`, `end_zone`
  (ou une liste de plusieurs, ex. `["spawn:revenants", "checkpoint"]`).

Les tests vérifient qu'aucun lien n'est cassé : dialogue introuvable, réplique
qui mène nulle part, repère absent de la carte, action inconnue.

## Couches de collision

| Couche | Valeur | Contenu |
|--------|--------|---------|
| 1      | 1      | Décor (murs, cases, arbres, sol) |
| 2      | 2      | Joueur |
| 3      | 4      | Ennemis |
| 4      | 8      | Personnages avec qui on peut parler |

## Ce qui est provisoire

- Tant que les fichiers Mixamo ne sont pas déposés, les personnages restent
  en formes simples.
- Les bruitages sont synthétisés par le code (`sfx.gd`), comme la musique.
- Pas encore de dispensaire, de route de brousse, de soldats de Malo ni de
  carte de la RCA (voir `docs/GDD.md`, plan du Chapitre 1).
