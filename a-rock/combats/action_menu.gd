# action_menu.gd — menu d'actions du joueur en combat.
extends PixelUIRoot
# Hérite de PixelUIRoot : construit en pixels source et agrandi x2, comme les autres menus.
#
# En bas à droite, une barre compacte « nom  ◀ Skills ▶ » : une seule catégorie visible
# (Skills / Items / Defend / Row), les flèches indiquent qu'on peut en changer.
# Pour Skills et Items, une liste se déplie verticalement au-dessus de la barre.
#   Gauche / droite : catégorie (depuis la barre OU depuis la liste)
#   Haut / Entrée   : entrer dans la liste ; bas depuis la dernière ligne : retour à la barre
#   Entrée          : choisir ; Échap / X : recule (cible -> liste -> barre)
#
# Contrat avec combat_scene.gd (inchangé) : open_for(...) ouvre le menu, et le menu
# émet action_confirmed(CombatAction) quand l'action est entièrement choisie.

signal action_confirmed(action: CombatAction)

enum Category { SKILLS, ITEMS, DEFEND, ROW }  # même ordre que les options du CategorySelector

const ROW_SCENE := preload("res://UI/scenes/MenuRowButton.tscn")

@export var defend_skill: Skill

@onready var help_window: PanelContainer = %HelpWindow
@onready var help_label: Label = %HelpLabel
@onready var list_window: PanelContainer = %ListWindow
@onready var list_rows: VBoxContainer = %ListRows
@onready var list_empty_label: Label = %ListEmptyLabel
@onready var bar: PanelContainer = %Bar
@onready var actor_label: Label = %ActorLabel
@onready var category_selector: ArrowSelector = %CategorySelector

var combat_scene: Node
var current_actor: CombatParticipant
var allies: Array[CombatParticipant] = []
var enemies: Array[CombatParticipant] = []

var _last_category_by_actor: Dictionary = {}  # CombatParticipant -> Category : le curseur se souvient (comme FF)
var _rows: Array[MenuRowButton] = []
var _payloads: Array = []                     # Skill ou InventoryItem, même index que _rows

# Ciblage : flèches / survol souris pour choisir, Entrée / clic pour valider
var _targeting := false
var _valid_targets: Array[CombatParticipant] = []
var _selected_target: CombatParticipant
var _focus_before_targeting: Control
var pending_targets_callback: Callable
var _targetable_views: Array[CombatTargetView] = []  # vues encadrées pendant le ciblage


func _ready() -> void:
	super._ready()
	# Gauche / droite sur le sélecteur : gérés par ArrowSelector lui-même.
	category_selector.selection_changed.connect(_on_category_selector_selection_changed)
	category_selector.pressed.connect(_on_category_selector_pressed)
	category_selector.mouse_entered.connect(func(): if not _targeting: category_selector.grab_focus())
	category_selector.focus_neighbor_bottom = category_selector.get_path()


func open_for(actor: CombatParticipant, allies_in: Array[CombatParticipant], enemies_in: Array[CombatParticipant], scene: Node) -> void:
	current_actor = actor
	allies = allies_in
	enemies = enemies_in
	combat_scene = scene
	_clear_targeting()
	actor_label.text = actor.display_name
	category_selector.selected = _last_category_by_actor.get(actor, Category.SKILLS)
	_on_category_selector_selection_changed(category_selector.selected)
	category_selector.grab_focus()


func _category() -> Category:
	return category_selector.selected as Category


# `focus in _rows` ne marche pas : _rows est un tableau TYPÉ (Array[MenuRowButton]) et Godot
# refuse d'y chercher un objet d'un autre type (le sélecteur, par exemple).
func _is_focus_in_list() -> bool:
	var focus := get_viewport().gui_get_focus_owner()
	return focus is MenuRowButton and _rows.has(focus)


# --- Clavier ---------------------------------------------------------------------------

