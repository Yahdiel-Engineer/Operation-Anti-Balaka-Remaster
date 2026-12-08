<div align="center">

# Opération Anti-Balaka — Remaster

**La refonte complète du jeu en 3D sous Godot 4 : un mode histoire, des dialogues à choix, des voix off, une musique générée par le code et le support des manettes.**

![Godot](https://img.shields.io/badge/Godot-4.7-478CBF?style=for-the-badge&logo=godotengine&logoColor=white)
![GDScript](https://img.shields.io/badge/GDScript-355570?style=for-the-badge&logo=godotengine&logoColor=white)
![Python](https://img.shields.io/badge/Python-outils-3776AB?style=for-the-badge&logo=python&logoColor=white)
![Tests](https://img.shields.io/badge/Tests-44_tests_+_parcours_complet-2E7D32?style=for-the-badge)

<img src="docs/screenshots/menu.jpg" alt="Menu principal" width="860">

</div>

---

## L'histoire

Centrafrique. **Stanley Ndingbe**, étudiant en médecine, soigne les malades d'un dispensaire de province quand les hommes du **général Willy Malo** attaquent. Sur la piste, il voit des soldats tombés se relever : Malo expérimente une technologie qui ramène ses morts sous forme de **Revenants**, pour bâtir une armée immortelle.

Stanley doit fuir, survivre et trouver des alliés, à commencer par le **Capitaine Moussa Mbichi**, un déserteur.

<table>
<tr>
<td width="50%"><img src="docs/screenshots/intro-rca.jpg"><br><sub>Introduction narrée : une ambiance sonore par page</sub></td>
<td width="50%"><img src="docs/screenshots/intro-stanley.jpg"><br><sub>Stanley Ndingbe, étudiant en médecine</sub></td>
</tr>
</table>

---

## Du prototype au remaster

Le jeu est né en 2025 comme un FPS en raycasting codé à la main en Pygame ([version originale](https://github.com/Yahdiel-Engineer/Operation-Anti-Balaka)). Le remaster le reprend dans un vrai moteur 3D :

| | Version originale (2025) | Remaster (2026) |
|:--|:--|:--|
| Moteur | Raycasting maison, Python / Pygame | **Godot 4.7**, rendu 3D Forward+ |
| Histoire | 3 missions sans scénario | **Chapitre 1 « La fuite »**, écrit dans un document de game design |
| Personnages | Sprites 2D | Modèles 3D animés, dialogues à choix |
| Son | Effets et musique fournis | **Musique et ambiances générées par le code**, voix off |
| Commandes | Clavier et souris | Clavier, souris, **manettes Xbox et PlayStation** |
| Progression | — | Sauvegarde automatique et points de sauvegarde |
| Qualité | Tests manuels | **44 tests automatisés** et un test de parcours complet |

Le prototype Pygame est conservé à la racine du dépôt comme référence.

---

## Aperçu

<table>
<tr>
<td width="50%"><img src="docs/screenshots/moussa.jpg"><br><sub>Le village dévasté : rencontre avec le Capitaine Moussa Mbichi</sub></td>
<td width="50%"><img src="docs/screenshots/revenant.jpg"><br><sub>Un Revenant du général Malo</sub></td>
</tr>
<tr>
<td><img src="docs/screenshots/revenant-attaque.jpg"><br><sub>Combat à l'AK-47</sub></td>
<td><img src="docs/screenshots/combat.jpg"><br><sub>Vague d'ennemis et objectifs</sub></td>
</tr>
<tr>
<td><img src="docs/screenshots/pause.jpg"><br><sub>Menu pause : les commandes s'adaptent au clavier ou à la manette</sub></td>
<td><img src="docs/screenshots/options.jpg"><br><sub>Options : sensibilité, volumes, plein écran</sub></td>
</tr>
</table>

---

## Ce qui est jouable

**Chapitre 1 — La fuite** (en construction) : menu principal, introduction narrée en 7 pages, puis le village dévasté où Stanley rencontre Moussa, reçoit un AK-47 et affronte les premières vagues de Revenants.

| # | Scène | État |
|:--|:--|:--|
| 0 | Introduction | ✅ fait |
| 1 | Le dispensaire, de nuit (tutoriel, infiltration) | à faire |
| 2 | La route de brousse (première apparition d'un Revenant) | à faire |
| 3 | Le village dévasté (Moussa, premier combat) | ✅ jouable |
| 4 | La carte interactive de la RCA | à faire |

---

## Architecture

Toute l'histoire est **décrite dans des fichiers JSON** : le code ne contient aucun texte de scénario.

```mermaid
flowchart LR
    M[Menu principal] -->|Nouvelle partie / Continuer| S[Story<br/>déroulé du chapitre]
    S -->|étape « text »| T[Écran de texte<br/>data/textes/*.json]
    S -->|étape « zone »| Z[Zone jouable<br/>data/missions/*.json]
    Z --> L[Carte<br/>data/levels/*.txt]
    Z --> D[Dialogues à choix<br/>data/dialogues/*.json]
    Z --> W[Vagues d'ennemis<br/>et objectifs]
    S -.->|sauvegarde auto| SV[(user://sauvegarde.json)]
```

- **Story** enchaîne les étapes avec des fondus et sauvegarde au début de chaque étape ; les dialogues peuvent poser des **points de sauvegarde**.
- **Une carte** est un fichier texte : un caractère par case de 2 m (`#` mur, `H` case, `T` arbre…), avec des repères pour Stanley, Moussa et les ennemis.
- **Les dialogues** gèrent les choix du joueur (`set`) et déclenchent des événements (`give_weapon`, `spawn:<vague>`, `checkpoint`, `end_zone`).
- **Autoloads** : commandes clavier / manette, état de l'histoire, options, bruitages, musique, déroulé du chapitre.
- **Musique** : `tools/generate_music.gd` compose les morceaux (balafon, percussions) et les ambiances (village sinistré, radio qui grésille, nuit au dispensaire…).
- **Voix off** : générées avec l'API ElevenLabs à partir des textes du jeu (`tools/elevenlabs.py`, la clé n'est jamais versionnée).

```
godot/
├── autoload/     commandes, état de l'histoire, options, sons, musique, chapitre
├── scenes/       menu, écrans de texte, zone, joueur, Revenant, allié
├── scripts/      zone, carte 3D, joueur, IA des Revenants, HUD, dialogues, menus
├── data/         chapitres, textes, missions, cartes, dialogues (JSON / texte)
├── assets/       musique, voix off
├── tools/        compositeur de musique, génération des voix
└── tests/        tests ciblés, parcours complet, captures d'écran
docs/GDD.md       document de game design
```

---

## Tests

```bash
# 44 tests ciblés (liens de dialogue, repères de carte, actions inconnues…)
godot --headless --path godot --fixed-fps 60 res://tests/test_runner.tscn
# Parcours complet : menu → introduction → village → mort et reprise → fin → Continuer
godot --headless --path godot --fixed-fps 60 res://tests/e2e_flow.tscn
```

Les deux échouent à la moindre erreur de script. Un troisième test vérifie qu'en quittant le jeu aucun son ne reste en mémoire.

---

## Lancer le jeu

1. Installer **[Godot 4.7](https://godotengine.org/download)** (version standard).
2. Cloner le dépôt, puis ouvrir le dossier `godot/` dans Godot, ou lancer :
   ```bash
   godot --path godot
   ```
   Sous Windows, avec Godot placé dans `tools/godot/`, les raccourcis `jouer.bat` et `editeur.bat` font la même chose.

| Action | Clavier / souris | Manette |
|:--|:--|:--|
| Se déplacer | ZQSD (WASD en QWERTY) | Stick gauche |
| Regarder | Souris | Stick droit |
| Tirer | Clic gauche | RT / R2 |
| Recharger | R | X / Carré |
| Parler | E | X / Carré |
| Sauter · Courir | Espace · Maj | A / Croix · L3 |
| Pause | Échap | Start / Options |

> Les modèles 3D des personnages (Mixamo) ne sont pas inclus dans ce dépôt public, leur licence n'autorisant pas leur redistribution. Sans eux, le jeu affiche des modèles provisoires ; la liste des fichiers à télécharger est dans `godot/assets/personnages/LISEZMOI.md`.

---

<div align="center">

**Bryan Stanley Koyaweda** — [GitHub](https://github.com/Yahdiel-Engineer) · [LinkedIn](https://www.linkedin.com/in/bryan-stanley-koyaweda-785b56265)

</div>
