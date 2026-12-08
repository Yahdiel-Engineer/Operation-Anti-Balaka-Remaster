# Opération Anti-Balaka — Game Design Document

> Document de référence vivant. Il reprend le livrable du 22 mars 2025
> (`22 mars 2025.docx`, titre provisoire de l'époque : *Stanley's Journey*),
> avec les noms de personnages mis à jour. Le .docx reste l'archive d'origine.

## Changements de noms (novembre 2026)

| Ancien nom (docx 2025)  | Nouveau nom             |
|-------------------------|-------------------------|
| Général Wilson Wallot   | **Général Willy Malo**  |
| Capitaine Moussa Pity   | **Capitaine Moussa Mbichi** (prénom : Moussa, nom : Mbichi) |

Tous les autres noms restent inchangés.

## Synopsis

L'histoire suit **Stanley Ndingbe**, un jeune Centrafricain qui voit son pays
sombrer peu à peu dans le chaos. Depuis plusieurs années, des tensions
grandissantes secouent la région, alimentées par des conflits politiques et
l'émergence d'un groupe paramilitaire dirigé par le mystérieux
**général Willy Malo**.

Au départ, ce n'est qu'une guerre civile brutale : villages rasés, peur au
quotidien. Mais Stanley, témoin direct, remarque des choses étranges : des
soldats qu'il avait vus tomber reviennent à la vie, plus agressifs, insensibles
aux balles, animés d'une force surnaturelle.

En enquêtant, il découvre que Malo, loin d'être un simple chef de guerre,
expérimente une technologie interdite qui ramène ses soldats morts sous forme
de créatures incontrôlables, des zombies de guerre. Son but : une armée
immortelle pour imposer son règne absolu sur le pays.

Stanley doit fuir, survivre et arrêter ce cauchemar. Aidé d'une poignée de
résistants, il affronte soldats humains et monstres, tout en découvrant les
secrets de cette technologie.

## Personnages

### Stanley Ndingbe — protagoniste
- **Origine** : ancien étudiant en médecine, forcé de fuir quand la guerre éclate.
- **Personnage muet** : c'est le joueur. Il ne parle jamais à voix haute ; le joueur choisit ses réponses à l'écran.
- **Personnalité** : courageux, intelligent, déterminé, tourmenté par la perte de ses proches.
- **Compétences** : premiers secours, adaptation, armes improvisées.
- **Évolution** : simple survivant au début, il devient peu à peu un leader de la résistance.

### Général Willy Malo — antagoniste principal
- **Origine** : ancien officier d'élite autoproclamé sauveur du pays ; sa soif de pouvoir le pousse à des méthodes inhumaines.
- **Objectif** : utiliser la science pour créer une armée immortelle.
- **Personnalité** : stratège impitoyable, manipulateur, élimine toute opposition.
- **Rôle** : l'ennemi ultime, responsable du fléau ; il garde jalousement le secret de la création des Revenants.

### Capitaine Moussa Mbichi — allié possible
- Ancien militaire qui a déserté après avoir découvert les atrocités de Malo.
- Expérimenté en combat et en stratégie, il peut guider Stanley et fournir des ressources.
- Son aide dépend des choix du joueur (il n'aide pas si ses conditions ne sont pas remplies).

### Awa Mboko — survivante et informatrice
- Jeune hackeuse qui a infiltré certains systèmes de Malo.
- Détient des preuves cruciales sur les expérimentations.
- Son repaire est caché dans la jungle, difficile à trouver.

### Les Soldats Revenants — ennemis
- Anciens soldats ramenés à la vie par la technologie de Malo.
- Conservent des réflexes de combat, donc difficiles à éliminer.
- Certains gardent des souvenirs de leur passé, ce qui les rend imprévisibles.

## Univers

République centrafricaine, monde semi-ouvert découpé en zones :
- **La Capitale ravagée** : ancien centre du pouvoir, champ de ruines et de conflits entre factions.
- **La Jungle mystérieuse** : territoire dense et dangereux, refuge des résistants et des laboratoires secrets.
- **Les Villages dévastés** : témoins des massacres ; certains abritent des survivants.
- **Les Bases de Malo** : très sécurisées, elles renferment les vérités les plus sombres.

Ambiance : entre réalisme militaire et horreur surnaturelle.

## Mécaniques prévues (rappel du livrable 2025)

- **Objectifs** : survivre, explorer et trouver des indices, combattre avec un arsenal limité, recruter des alliés, saboter les laboratoires de Malo.
- **Règles** : ressources rares (armes, munitions, médicaments), histoire qui dépend des choix, mort permanente des alliés, cycle jour/nuit (Revenants plus agressifs la nuit, soldats plus actifs le jour).
- **Gameplay** : exploration semi-ouverte, infiltration, combats mi-tactiques mi-survie, dialogues à choix, fabrication d'objets.
- **Technique** : dialogues des PNJ en JSON, sauvegarde de la progression.

## Chapitre 1 — La fuite (plan validé le 21 novembre 2026)

| # | Scène | Contenu | État |
|---|-------|---------|------|
| 0 | Introduction | 7 pages narrées sur fond noir, une ambiance sonore par page : la Centrafrique, le général Willy Malo à la radio, Stanley au dispensaire, la nuit de l'attaque, les morts qui se relèvent sur la piste, trois jours de fuite, l'arrivée au village. Quand les scènes 1 et 2 seront jouables, les pages 4 à 6 deviendront des transitions plus courtes. | ✅ fait |
| 1 | Le dispensaire, de nuit | Tutoriel. Les hommes de Malo attaquent ; Stanley, sans arme, se cache, prend une trousse de soins et s'enfuit. Infiltration et premiers **soldats de Malo** (humains, tir à distance). | à faire |
| 2 | La route de brousse | Stanley voit des soldats tombés se relever : première apparition d'un Revenant. Fuite, pas de combat. | à faire |
| 3 | Le village dévasté | Rencontre avec Moussa Mbichi, qui donne l'AK-47 à Stanley. Premier combat contre les Revenants. | ✅ jouable (graphismes provisoires) |
| 4 | La carte de la RCA | Moussa explique sur une carte interactive où ils sont et où ils vont (Awa Mboko, la jungle au sud). Fin du chapitre. | à faire |

Ordre de travail : structure du jeu (menu, enchaînement, sauvegarde, options)
✅ → scènes du chapitre 1 une par une → paysages et graphismes.

## Objectifs de la refonte (novembre 2026)

- Un vrai mode histoire.
- De vrais types d'ennemis.
- Des scènes interactives avec dialogues et explications.
- Une carte interactive de la RCA.
- Le support de la manette, en plus du clavier et de la souris.
- Un code plus propre et plus solide.