# Depuis la liste, gauche / droite changent aussi de catégorie, en restant dans la liste.
# Dans _input (avant l'interface) : sinon la navigation du focus les consommerait.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if _targeting:
		_targeting_input(event)
		return
	if not _is_focus_in_list():
		return  # sur le sélecteur, c'est ArrowSelector qui gère gauche / droite
	var direction := 0
	if event.is_action_pressed("ui_left"):
		direction = -1
	elif event.is_action_pressed("ui_right"):
		direction = 1
	if direction == 0:
		return
	get_viewport().set_input_as_handled()
	if direction < 0:
		category_selector.select_previous()  # -> selection_changed -> liste reconstruite
	else:
		category_selector.select_next()
	if not _rows.is_empty():
		_rows[0].grab_focus()
	else:
		category_selector.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if not (event.is_action_pressed("ui_cancel") or event.is_action_pressed("cancel")):
		return
	if _targeting:
		_cancel_targeting()
	elif _is_focus_in_list():
		category_selector.grab_focus()
	get_viewport().set_input_as_handled()  # sur la barre : Échap ne fait rien (on ne passe pas son tour)


# --- Catégorie ---------------------------------------------------------------------------

func _on_category_selector_selection_changed(index: int) -> void:
	_last_category_by_actor[current_actor] = index
	match index as Category:
		Category.SKILLS:
			_build_skill_list()
		Category.ITEMS:
			_build_item_list()
		Category.DEFEND:
			_hide_list()
			_set_help(defend_skill.description if defend_skill != null else "")
		Category.ROW:
			_hide_list()
			var target_row := "front" if current_actor.row == CharacterInstance.PartyRow.BACK else "back"
			_set_help("Move to the %s row." % target_row)


# Entrée / clic au centre du sélecteur.
func _on_category_selector_pressed() -> void:
	match _category():
		Category.SKILLS, Category.ITEMS:
			if not _rows.is_empty():
				_rows[0].grab_focus()
		Category.DEFEND:
			_on_defend_pressed()
		Category.ROW:
			_on_row_pressed()


# --- Liste dépliée (Skills / Items) ------------------------------------------------------

func _build_skill_list() -> void:
	_clear_list()
	var character := current_actor.source_character
	for skill in character.available_skills:
		if skill.is_passive or not skill.is_usable_in(GameManager.GameState.COMBAT):
			continue
		var ep_cost := skill.get_ep_cost(character)
		var sp_cost := skill.get_sp_cost(character)
		var row := _add_row(skill)
		row.set_icon(character.get_skill_icon(skill))
		row.set_texts(skill.skill_name, "EP %d" % ep_cost if ep_cost > 0 else "", "SP %d" % sp_cost if sp_cost > 0 else "")
		row.set_available(_has_resources(skill))
	_show_list("No skills.")


func _build_item_list() -> void:
	_clear_list()
	for path in GameData.inventory.keys():
		var item: InventoryItem = load(path)
		if item.category != InventoryItem.ItemCategory.CONSUMABLE or not item.is_usable_in(GameManager.GameState.COMBAT):
			continue
		var row := _add_row(item)
		row.set_icon(item.icon)
		row.set_texts(item.item_name, "x%d" % GameData.inventory[path], "")
	_show_list("No items.")


func _add_row(payload) -> MenuRowButton:
	var row: MenuRowButton = ROW_SCENE.instantiate()
	list_rows.add_child(row)
	row.set_column_widths(30, 30)  # fenêtre étroite : elle doit rester dans le coin droit
	var index := _rows.size()
	row.pressed.connect(_on_row_pressed_in_list.bind(index))
	row.focus_entered.connect(_on_row_focused.bind(index))
	_rows.append(row)
	_payloads.append(payload)
	return row


func _clear_list() -> void:
	for child in list_rows.get_children():
		list_rows.remove_child(child)
		child.queue_free()
	_rows.clear()
	_payloads.clear()


