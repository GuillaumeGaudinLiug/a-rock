# skills_panel.gd — sous-menu Skills : utiliser une compétence hors combat.
extends MenuSubPanel
#
# Navigation : haut / bas = compétence, gauche / droite = lanceur,
#              Entrée = choisir la cible (fenêtre « sur qui ? »), Échap = recule.

const ROW_SCENE := preload("res://UI/scenes/MenuRowButton.tscn")

@onready var switcher: PartyMemberSwitcher = %Switcher
@onready var skill_rows: VBoxContainer = %SkillRows
@onready var empty_label: Label = %EmptyLabel
@onready var description_label: Label = %DescriptionLabel
@onready var hint_label: Label = %HintLabel
@onready var caster_ep_label: Label = %CasterEPLabel
@onready var caster_sp_label: Label = %CasterSPLabel
@onready var target_list: PartyTargetList = %TargetList

var selected_caster: CharacterInstance
var selected_skill: Skill
var _rows: Dictionary = {}  # Skill -> MenuRowButton
var _last_feedback := ""


func _ready() -> void:
	super._ready()
	switcher.character_changed.connect(_on_switcher_character_changed)
	target_list.target_chosen.connect(_on_target_list_target_chosen)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or target_list.visible:
		return
	if event.is_action_pressed("ui_left"):
		switcher.select_previous()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		switcher.select_next()
		get_viewport().set_input_as_handled()


func refresh() -> void:
	target_list.close()
	selected_skill = null
	switcher.set_party(GameData.party)
	_on_switcher_character_changed(switcher.get_character())


func grab_initial_focus() -> void:
	if not _rows.is_empty():
		(_rows.values()[0] as MenuRowButton).grab_focus()


func handle_cancel() -> bool:
	if target_list.visible:
		_close_target_list()
		return true
	return false


# --- Liste des compétences ---------------------------------------------------------

func _on_switcher_character_changed(character: CharacterInstance) -> void:
	selected_caster = character
	selected_skill = null
	_populate()
	grab_initial_focus()


func _populate() -> void:
	for child in skill_rows.get_children():
		skill_rows.remove_child(child)
		child.queue_free()
	_rows.clear()

	for skill in selected_caster.available_skills:
		var row: MenuRowButton = ROW_SCENE.instantiate()
		skill_rows.add_child(row)
		row.pressed.connect(_on_skill_row_pressed.bind(skill))
		row.focus_entered.connect(_on_skill_row_focused.bind(skill))
		_rows[skill] = row
	link_vertical_loop(_rows.values())
	_update_rows()

	empty_label.visible = _rows.is_empty()
	description_label.text = ""
	hint_label.text = ""


func _update_rows() -> void:
	for skill: Skill in _rows:
		var row: MenuRowButton = _rows[skill]
		var ep_cost := skill.get_ep_cost(selected_caster)
		var sp_cost := skill.get_sp_cost(selected_caster)
		row.set_icon(selected_caster.get_skill_icon(skill))
		if skill.is_passive:
			row.set_texts(skill.skill_name, "", "Passive")
		else:
			row.set_texts(skill.skill_name, "EP %d" % ep_cost if ep_cost > 0 else "", "SP %d" % sp_cost if sp_cost > 0 else "")
		row.set_dimmed(not _is_usable_here(skill))
		row.set_available(_has_resources(skill))
	switcher.refresh_texts()
	caster_ep_label.text = "%d/%d" % [selected_caster.current_ep, selected_caster.max_ep]
	caster_sp_label.text = "%d/%d" % [selected_caster.current_sp, selected_caster.max_sp]


# Même règle que CharacterInstance.try_use_skill : l'état courant est MENU.
func _is_usable_here(skill: Skill) -> bool:
	return not skill.is_passive and not skill.effects.is_empty() and skill.is_usable_in(GameManager.current_state)


func _has_resources(skill: Skill) -> bool:
	return selected_caster.current_ep >= skill.get_ep_cost(selected_caster) \
		and selected_caster.current_sp >= skill.get_sp_cost(selected_caster)


func _on_skill_row_focused(skill: Skill) -> void:
	description_label.text = skill.description
	hint_label.text = _use_problem(skill) if _use_problem(skill) != "" else "Enter: use %s" % skill.skill_name


func _use_problem(skill: Skill) -> String:
	if skill.is_passive:
		return "Passive skill: always active."
	if not _is_usable_here(skill):
		return "Can't be used outside of combat."
	if not _has_resources(skill):
		return "Not enough EP / SP."
	return ""


func _on_skill_row_pressed(skill: Skill) -> void:
	if _use_problem(skill) != "":
		hint_label.text = _use_problem(skill)
		return
	selected_skill = skill
	target_list.open("Use %s on:" % skill.skill_name, GameData.party)


# --- Utilisation sur une cible -------------------------------------------------------

func _on_target_list_target_chosen(target: CharacterInstance) -> void:
	var skill := selected_skill
	_last_feedback = ""
	# Les effets annoncent leur résultat sur EffectSignalBus : on écoute le temps de l'utilisation.
	EffectSignalBus.effect_applied.connect(_on_effect_applied)
	var used := selected_caster.try_use_skill(skill, { "target": target })
	EffectSignalBus.effect_applied.disconnect(_on_effect_applied)

	_update_rows()
	target_list.refresh_values()
	# On reste sur le choix de cible tant que la compétence est encore utilisable (comme dans FF).
	if not _has_resources(skill):
		_close_target_list()
	# Message écrit APRÈS la fermeture : le retour du focus sur la ligne réécrit l'aide.
	if used:
		hint_label.text = "%s on %s%s" % [skill.skill_name, target.character_name, (": " + _last_feedback) if _last_feedback != "" else "."]
	else:
		hint_label.text = "Can't use %s." % skill.skill_name


func _on_effect_applied(_target, result: EffectResult) -> void:
	if result.value_label != "":
		_last_feedback = result.value_label


func _close_target_list() -> void:
	target_list.close()
	if selected_skill != null and _rows.has(selected_skill):
		(_rows[selected_skill] as MenuRowButton).grab_focus()
	selected_skill = null
