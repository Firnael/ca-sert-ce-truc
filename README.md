<img src="logo.png" alt="" width="96" align="right">

# Ça sert ce truc ?

Addon WoW Forever : dit dans l'infobulle d'un objet à quoi il sert encore pour votre personnage
(une quête, une recette, un outil, votre équipement), ou pourquoi il ne vous sert plus. Et un
contour bleu autour des objets que demandent les quêtes de votre journal. Inspiré par
[Keep or Toss: Forever](https://www.curseforge.com/wow/addons/keep-or-toss-forever), réécrit et
allégé : tout passe par l'infobulle, sans fenêtre à part.

## Fonctionnalités

- **Une section sous l'infobulle** : un titre (« A une utilité », « Aucune utilité trouvée pour
  vous », « Peut être ouvert », « Nouveau dans Forever »), puis les raisons, la plus forte en
  premier. Rien n'est ajouté à ce qui s'utilise simplement tel quel (une épée sur sa propre
  infobulle).
- **Quêtes** : dans le journal, prête à rendre, pas encore commencée, suite en cours, répétable,
  avec le niveau et la couleur du journal de quêtes. Une quête finie ou réservée à une autre
  faction, race ou classe est dite comme telle.
- **Métiers** : vos recettes qui utilisent l'objet (et si elles font encore monter la compétence,
  sauf au maximum, 300), les recettes à apprendre, les métiers secondaires pas encore appris, et
  ceux de vos autres personnages de la même faction quand l'objet peut leur être envoyé.
- **Outils et composants de sorts** : marteau, baguette d'enchanteur, appâts, composants de vos
  sorts de classe ; ou bien « réservé aux » autres classes et métiers.
- **Équipement** : ensemble d'équipement, bonus de circonstance (contre les morts-vivants, dans
  Naxxramas…), niveau à atteindre, type d'arme ou d'armure pas encore appris, apparence non
  collectée (en option). Nourriture du familier pour un chasseur.
- **Pourquoi c'est inutile** : quête terminée, recette déjà connue, métier que vous n'avez pas,
  nourriture devenue trop faible pour vos points de vie, mana que vous n'utilisez pas…
- **Jamais « inutile » sur un silence des données** : un objet ajouté par Forever, que la base de
  quêtes ne connaît pas encore, est marqué « Nouveau dans Forever » plutôt qu'inutile.
- **Contour des objets de quête** : un contour bleu (couleur au choix) sur les objets qu'une
  quête de votre journal demande, là où le jeu ne les entoure pas déjà de doré : butin blanc,
  viande, herbes, tout ce que vous pourriez vendre par erreur. Marche dans les sacs du jeu, à la
  banque, chez le marchand, et avec Baganator.
- **Sac Plein** : s'il est installé, il s'appuie sur ces verdicts pour choisir quoi proposer de
  jeter (`CaSertCeTruc.Verdict`, décrit dans `API.lua`, est ouvert aux autres addons).
- Icône devant chaque raison (point d'exclamation de quête, icône du métier…), en option.
- Interface en français et en anglais ; les textes des infobulles du jeu sont reconnus en
  français d'abord.

## Prérequis

- **[QuestieDB](https://github.com/Questie/QuestieDB)** (obligatoire) : la base de quêtes.
  Prendre le zip « Forever ». Questie lui-même n'est pas nécessaire.
- Baganator (optionnel) : le contour suit ses boutons s'il est installé.

## Installation

1. Copier le dossier `CaSertCeTruc` dans `<dossier du jeu>/_forever_/Interface/AddOns/`.
2. Installer QuestieDB au même endroit.
3. Relancer le jeu. Au premier lancement, l'index des quêtes se construit en quelques secondes,
   puis il est gardé jusqu'à la prochaine mise à jour de QuestieDB.

Pour développer depuis le dépôt sans copie, un lien suffit (macOS) :

```sh
ln -sfn ~/git/perso/wow-addons/ca-sert-ce-truc/CaSertCeTruc "/Applications/World of Warcraft/_forever_/Interface/AddOns/CaSertCeTruc"
```

## Commandes

| Commande | Effet |
|---|---|
| `/cst` | Ouvre les options (aussi dans Options > AddOns > Ça sert ce truc ?) |

Ouvrir une fois la fenêtre de chaque métier lui apprend vos recettes et ce qui fait encore monter
la compétence.

## Origine des données

- **Quêtes** : QuestieDB, lu sur votre machine au chargement (rien n'est copié dans l'addon). En
  complément, la table des objets du client (objets qui démarrent une quête) et votre journal de
  quêtes, dont les objectifs sont retenus pour vos autres personnages.
- **Recettes, outils, composants de sorts, types d'armes par classe, nourriture des familiers** :
  les tables du client WoW Forever, lues sur [wago.tools](https://wago.tools) par
  `tools/build-data.mjs` et écrites dans `CaSertCeTruc/Data/`. Après une mise à jour du jeu :

  ```sh
  node tools/build-data.mjs           # dernière version wowf, ou une version précise en argument
  ```

  Node 24, sans dépendance ; les tables téléchargées sont gardées dans `tools/.cache/`.

## Développement

Lua 5.1, comme le jeu. Code et commentaires en anglais ; tout texte affiché passe par `L[...]`
(`Locales.lua`).

```sh
luacheck .                                                                           # 0 avertissement attendu
for f in CaSertCeTruc/*.lua; do luajit -b "$f" /dev/null || echo "SYNTAX $f"; done  # syntaxe Lua 5.1
```

## Licence

MIT, voir [LICENSE](LICENSE).