func _show_list(empty_text: String) -> void:
	list_empty_label.text = empty_text
	list_empty_label.visible = _rows.is_empty()
	# Haut / bas : la liste ne boucle pas ; bas depuis la dernière ligne revient à la barre,
	# haut depuis la barre arrive sur la dernière ligne (la plus proche).
	for i in _rows.size():
		var row := _rows[i]
		row.focus_neighbor_top = _rows[maxi(i - 1, 0)].get_path()
		row.focus_neighbor_bottom = (_rows[i + 1] if i + 1 < _rows.size() else category_selector).get_path()
		row.focus_neighbor_left = row.get_path()
		row.focus_neighbor_right = row.get_path()
	category_selector.focus_neighbor_top = (_rows[-1] if not _rows.is_empty() else category_selector).get_path()
	list_window.show()
	_set_help("Up / Enter: choose" if not _rows.is_empty() else "")
	_place_list_window.call_deferred()  # après la mise en page de la barre


func _hide_list() -> void:
	_clear_list()
	list_window.hide()
	category_selector.focus_neighbor_top = category_selector.get_path()


# La liste se déplie au-dessus de la barre, calée sur son bord droit (coin bas-droit de l'écran).
func _place_list_window() -> void:
	list_window.reset_size()
	var bar_rect := Rect2(get_global_transform().affine_inverse() * bar.global_position, bar.size)
	list_window.position = Vector2(bar_rect.end.x - list_window.size.x, bar_rect.position.y - list_window.size.y - 2)


func _on_row_focused(index: int) -> void:
	var payload = _payloads[index]
	if payload is Skill:
		var text: String = payload.description
		if not _has_resources(payload):
			text += "  (Not enough EP / SP)"
		_set_help(text)
	elif payload is InventoryItem:
		_set_help(payload.description)


func _on_row_pressed_in_list(index: int) -> void:
	var payload = _payloads[index]
	if payload is Skill:
		if not _has_resources(payload):
			_set_help("Not enough EP / SP.")
			return
		_on_skill_chosen(payload)
	elif payload is InventoryItem:
		_on_item_chosen(payload)


func _has_resources(skill: Skill) -> bool:
	var character := current_actor.source_character
	return current_actor.current_ep >= skill.get_ep_cost(character) and current_actor.current_sp >= skill.get_sp_cost(character)


func _set_help(text: String) -> void:
	help_label.text = text
	help_window.visible = text != ""


# --- Construction des actions (logique d'origine) ------------------------------------------

func _on_skill_chosen(skill: Skill) -> void:
	_begin_targeting(skill.target_scope, func(targets: Array[CombatParticipant]):
		var action := CombatAction.new()
		action.type = CombatAction.ActionType.SKILL
		action.user = current_actor
		action.targets = targets
		action.effects = skill.effects
		action.skill = skill
		action_confirmed.emit(action)
	)


func _on_item_chosen(item: InventoryItem) -> void:
	_begin_targeting(item.target_scope, func(targets: Array[CombatParticipant]):
		var action := CombatAction.new()
		action.type = CombatAction.ActionType.ITEM
		action.user = current_actor
		action.targets = targets
		action.effects.append_array(item.effects)
		action.item = item
		action_confirmed.emit(action)
	)


func _on_defend_pressed() -> void:
	_begin_targeting(defend_skill.target_scope, func(targets: Array[CombatParticipant]):
		var action := CombatAction.new()
		action.type = CombatAction.ActionType.SKILL
		action.user = current_actor
		action.targets = targets
		action.effects = defend_skill.effects
		action.skill = defend_skill
		action_confirmed.emit(action)
	)


func _on_row_pressed() -> void:
	var action := CombatAction.new()
	action.type = CombatAction.ActionType.CHANGE_ROW
	action.user = current_actor
	action_confirmed.emit(action)


# --- Ciblage -------------------------------------------------------------------------------

func _begin_targeting(scope: TargetScope.Type, on_targets_chosen: Callable) -> void:
	_clear_targeting()  # sécurité : nettoie toute connexion résiduelle d'un choix précédent

	var valid_targets := TargetScope.get_valid_targets(scope, current_actor, allies, enemies)

	# Portée multiple ou soi-même : pas de choix, l'action part tout de suite.
	if TargetScope.is_multi_target(scope) or scope == TargetScope.Type.SELF:
		on_targets_chosen.call(valid_targets)
		return

	pending_targets_callback = on_targets_chosen
	_valid_targets = valid_targets
	for p in allies + enemies:
		var view: CombatTargetView = combat_scene.view_by_participant[p]
		view.set_targetable(p in valid_targets)
		if p in valid_targets:
			_targetable_views.append(view)

	# Le menu est « gelé » (plus de focus) : les flèches pilotent la main de ciblage.
	_targeting = true
	_focus_before_targeting = get_viewport().gui_get_focus_owner()
	get_viewport().gui_release_focus()
	_select_target(_default_target(valid_targets))


