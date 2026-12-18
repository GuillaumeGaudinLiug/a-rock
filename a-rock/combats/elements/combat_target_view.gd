class_name CombatTargetView
extends Node2D

const TARGET_PADDING := 2.0                                # marge du cadre autour du sprite (pixels du monde)
const TARGETABLE_COLOR := Color(1, 1, 1, 0.3)             # cible possible : cadre pâle
const SELECTED_COLOR := Color(1.0, 0.9, 0.2, 1.0)         # cible choisie : cadre jaune + main

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var target_frame: NinePatchRect = $TargetFrame
@onready var target_cursor: Sprite2D = $TargetCursor
@onready var status_icons: HBoxContainer = $StatusIcons
@onready var stat_bars: VBoxContainer = $StatBars
@onready var ep_bar: TextureProgressBar = $StatBars/EpRow/EpBar
@onready var sp_bar: TextureProgressBar = $StatBars/SpRow/SpBar
@onready var ep_label: Label = $StatBars/EpRow/EpLabel
@onready var sp_label: Label = $StatBars/SpRow/SpLabel
@onready var enemy_stat_bars: VBoxContainer = $EnemyStatsBar
@onready var enemy_ep_bar: TextureProgressBar = $EnemyStatsBar/EnemyEpBar
@onready var enemy_sp_bar: TextureProgressBar = $EnemyStatsBar/EnemySpBar
@onready var active_turn_indicator: Sprite2D = $ActiveTurnIndicator

var participant: CombatParticipant


func _ready() -> void:
	set_process(false)  # _process ne sert qu'à animer la main
	set_targetable(false)
	set_active_turn(false)


func setup(p: CombatParticipant) -> void:
	participant = p
	
	#Stat visible 
	stat_bars.visible = p.is_player
	# enemy bars visible with passive skill
	enemy_stat_bars.visible = CombatManager.reveal_enemy_stats
	if p.is_player:
		ep_bar.max_value = p.max_ep
		sp_bar.max_value = p.max_sp
		ep_label.text = "%d/%d" % [p.current_ep, p.max_ep]
		sp_label.text = "%d/%d" % [p.current_sp, p.max_sp]

	if not p.is_player:
		enemy_ep_bar.max_value = p.max_ep
		enemy_sp_bar.max_value = p.max_sp

	_apply_pixel_scale.call_deferred()

	refresh_stat_bars()
	refresh_status_icons()


func set_targetable(is_targetable: bool) -> void:
	if is_targetable:
		_fit_target_area()
	target_frame.visible = is_targetable
	target_frame.modulate = TARGETABLE_COLOR
	if not is_targetable:
		set_target_selected(false)


# Cible actuellement choisie (clavier ou survol souris) : cadre jaune + main qui pointe.
func set_target_selected(is_selected: bool) -> void:
	target_frame.modulate = SELECTED_COLOR if is_selected else TARGETABLE_COLOR
	target_cursor.visible = is_selected
	set_process(is_selected)


func _process(_delta: float) -> void:
	target_cursor.frame = int(Time.get_ticks_msec() / 250.0) % 2  # la main « tapote »


# Rectangle du sprite dans le repère de la vue (pixels du monde).
func get_sprite_rect() -> Rect2:
	var frames := sprite.sprite_frames
	if frames == null or not frames.has_animation(sprite.animation) or frames.get_frame_count(sprite.animation) == 0:
		return Rect2(-16, -16, 32, 32)
	var size := frames.get_frame_texture(sprite.animation, 0).get_size() * sprite.scale.abs()
	var top_left := sprite.position + sprite.offset * sprite.scale
	if sprite.centered:
		top_left -= size / 2.0
	return Rect2(top_left, size)


# Zone cliquable = rectangle du cadre visible : ce que le joueur voit encadré est exactement
# ce qu'il peut cliquer. (Pas d'Area2D : le picking physique ne tourne pas quand l'arbre
# est en pause, ce qui est le cas pendant tout le combat.)
func get_target_rect() -> Rect2:
	return get_sprite_rect().grow(TARGET_PADDING)


# Point en coordonnées du viewport (event.position d'un clic) -> est-il dans la zone ?
func contains_screen_point(screen_point: Vector2) -> bool:
	return get_target_rect().has_point(get_global_transform_with_canvas().affine_inverse() * screen_point)


func _fit_target_area() -> void:
	var rect := get_target_rect()
	var ui_scale := _ui_scale()
	target_frame.scale = ui_scale
	target_frame.position = rect.position
	target_frame.size = rect.size / ui_scale
	# Main à gauche de la cible, qui pointe vers la droite (comme FF).
	var hand_size := Vector2(target_cursor.texture.get_width() / float(target_cursor.hframes), target_cursor.texture.get_height())
	target_cursor.scale = ui_scale
	target_cursor.position = Vector2(rect.position.x - hand_size.x * ui_scale.x, rect.get_center().y - hand_size.y * ui_scale.y / 2.0).round()


func refresh_stat_bars() -> void:
	if participant == null or not participant.is_player:
		return
	ep_bar.value = participant.current_ep
	sp_bar.value = participant.current_sp
	enemy_ep_bar.value = participant.current_ep
	enemy_sp_bar.value = participant.current_sp
	ep_label.text = "%d/%d" % [participant.current_ep, participant.max_ep]
	sp_label.text = "%d/%d" % [participant.current_sp, participant.max_sp]


func refresh_status_icons() -> void:
	for child in status_icons.get_children():
		child.free()

	if participant == null:
		return

	for instance in participant.active_statuses:
		if instance.status.icon == null:
			continue
		var icon_rect := TextureRect.new()
		icon_rect.texture = instance.status.icon
		icon_rect.custom_minimum_size = Vector2(16, 16)
		status_icons.add_child(icon_rect)


func set_active_turn(is_active: bool) -> void:
	active_turn_indicator.visible = is_active

func set_defeated() -> void:
	set_targetable(false)
	set_active_turn(false)

	for child in status_icons.get_children():
		child.free()

	if participant.is_player:
		# Reste visible, juste grisé pour indiquer l'état KO
		sprite.modulate = Color(0.681, 0.681, 0.681, 1.0)
	else:
		# Disparaît complètement de l'écran
		stat_bars.visible = false
		var tween := create_tween()
		tween.tween_property(sprite, "modulate", Color(0.341, 0.0, 0.0, 1.0), 0.4)
		tween.tween_property(sprite, "modulate:a", 0.0, 0.4)
		tween.tween_callback(func(): visible = false)


# Les jauges sont des éléments d'interface pixel art : 1 pixel source = 2 pixels écran,
# quel que soit le zoom de la caméra de combat (sinon pixels irréguliers ou flous).
func _apply_pixel_scale() -> void:
	var ui_scale := _ui_scale()
	stat_bars.scale = ui_scale
	enemy_stat_bars.scale = ui_scale


# Échelle qui donne 2 pixels écran par pixel d'interface, quel que soit le zoom de la caméra.
func _ui_scale() -> Vector2:
	var screen_scale := get_global_transform_with_canvas().get_scale()
	if screen_scale.x <= 0.0 or screen_scale.y <= 0.0:
		return Vector2.ONE
	return Vector2(2.0, 2.0) / screen_scale
