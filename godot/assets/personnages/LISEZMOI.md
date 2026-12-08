# Personnages (Mixamo)

Le jeu charge automatiquement les personnages placés ici. Tant qu'un fichier
manque, le personnage garde son modèle provisoire (formes simples) : le jeu
marche avec ou sans ces fichiers.

## Ce que le jeu utilise aujourd'hui

Le lien entre les fichiers et les animations du jeu se règle dans le nœud
`Visual/Model` de chaque scène (`scenes/revenant.tscn`, `scenes/ally.tscn`,
`scenes/dancer.tscn`), propriété **animations**. On peut le modifier dans
l'éditeur Godot (Inspecteur) ou directement dans le fichier `.tscn`.

### Revenant — `revenant/Not So Scary Zombie Pack/`

| Dans le jeu | Fichier(s) | Remarque |
|-------------|------------|----------|
| modèle      | `Warzombie F Pedroso.fbx` | zombie en uniforme militaire |
| `idle`      | `zombie idle`, `zombie idle (3)`, `zombie scratch idle` | une variante au hasard |
| `marche`    | `walking` | remise sur place, pas calés sur la vitesse |
| `course`    | `zombie running` | remise sur place, pas calés sur la vitesse |
| `attaque`   | `zombie punching`, `zombie headbutt`, `zombie attack` | une au hasard à chaque coup |
| `touche`    | `zombie reaction hit`, `zombie reaction hit (2)` | coup reçu |
| `releve`    | `zombie stand up` | les Revenants se relèvent du sol en apparaissant |
| `mort`      | `zombie stand up`, joué **à l'envers** | il s'effondre |

### Danse de fin — `revenant/Thriller Part 1.fbx`

Le Warzombie qui danse Thriller, à droite de la page « Fin de la démo »
(`data/textes/a_suivre.json`, `"dancer": true`).

### Moussa — `moussa/`

| Dans le jeu | Fichier(s) | Réplique qui l'utilise |
|-------------|------------|------------------------|
| modèle      | `moussa.fbx` | — |
| `idle`      | `Idle` | au repos, ou quand Stanley parle |
| `parle`     | `Talking`, `Talking (1)` | réplique normale |
| `crie`      | `Yelling` | « Pas un geste ! » |
| `colere`    | `Angry` | quand il parle de Malo |
| `decu`      | `Disappointed` | le village brûlé, « j'ai obéi trop longtemps » |

Le dialogue choisit l'animation avec `"anim"` dans chaque réplique
(`data/dialogues/*.json`).

Le modèle actuel (novembre 2026) : un homme en tenue tactique sombre, casquette
et lunettes de soleil. Pour changer de personnage, télécharge-le sur Mixamo
(Format FBX Binary, Pose T-pose) et enregistre-le sous le même nom
`moussa.fbx` : les animations ci-dessus fonctionneront avec lui sans les
retélécharger.

### Fichiers présents mais pas utilisés

`moussa/` : `Defeated.fbx` et `Taunt.fbx` (même personnage que Moussa, avec sa peau :
lourds pour rien), `Dying.fbx`, `Unarmed Walk Forward.fbx`.
`revenant/` : `Warzombie F Pedroso.fbx` (doublon de celui du pack),
`Zombie Idle.fbx` et `Zombie Idle (1).fbx` (faits pour le personnage de Moussa,
pas pour le Warzombie).
Dans le pack : `walking (2)`, `zombie agonizing`, `zombie idle (2)` et `(4)`,
`zombie kicking` et `(2)`, `zombie punching (2)`, `zombie stand up (2)` et
`(3)`, `zombie stumbling`, `zombie transition` et `(2)`, `zombie turn`.

## Télécharger un nouveau personnage

Sur mixamo.com, pour **chaque** fichier : Format **FBX Binary (.fbx)**,
Frames per Second **30**, Keyframe Reduction **none**.

- Le personnage seul (aucune animation sélectionnée) : Pose **T-pose**.
- Chaque animation : Skin **Without Skin** (plus léger), **In Place** coché
  quand la case existe. Si on l'oublie, le jeu remet l'animation sur place
  tout seul.

## Vérifier

- `tools/inspect_models.gd` liste chaque fichier : squelette, taille,
  animations, et si l'animation fait avancer le personnage.
- Les tests « personnages » contrôlent que chaque modèle se charge, a toutes
  ses animations, une taille humaine, et que les Revenants se relèvent.

## Taille et droits

- Le dossier pèse environ 200 Mo, dont environ 85 Mo de textures que Godot a
  extraites des fichiers. Aucun fichier ne dépasse la limite de GitHub (100 Mo).
  Supprimer les fichiers inutilisés ci-dessus allégerait le dépôt.
- Les personnages et animations Mixamo sont gratuits pour un jeu, même vendu,
  mais on ne doit pas les redistribuer seuls : garder le dépôt privé, ou les
  retirer de l'historique avant de le rendre public.