# Cible proposée d'office (comme FF) : l'ennemi le plus proche de l'équipe pour une
# action sur les ennemis, sinon soi-même (soin), sinon la première cible possible.
func _default_target(valid_targets: Array[CombatParticipant]) -> CombatParticipant:
	var best: CombatParticipant = null
	for p in valid_targets:
		if p.is_player:
			continue
		if best == null or _target_position(p).x > _target_position(best).x + 1.0 \
				or (absf(_target_position(p).x - _target_position(best).x) <= 1.0 and _target_position(p).y < _target_position(best).y):
			best = p
	if best != null:
		return best
	return current_actor if current_actor in valid_targets else valid_targets[0]


func _target_position(p: CombatParticipant) -> Vector2:
	return combat_scene.view_by_participant[p].global_position


func _select_target(p: CombatParticipant) -> void:
	if not _targeting or not p in _valid_targets:
		return
	if _selected_target != null:
		combat_scene.view_by_participant[_selected_target].set_target_selected(false)
	_selected_target = p
	combat_scene.view_by_participant[p].set_target_selected(true)
	_set_help("%s      Enter: OK   Esc: back" % p.display_name)


func _targeting_input(event: InputEvent) -> void:
	# Souris : survol = choisir, clic gauche = valider (zone = cadre affiché autour de la cible).
	if event is InputEventMouseMotion or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		var hovered := _target_at(event.position)
		if hovered != null:
			_select_target(hovered)
			if event is InputEventMouseButton:
				get_viewport().set_input_as_handled()
				_confirm_target(hovered)
		return
	var direction := Vector2.ZERO
	if event.is_action_pressed("ui_left", true):
		direction = Vector2.LEFT
	elif event.is_action_pressed("ui_right", true):
		direction = Vector2.RIGHT
	elif event.is_action_pressed("ui_up", true):
		direction = Vector2.UP
	elif event.is_action_pressed("ui_down", true):
		direction = Vector2.DOWN
	elif event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		if _selected_target != null:
			_confirm_target(_selected_target)
		return
	else:
		return
	get_viewport().set_input_as_handled()
	var next := _find_target_in_direction(direction)
	if next != null:
		_select_target(next)


func _target_at(screen_point: Vector2) -> CombatParticipant:
	for p in _valid_targets:
		if combat_scene.view_by_participant[p].contains_screen_point(screen_point):
			return p
	return null


# Cible la plus proche dans la direction demandée. On pénalise l'écart de côté (x2)
# pour que « haut » préfère la cible juste au-dessus plutôt qu'une cible en diagonale.
func _find_target_in_direction(direction: Vector2) -> CombatParticipant:
	var from := _target_position(_selected_target)
	var best: CombatParticipant = null
	var best_score := INF
	for p in _valid_targets:
		if p == _selected_target:
			continue
		var delta := _target_position(p) - from
		var along := delta.dot(direction)
		if along <= 0.0:
			continue
		var score := along + absf(delta.cross(direction)) * 2.0
		if score < best_score:
			best_score = score
			best = p
	return best


func _confirm_target(clicked: CombatParticipant) -> void:
	_clear_targeting()
	var callback := pending_targets_callback
	pending_targets_callback = Callable()

	var targets: Array[CombatParticipant] = [clicked]
	callback.call(targets)


func _cancel_targeting() -> void:
	_clear_targeting()
	pending_targets_callback = Callable()
	if is_instance_valid(_focus_before_targeting):
		_focus_before_targeting.grab_focus()  # -> la ligne réaffiche sa description
	else:
		category_selector.grab_focus()


func _clear_targeting() -> void:
	_targeting = false
	_selected_target = null
	_valid_targets = []
	for view in _targetable_views:
		view.set_targetable(false)
	_targetable_views.clear()
