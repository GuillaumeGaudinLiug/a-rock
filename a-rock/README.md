# a-rock

JRPG 2D au tour par tour, réalisé avec **Godot 4.7** (GDScript, rendu Forward+).
Inspiration principale : **Final Fantasy V** (classes / armes qui débloquent des compétences, rangées avant/arrière, jauge de tour façon ATB).

Le projet sert aussi de **terrain d'apprentissage du moteur Godot** : la lisibilité et la compréhension du code priment sur l'optimisation.
Les règles de collaboration avec une IA sont dans [CLAUDE.md](CLAUDE.md).

---

## Lancer le projet

1. Ouvrir le dossier dans l'éditeur Godot 4.7+.
2. F5 : la scène principale est `MainScenes/TitleScreen.tscn`.

Contrôles (définis dans `project.godot > [input]`) :

| Action      | Touches                         |
|-------------|---------------------------------|
| Déplacement | Flèches / ZQSD (AZERTY)         |
| Interagir   | E / clic gauche                 |
| Menu        | Espace / Entrée                 |
| Annuler     | X / Échap                       |

---

## Boucle de jeu (telle qu'implémentée)

```
TitleScreen ──► CharacterCreation (1 à 3 personnalités, choix de classe + nom)
     │                   │
     └► LoadGameScene    ▼
                    Prison (hub, point de sauvegarde)
                         │  SceneDoor
                         ▼
          Donjons ("lignes") : workline/subway, loveline/desert
                         │  rencontre aléatoire au pas
                         ▼
                      Combat ──► victoire : XP globale + loot
                                 défaite  : XP globale remise à 0, retour Prison
```

- L'**XP est un pot commun** (`GameData.xp_global`) dépensé dans le menu pour monter stats, niveau de classe et armes.
- Retourner volontairement à la prison depuis le menu coûte la moitié de l'XP.
- Deux ressources par personnage : **EP** (≈ PV) et **SP** (≈ mental). Un participant est KO si **l'une des deux** tombe à 0.
- 5 stats : `determination`, `courage`, `passion`, `spirit`, `adaptability`.

---

## Cartographie

### Autoloads (singletons, `project.godot > [autoload]`)

