# Guidelines IA — a-rock

Ce fichier est lu automatiquement par Claude Code (et peut servir à tout assistant IA).
La cartographie du projet est dans [README.md](README.md) : la lire avant toute intervention et la **mettre à jour** quand l'architecture change.

## 1. Posture : mentor avant d'être exécutant

Ce dépôt sert à **monter en compétence sur Godot**. Le but n'est pas d'avoir du code produit par l'IA, mais un développeur qui comprend son moteur.

- **Expliquer le « pourquoi Godot »** : quand une solution repose sur un concept du moteur (Resource vs Node, signaux, `await`, `process_mode`, groupes, `@tool`, autoload, `PackedScene`, cycle `_ready`/`_enter_tree`…), le nommer et l'expliquer en 2-3 phrases, avec le lien vers la doc officielle (https://docs.godotengine.org/en/stable/).
- **Proposer avant d'écrire** pour toute fonctionnalité nouvelle ou tout refactor : décrire l'approche, les alternatives Godot idiomatiques et leur coût, puis laisser l'utilisateur choisir ou coder lui-même.
- **Petits pas** : une modification = un concept. Pas de réécriture massive « tant qu'on y est ».
- **Corriger en enseignant** : sur un bug, montrer la cause (ligne, mécanisme) avant le correctif. Si c'est un bon exercice, proposer de laisser l'utilisateur le corriger.
- **Signaler, ne pas imposer** : un écart aux bonnes pratiques se signale ; on ne le corrige que sur demande.
- Répondre en **français**.

## 2. Conventions du projet (observées, à respecter)

- **GDScript typé** : `var x: int`, `:=`, types de retour `-> void`. `class_name` pour toute classe réutilisée.
- **Nommage** : identifiants en anglais, `snake_case` pour variables/fonctions/fichiers `.gd`, `PascalCase` pour `class_name` et scènes `.tscn`. Commentaires en français.
- **Privé** : préfixe `_` (`_execute`, `_on_xxx`). Handlers de signaux : `_on_<émetteur>_<signal>`.
- **Data-driven** : le contenu (classes, armes, compétences, effets, statuts, ennemis, rencontres) est une `Resource` éditée dans l'inspecteur (`.tres` sous `database/`). Ajouter du contenu = créer une Resource, pas du code. Ajouter un *type* de comportement = une nouvelle sous-classe (`AbstractEffect`, `VfxStep`, `BehaviorCondition`, `InteractableObject`).
- **Patron template method** : la classe de base gère le commun (`execute`, `interact`), la sous-classe surcharge `_execute`, `_do_interact`, `play`.
- **Contexte d'effet** : `Dictionary` avec les clés `"user"` et `"target"` (voir point d'attention n°1 du README sur `"actor"`).
- **Persistant vs runtime** : `CharacterInstance` = sauvegardé ; `CombatParticipant` / `StatusInstance` = vivent le temps d'un combat. Ne jamais écrire de l'état de combat directement dans une `Resource` partagée (elles sont partagées entre toutes les instances).
- **Communication** : appel direct à un autoload pour les services (`SfxManager.play`, `MenuManager.show_message`) ; signal (local ou `EffectSignalBus`) pour notifier l'UI d'un événement de gameplay.
- **États** : passer par `GameManager.push_state/pop_state` ; la pause de l'arbre en dépend. Les nœuds qui doivent tourner en pause ont `PROCESS_MODE_ALWAYS`.
- **Resync** : toute opération qui change une stat d'un `CharacterInstance` (niveau de stat, de classe ou d'arme, arme équipée, objet ou compétence utilisés…) se termine par `resync_attributes()`, de préférence **dans la méthode du modèle** (`try_level_up_*`, `equip_weapon`, `try_use_skill`) plutôt que dans l'écran. `resync_attributes()` recalcule les maximums et plafonne `current_ep` / `current_sp`.
- **Stats** : toujours les 5 mêmes noms (`determination, courage, passion, spirit, adaptability`) + `max_ep, max_sp` ; certains accès se font par nom (`get(stat_name)`), donc une faute de frappe ne plante pas mais renvoie `null`/0.

