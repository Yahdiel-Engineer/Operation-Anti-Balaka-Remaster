# Voix off d'« Opération Anti-Balaka » — brief pour ElevenLabs

> Généré automatiquement par `godot/tools/voice_script.gd` à partir des textes du jeu :
> ne pas modifier à la main, relancer l'outil après chaque changement de dialogue.

## 1. La mission

Produire les voix off d'un jeu vidéo en **français** : **24 fichiers audio**, un par réplique,
rangés dans **6 dossiers**, chacun sous un nom précis (liste complète en partie 5).

Règles pour chaque fichier :
- dire **uniquement le texte de la réplique** : jamais le titre, le numéro ni le nom du fichier ;
- les mots entre crochets (`[shouts]`, `[whispers]`, `[sighs]`, `[angry]`) sont des **balises audio**
  d'Eleven v3 : elles indiquent le jeu et ne se prononcent pas. Les laisser dans le texte collé ;
- les « ... » sont des silences, des hésitations : les respecter ;
- **une réplique = un fichier**, sans musique, sans bruitage, sans ambiance : le jeu ajoute
  lui-même les sons (feu, vent, radio, cris) ;
- son propre, sans écho ni bruit de fond, en MP3 (ou WAV) 44,1 kHz ;
- **toujours la même voix** pour un même personnage, du premier au dernier fichier ;
- nom de fichier : celui indiqué (ex. `alerte.mp3`), dans le dossier indiqué (ex. `moussa_rencontre/`).

## 2. L'histoire, pour trouver le ton

République centrafricaine, de nos jours. Le général **Willy Malo**, ancien officier d'élite, se dit
sauveur de la nation ; ses hommes brûlent les villages. Pire : ses soldats tombés au combat se
relèvent, devenus des **Revenants**. **Stanley Ndingbe**, étudiant en médecine, a fui son dispensaire
attaqué ; c'est le joueur, et il **ne parle jamais** (aucune voix à créer pour lui). Il rencontre
le capitaine **Moussa Mbichi**, ancien officier de Malo qui a déserté.

Ambiance : réalisme de guerre et horreur surnaturelle. Le ton est grave et sobre, jamais exagéré,
jamais comique. Les personnages sont épuisés et ont peur, mais ils tiennent bon.

## 3. Les voix à créer (Voice Design)

Créer chaque voix une fois dans **Voice Design**, l'enregistrer dans « My Voices », puis s'en
servir pour tous ses fichiers.

### Narrateur

Utilisée pour l'introduction (`introduction/`) et la fin (`a_suivre/`).