| Nom               | Fichier                               | Rôle |
|-------------------|---------------------------------------|------|
| `GameManager`     | `GameManagers/GameManager.gd`         | Machine à états (`EXPLORATION, COMBAT, MENU, CUTSCENE, TITLESCREEN`) avec pile push/pop ; met l'arbre en pause en MENU/COMBAT ; verrou d'interaction. |
| `GameData`        | `GameManagers/GameData.gd`            | État de partie : équipe (`CharacterInstance`), inventaire (`resource_path → quantité`), XP, flags d'histoire et de coffres, cycle, emplacement de sauvegarde (`save_slot`). `reset()` remet tout à zéro pour une nouvelle partie : **toute nouvelle variable de partie doit y être ajoutée**. |
| `Database`        | `database/Database.tscn`              | Catalogues exportés : toutes les classes, armes, objets. |
| `LvlConfig`       | `database/lvlup/LvlConfig.tscn`       | Équilibrage : coûts XP par niveau, bonus EP/SP par stat investie. |
| `SaveManager`     | `GameManagers/SaveManager.gd`         | Sauvegarde JSON dans `user://saves/slot_N.save` (chiffrement optionnel). `load_game_from_path(path)` charge n'importe quel fichier (ex. sauvegardes de test dans `res://debug/saves/`) ; `read_save_data(path)` lit sans appliquer (aperçu) ; `find_free_slot()`, `delete_save(slot)`. L'emplacement de la partie en cours est `GameData.save_slot` (-1 = nouvelle partie, un slot libre est pris à la 1re sauvegarde). |
| `MenuManager`     | `GameManagers/MenuManager.tscn` + `UI/scripts/menu_manager.gd` | HUD (messages en file d'attente, prompt d'interaction) + menu d'exploration. |
| `SfxManager`      | `GameManagers/SfxManager.gd`          | Pool de 8 `AudioStreamPlayer` (bus SFX). |
| `MusicManager`    | `GameManagers/MusicManager.gd`        | Musique avec fondu (bus Music). |
| `TransitionManager` | `GameManagers/TransitionManager.gd` | Changement de scène asynchrone + écran noir + point d'apparition (`pending_spawn_name`). |
| `CombatManager`   | `GameManagers/Combat_manager.gd`      | Lance un combat (transition, instanciation de `CombatScene` au-dessus de l'exploration), résout victoire/défaite, multiplicateurs XP/loot. |
| `EffectSignalBus` | `GameManagers/EffectSignalBus.gd`     | Signal global `effect_applied(target, EffectResult)` → popups de dégâts, feedback menu. |
| `DebugBoot`       | `GameManagers/DebugBoot.gd`           | **Debug uniquement, dernier de la liste.** Argument de lancement `--save=<slot>` ou `--save=<chemin>` : charge une sauvegarde avant la scène lancée (F6), pour tester une scène avec un état de partie donné. Argument réglé dans *Project Settings › Editor › Run › Main Run Args* (Advanced Settings), stocké dans `project.godot` (`[editor] run/main_run_args`). Autoload déclaré par chemin (`res://…`) et non par `uid://`. |

### Arborescence

```
GameManagers/      Autoloads + CharacterInstance (personnage persistant) + InteractableObject (base des interactions)
MainScenes/        Écran titre, création d'équipe, chargement, transitions (combat, chargement)
UI/                Menu d'exploration et ses panneaux (inventaire, compétences, armes, stats, retour prison)
                   + écrans hors jeu (titre, chargement, création) : theme/main_theme.tres (cadres 9-slice, polices pixel),
                     PixelUIRoot (racine en pixels source x2), SpriteSheetRect (planche animée), SpriteFramesRect
                     (SpriteFrames animé dans un Control, sans SubViewport), ArrowSelector (« ◀ valeur ▶ »), CharacterCreationCard
                   ExplorationMenu : page principale (MainPage, PixelUIRoot + thème : équipe, commandes, mode Row, infos, Quit)
                     + les 5 sous-menus, chacun dans sa propre scène.
                     Sous-menus : UI/scenes/menu/ (Status, Weapons, Skills, Inventory, EndDay), tous des MenuSubPanel
                     (refresh, grab_initial_focus, handle_cancel pour Échap, keeps_main_page). Composants : PartyMemberSwitcher
                     (« ◀ perso ▶ »), MenuRowButton (ligne icône / libellé / valeur / détail), PartyTargetList (« sur qui ? »)
  scenes/ scripts/ fonts/
combats/           Scène de combat et sa logique
  behaviour/       CombatAction, StatusEffect/StatusInstance, StatModifier, CombatAnimationSet
  elements/        CombatTargetView (sprite + jauges + cadre de cible et main), DamagePopup, TargetScope
  vfxCombatScripts/ Étapes de VFX composables (VfxStep : projectile, impact, particules)
database/          Données du jeu (Resources .tres) + scripts qui les définissent
  character_classes/ Weapons/ skills/ effects/ statuses/ inventory/ chests/ lvlup/
  ennemies/        scripts/ (EnemyData, IA, rencontres) + data/ et groups/ rangés par "ligne"/zone
donjon/            Exploration
  common/          Briques réutilisables : Room, Door, SceneDoor, Obstacle, joueur, ExplorationTemplate.tscn
  prison/          Hub + SavePoint
  workline/ loveline/  Zones de donjon
ressources/        Sprites (.ase LibreSprite + .png exporté), sons ; SpritesSheets/ui = sprites d'interface ; old_SpriteSheets = rips SNES servant de placeholders
tools/pixelgen/    Hors Godot (.gdignore) : génération de premiers jets pixel art (spec JSON → .ase LibreSprite → .png)
```

### Modèle de données (data-driven par `Resource`)

Le contenu du jeu se crée **dans l'inspecteur** en instanciant des Resources ; le code ne contient presque aucune donnée en dur.

```
CharacterClass ─┬─ stats de base, EP/SP max, arme par défaut, CombatAnimationSet
                └─ level_unlocks: [LevelUnlock{level, skills[]}]
Weapon ─────────┬─ level_bonuses: [WeaponLevelStats{xp_required, matériau, bonus de stats}]
                └─ level_unlocks: [LevelUnlock]
Skill ──────────── coûts EP/SP (fixe + %), contextes d'usage, target_scope,
                   effects: [AbstractEffect], vfx_sequence: [VfxStep]
InventoryItem ──── catégorie (CONSUMABLE/MATERIAL/KEY), effects: [AbstractEffect], target_scope
StatusEffect ───── durée, stat_modifiers: [StatModifier], trigger + trigger_effects, chances d'application
EnemyData ──────── stats, behavior: EnemyBehavior, loot_table: [LootDropEntry], xp_value
EnemyBehavior ──── turn_patterns: [EnemyTurnPattern{options: [EnemyActionOption]}]  (pattern cyclique + tirage pondéré)
EncounterTable ─── [EncounterEnemyGroup{members: [EncounterMember{enemy, row}], weight}]
```

**Effets** (`database/effects/`, tous héritent d'`AbstractEffect`) : `BaseDamageEffect`, `SpDamageEffect`, `DamagePercent`, `HealRawEffect`, `EffectApplyStatus`, `EffectCleanse`, `EffectXpBonus`, `EffectLootBonus`, `EffectRevealEnemyStats`.
Patron : `execute(context)` gère esquive + SFX + émission du signal, puis appelle `_execute(context, result)` surchargé par chaque effet. `context` est un `Dictionary` avec `"user"` et `"target"`.

### Runtime vs données

| Persistant (sauvegardé)                    | Combat uniquement (jetable)              |
|--------------------------------------------|------------------------------------------|
| `CharacterInstance` (RefCounted) : niveaux investis, arme, niveaux d'armes, rangée. `resync_attributes()` recalcule stats et compétences. | `CombatParticipant` (RefCounted) : copie des stats, statuts actifs (`StatusInstance`), jauge de tour. Créé depuis un `CharacterInstance` ou un `EncounterMember`. |

### Déroulé d'un combat

1. `ExplorationScene._process` accumule la distance parcourue → tirage de rencontre tous les 60 px.
2. `CombatManager.start_encounter` : push état COMBAT (pause), transition, instanciation de `CombatScene` en `PROCESS_MODE_ALWAYS`.
3. `combat_scene._ready` : construit les participants, applique compétences passives et statuts `ON_BATTLE_START`, lance `_run_combat_loop`.
4. Boucle : `TurnManager.get_next_actor()` (jauge alimentée par `adaptability`, seuil 200) → statuts `ON_TURN_START` → action (menu `ActionMenu` pour le joueur : barre compacte « ◀ catégorie ▶ » + liste dépliée, puis ciblage aux flèches ou à la souris (test de rectangle, pas d’Area2D : l’arbre est en pause pendant le combat) ; il émet `action_confirmed(CombatAction)`, `EnemyBehavior.choose_action` pour l'IA) → VFX → `CombatAction.execute()` → popups via `EffectSignalBus` → statuts `ON_TURN_END` + décompte.
5. Fin : `CombatManager.resolve_victory/resolve_defeat`, synchronisation EP/SP vers les `CharacterInstance`, pop d'état.

### Exploration

- Une zone = une scène dérivée de `donjon/common/ExplorationTemplate.tscn` avec le script `exploration_scene.gd` (musique, table de rencontres, fond et musique de combat, `SpawnPoints`).
- `Room` : rectangle qui génère ses murs et fixe les limites de la caméra (`main_camera`) quand le joueur y entre.
- `Door` : téléportation entre deux `Room` dans une même scène. `SceneDoor` : changement de scène via `TransitionManager`.
- `InteractableObject` (Area2D, groupe `interactable`) : base de `Chest`, `SceneDoor`. Surcharger `_do_interact()` ; retourner `true` si l'objet gère lui-même le déverrouillage.
- Les scripts `@tool` (Room, Door, Obstacle, SceneDoor, SavePoint, Chest) dessinent un rectangle de debug dans l'éditeur.

### Groupes utilisés

`player`, `main_camera`, `interactable`.

---

## Points d'attention repérés (revue de décembre 2026)

À traiter comme exercices ; aucun n'a été corrigé lors de la cartographie.

1. **Clé de contexte incohérente** : `combat_scene.gd` passe `{"actor": ...}` aux statuts (`ON_BATTLE_START`, `ON_TURN_START/END`) et aux passifs, alors que les effets lisent `context["user"]`. Un effet `can_miss` ou `EffectApplyStatus` déclenché par ces chemins aura un `user` nul.
2. **VFX non attendus** : `play_skill_vfx` n'`await` pas `step.play(...)` ; la fonction rend la main immédiatement, les étapes d'une séquence se jouent en parallèle.
3. `loading_screen.gd > fade_from_black` anime l'alpha vers `1.0` au lieu de `0.0`.
4. `combat_target_view.gd > refresh_stat_bars` sort tôt pour les ennemis : les barres ennemies (analyse) ne se mettent jamais à jour.
5. `CombatParticipant.apply_status` : en cas de renouvellement, ajoute `status.duration_turns` et ignore la durée tirée.
6. `try_level_up_class` utilise la table de coûts des **stats** (`LvlConfig`) ; `CharacterClass.class_levels` / `get_class_level_cost` ne sont jamais utilisés.
7. `CombatAction.ActionType.DEFEND` appelle `_execute_change_row` (TODO) ; en pratique la défense passe par un `Skill` (`ActionMenu.defend_skill`).
8. `combat_scene.gd` : si l'acteur meurt de ses statuts de début de tour, le `continue` laisse l'indicateur de tour actif affiché.
9. Sauvegarde : `JSON.parse_string` rend les entiers en `float` (inventaire, `row`, niveaux…) ; à vérifier au chargement.
10. `SceneDoor._on_body_entered/_exited` ne sont connectés nulle part.
11. Hygiène du dépôt : ~30 fichiers `*.tmp` / `*.depren` (sauvegardes temporaires de l'éditeur) sont suivis par git ; `ressources/old_SpriteSheets` contient des rips SNES (placeholders, à ne pas distribuer).