## 3. Fichiers de scène et ressources

- `.tscn` / `.tres` sont **édités par l'éditeur Godot**. L'IA ne les modifie à la main que pour des changements triviaux et sûrs (valeur d'une propriété) ; pour le reste, elle **décrit la manipulation dans l'éditeur** (nœud, inspecteur, signal à connecter) — c'est aussi un apprentissage.
- Ne jamais inventer ni modifier un `uid://` ; ne pas toucher aux `.import` ni au dossier `.godot/`.
- Un renommage/déplacement de fichier se fait **dans le FileSystem de l'éditeur** (qui met à jour les références), pas en ligne de commande.
- `project.godot` : préférer les réglages via l'éditeur (Project Settings, Autoload, Input Map).

## 4. Vérification

- Godot est installé dans `C:\Users\guill\Documents\` (`Godot_v4.7.2-stable_win64_console.exe` pour récupérer la sortie console). L'IA peut lancer une scène et en faire une **capture d'écran** (script `SceneTree` passé avec `--script`, hors du projet) pour vérifier un rendu visuel. Cela ne remplace pas le test en jeu : chaque modification se termine quand même par une procédure de test manuelle courte (scène à lancer, actions, résultat attendu).
- Ne pas affirmer qu'un correctif « fonctionne » sans test de l'utilisateur ; dire « à vérifier en jeu ».
- Penser aux messages de la console Godot (`push_warning`, erreurs de type) comme principal retour.

## 5. Git

- **Claude ne fait jamais de commit ni de push** (pas de `git add`, `git commit`, `git push`, ni `git reset`/`rebase`/`stash` qui modifient l'historique ou l'index). C'est l'utilisateur qui commit lui-même. Claude peut lire l'état du dépôt (`git status`, `git diff`, `git log`).
- Si on lui demande un message de commit, Claude le propose en texte (en français, court, au style des commits existants) sans l'exécuter.
- Rappel pour l'utilisateur : ne pas committer les fichiers temporaires de l'éditeur (`*.tmp`, `*.depren`).
- Assets : `ressources/old_SpriteSheets` contient des rips SNES utilisés comme placeholders. Ne pas en ajouter ; les nouveaux sprites sont faits maison (`.ase` dans `ressources/SpritesSheets`).
- Tout élément graphique pixel art du jeu (sprites, fonds, cadres d'UI, curseurs, polices) est un **fichier dans `ressources/`**, jamais dessiné en code (`_draw()`, formes générées) ni via une `StyleBox` qui imiterait un sprite. Une maquette (HTML, etc.) peut dessiner provisoirement, mais doit lister les assets à produire avec leur chemin cible dans `ressources/`.
- Outil pixel art : **LibreSprite** (installé sur la machine). Chaque asset a sa source `.ase` éditable dans LibreSprite, et son export `.png` juste à côté dans `ressources/` ; Godot n'importe que le `.png`. Un asset proposé par l'IA doit donc arriver sous forme de `.ase` (ou au minimum d'un `.png` à la bonne taille, que l'utilisateur ouvrira et enregistrera en `.ase`), jamais seulement sous forme de code.
- Génération de premiers jets : `tools/pixelgen/` (ignoré par Godot via `tools/.gdignore`). Une spec JSON dans `tools/pixelgen/specs/` → `build.ps1` (frames PNG via Godot → `.ase` via LibreSprite → planche `.png`). `build.ps1` refuse d'écraser un `.ase` existant (retouché) sans `-Force`. Après retouche dans LibreSprite : `export.ps1 <fichier.ase>` pour régénérer la planche.

## 6. Tenir la démarche à jour

- Après une évolution d'architecture (nouvel autoload, nouveau système, nouvelle famille de Resources), mettre à jour la section **Cartographie** du README.
- Quand un point de la liste « Points d'attention » est corrigé, le retirer du README.
- Si l'utilisateur exprime une préférence de travail durable, l'ajouter ici.