Description à coller dans Voice Design (en anglais, la langue qu'il comprend le mieux) :
```
Deep, warm male voice in his fifties. Calm documentary narrator speaking French with a light Central African accent. Slow, measured pace, grave and sober tone, never theatrical. Clean studio recording, no background noise.
```
En français : Voix d'homme grave et chaleureuse, la cinquantaine. Narrateur de documentaire, calme, qui parle français avec un léger accent d'Afrique centrale. Rythme lent et posé, ton grave et sobre, jamais théâtral. Enregistrement studio propre, sans bruit de fond.

Texte d'aperçu (pour écouter la voix avant de la garder) :
```
République centrafricaine. Au cœur de l'Afrique, un pays de savanes et de forêts, traversé de pistes de terre rouge. Depuis des années, il vit au rythme des coups de force et des rébellions. Et ce sont toujours les villages qui paient le prix des ambitions de quelques-uns.
```

### Moussa Mbichi

Utilisée pour tous les dialogues (`moussa_…/`).

Description à coller dans Voice Design (en anglais, la langue qu'il comprend le mieux) :
```
Central African man in his fifties, former army captain, speaking French with a Central African accent. Deep, slightly hoarse voice, tired and wary, who can turn commanding and sharp. Natural, grounded delivery, no exaggeration. Clean studio recording, no background noise.
```
En français : Homme centrafricain d'une cinquantaine d'années, ancien capitaine de l'armée, qui parle français avec l'accent d'Afrique centrale. Voix grave, un peu rauque, fatiguée et méfiante, qui peut devenir autoritaire et tranchante. Jeu naturel, sans exagération. Enregistrement studio propre, sans bruit de fond.

Texte d'aperçu (pour écouter la voix avant de la garder) :
```
Pas un geste ! ... Montre tes mains. ... Une blouse de médecin, pas d'arme. Tu n'as pas la tête d'un homme de Malo. Tu cherches des survivants ? Tu arrives trop tard. Les hommes du général Willy Malo sont passés il y a trois jours. Ils ont tout brûlé.
```

### Stanley Ndingbe

Aucune voix : c'est le joueur, il ne parle pas.

## 4. Réglages

- **Modèle** : Eleven v3 (ou un modèle plus récent qui accepte les balises audio). Langue : français.
- **Stabilité** : « Natural » ; « Creative » pour les répliques criées si le cri manque de force.
- Générer plusieurs fois si une prise sonne faux (accent qui change, mot mal dit) et garder la plus naturelle.
- Une seule réplique à la fois dans la zone de texte.

## 5. Les fichiers à produire (24)

### Dossier `introduction/` — voix : Narrateur — 7 fichiers

L'ouverture du jeu : des pages de texte sur fond noir, chacune avec son ambiance sonore (savane, radio, nuit, attaque…). Un fichier par page, en commençant par le titre de la page. Laisser respirer les phrases : on écoute une histoire.

**01 · `introduction/page_1.mp3`** — ton : narration, posé
```
République centrafricaine. Au cœur de l'Afrique, un pays de savanes et de forêts, traversé de pistes de terre rouge. Depuis des années, il vit au rythme des coups de force et des rébellions. Et ce sont toujours les villages qui paient le prix des ambitions de quelques-uns.
```

**02 · `introduction/page_2.mp3`** — ton : narration, posé
```
Le général Willy Malo. Ancien officier d'élite, il s'est proclamé sauveur de la nation. Chaque soir, sa voix passe à la radio : il promet l'ordre, la paix, la fin des rebelles. Mais là où ses hommes passent, il ne reste que des cendres.
```

**03 · `introduction/page_3.mp3`** — ton : narration, posé
```
Stanley Ndingbe. Étudiant en médecine, il a quitté la capitale pour soigner les malades d'un petit dispensaire de province. Des fièvres, des blessures, des nuits trop courtes. Il croyait que la guerre ne viendrait jamais jusque-là.
```

**04 · `introduction/page_4.mp3`** — ton : narration, posé
```
La nuit de l'attaque. Les camions sont arrivés après minuit. Des rafales, des cris, puis le feu. Caché dans la réserve de médicaments, Stanley a attendu que les tirs s'éloignent. Puis il a pris une trousse de soins et s'est enfui dans la brousse.
```

**05 · `introduction/page_5.mp3`** — ton : narration, posé
```
La route de brousse. À l'aube, sur la piste, un camion de Malo finissait de brûler. Autour, des soldats morts, encore en uniforme. Puis l'un d'eux a bougé. Un autre s'est relevé. Leurs yeux brillaient d'une lueur qui n'avait plus rien d'humain.
```

**06 · `introduction/page_6.mp3`** — ton : narration, posé
```
Trois jours. Depuis, Stanley marche. Il évite les routes, dort caché dans les hautes herbes, boit l'eau des marigots. La nuit, il les entend rôder. Il ne sait plus s'il fuit les hommes de Malo... ou ce qu'ils sont devenus.
```

**07 · `introduction/page_7.mp3`** — ton : narration, posé
```
Chapitre 1, La fuite. Au troisième jour, Stanley atteint un village au bord de la piste. Une fumée noire monte encore des toits. Le silence y est total.
```

### Dossier `moussa_rencontre/` — voix : Moussa Mbichi — 9 fichiers

Moussa surprend Stanley dans le village brûlé, le met en joue, puis lui raconte ce qu'il a vu et lui confie une arme. Certaines répliques sont des réponses à ce que le joueur vient de choisir : une seule est jouée dans la partie, mais il faut les enregistrer toutes.

**08 · `moussa_rencontre/alerte.mp3`** — ton : crie, autoritaire
```
[shouts] Pas un geste ! ... Montre tes mains. ... Une blouse de médecin, pas d'arme. Tu n'as pas la tête d'un homme de Malo.
```

**09 · `moussa_rencontre/village.mp3`** — ton : abattu, la voix basse
```
[sighs] Tu cherches des survivants ? Tu arrives trop tard. Les hommes du général Willy Malo sont passés il y a trois jours. Ils ont tout brûlé.
```

**10 · `moussa_rencontre/releves.mp3`** — ton : calme, posé
```
Mais ce n'est pas le pire. Les soldats tombés pendant l'attaque... je les ai vus se relever cette nuit.
```

**11 · `moussa_rencontre/sceptique.mp3`** — ton : calme, posé
(répond au joueur, qui vient de dire : « Je les ai vus aussi… mais c'est impossible. J'ai étudié la médecine : les morts ne se relèvent pas. »)
```
Moi aussi, je refusais d'y croire. J'ai servi six ans sous Malo. J'ai déserté quand j'ai compris ce qu'il fabriquait.
```

**12 · `moussa_rencontre/temoin.mp3`** — ton : calme, posé
(répond au joueur, qui vient de dire : « Je les ai vus aussi. Sur la piste, il y a trois jours. »)
```
Alors tu sais. J'ai servi six ans sous Malo. J'ai déserté quand j'ai compris ce qu'il fabriquait.
```

**13 · `moussa_rencontre/danger.mp3`** — ton : chuchoté, tendu
```
[whispers] Écoute... Tu les entends ? Des Revenants. Ils rôdent entre les cases.
```

**14 · `moussa_rencontre/arme.mp3`** — ton : calme, posé
```
Tiens. Une kalachnikov. Elle appartenait à un soldat de Malo... il n'en a plus besoin. Tu sais t'en servir ?
```

**15 · `moussa_rencontre/medecin.mp3`** — ton : en colère, dur
(répond au joueur, qui vient de dire : « Je suis médecin, pas soldat. »)
```
[angry] Ici, ce soir, il n'y a plus de médecins ni de soldats. Seulement des vivants... et les autres.
```

**16 · `moussa_rencontre/epreuve.mp3`** — ton : calme, posé
```
Si tu veux mon aide, prouve-moi que tu sais te battre. Débarrasse le village de ces choses, et je te dirai tout ce que je sais sur Malo.
```

### Dossier `moussa_attente/` — voix : Moussa Mbichi — 1 fichier

Pendant le combat, si le joueur revient lui parler : Moussa le presse, les Revenants rôdent tout près.

**17 · `moussa_attente/attente.mp3`** — ton : crie, autoritaire
```
[shouts] Ils sont encore là. Je les entends grogner derrière les cases. Garde tes distances : ils frappent fort quand ils t'attrapent.
```

### Dossier `moussa_apres_combat/` — voix : Moussa Mbichi — 5 fichiers

Après le combat. Moussa est impressionné, puis révèle ce qu'il sait sur le général Malo.

**18 · `moussa_apres_combat/retour.mp3`** — ton : calme, posé
```
Tu es encore debout... Peu d'hommes peuvent en dire autant.
```

**19 · `moussa_apres_combat/laboratoires.mp3`** — ton : en colère, dur
```
[angry] Tu as vu leurs uniformes ? Des soldats de Malo. Tués au combat, puis ramenés. Il a construit des laboratoires quelque part dans la jungle.
```

**20 · `moussa_apres_combat/awa.mp3`** — ton : calme, posé
```
Une femme a réussi à pirater ses systèmes : Awa Mboko. Elle sait où sont les laboratoires.
```

**21 · `moussa_apres_combat/jungle.mp3`** — ton : calme, posé
(répond au joueur, qui vient de dire : « Où est-elle ? »)
```
Cachée dans la jungle, au sud. On part à l'aube. Repose-toi, docteur.
```

**22 · `moussa_apres_combat/pourquoi.mp3`** — ton : abattu, la voix basse
(répond au joueur, qui vient de dire : « Pourquoi tu m'aides, au juste ? »)
```
[sighs] Parce que j'ai obéi trop longtemps. On part à l'aube : Awa Mboko nous attend dans la jungle.
```

### Dossier `moussa_fin/` — voix : Moussa Mbichi — 1 fichier

La nuit tombe, la discussion est finie. Moussa, fatigué, conseille de dormir.

**23 · `moussa_fin/repos.mp3`** — ton : calme, posé
```
Dors un peu. La route de la jungle sera longue.
```

### Dossier `a_suivre/` — voix : Narrateur — 1 fichier

La fin de la démo, sur fond noir. Un fichier par page, titre compris. Le dernier fichier est un remerciement : un peu plus chaleureux.

**24 · `a_suivre/page_1.mp3`** — ton : narration, posé
```
À l'aube. Stanley et le Capitaine Moussa Mbichi quittent le village et prennent la route du sud. Quelque part dans la jungle, Awa Mboko détient les preuves des expériences de Malo.
```

## 6. Livraison

Ranger les fichiers dans le dossier `enregistrements/` à la racine du projet, avec cette arborescence :
```
enregistrements/
├── introduction/         page_1.mp3, page_2.mp3, page_3.mp3, page_4.mp3, page_5.mp3, page_6.mp3, page_7.mp3
├── moussa_rencontre/     alerte.mp3, village.mp3, releves.mp3, sceptique.mp3, temoin.mp3, danger.mp3, arme.mp3, medecin.mp3, epreuve.mp3
├── moussa_attente/       attente.mp3
├── moussa_apres_combat/  retour.mp3, laboratoires.mp3, awa.mp3, jungle.mp3, pourquoi.mp3
├── moussa_fin/           repos.mp3
├── a_suivre/             page_1.mp3
```
Puis, depuis la racine du projet, cette commande nettoie les fichiers (silences au début et à
la fin, volume égalisé) et les range dans le jeu (`godot/assets/voix/`) :
```
python godot/tools/voix.py enregistrements --tts
```
Si les fichiers gardent les noms donnés par ElevenLabs, ça marche aussi, à condition de les avoir
générés **dans l'ordre de cette liste** et de supprimer les prises ratées.

## 7. Ou tout automatiquement (API ElevenLabs)

Tout ce brief peut être exécuté d'un coup par `godot/tools/elevenlabs.py` : il crée les voix,
génère chaque fichier avec son texte et ses balises, vérifie les crédits avant, et range tout
dans le jeu. Mode d'emploi : `godot/assets/voix/LISEZMOI.md`.

---
24 fichiers, 3439 caractères à générer en tout (environ autant de crédits ElevenLabs, hors nouvelles prises).
