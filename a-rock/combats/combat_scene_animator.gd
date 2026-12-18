extends Node2D
class_name CombatSceneAnimator

var view_by_participant: Dictionary = {}
@onready var vfx_layer: Node2D = $VfxLayer

# Trouve l'animation du skill
func _play_action_animation(actor: CombatParticipant, action: CombatAction) -> void:
	var view: CombatTargetView = view_by_participant.get(actor)
	if view == null:
		return

	# Animation propre au skill, sinon animation de combat par défaut
	var frames: SpriteFrames = null
	if action.type == CombatAction.ActionType.SKILL and action.skill != null:
		frames = action.skill.get_animation_frames(actor.get_animation_set())
	if frames == null:
		frames = actor.get_animation_set().get_frames(CombatAnimationSet.State.COMBAT)

	# Pas d'animation fournie (ex. ennemis sans animation d'attaque) : on garde l'animation
	# en cours. Affecter null viderait l'AnimatedSprite2D, qui ne dessinerait plus rien.
	if frames == null or not frames.has_animation("default"):
		return
	view.sprite.sprite_frames = frames
	view.sprite.play("default")


# Damage animation
func _play_damage_animation(p: CombatParticipant) -> void:
	if not p.is_alive() or not p.is_player:
		return  # un participant déjà KO garde son animation KO, pas de "damage" par-dessus

	var view: CombatTargetView = view_by_participant.get(p)
	if view == null:
		return

	var frames := p.get_animation_set().get_frames(CombatAnimationSet.State.DAMAGE)
	if frames == null:
		return

	view.sprite.sprite_frames = frames
	if frames.has_animation("default"):
		view.sprite.play("default")

	await get_tree().create_timer(0.5).timeout

	if p.is_alive():
		var idle_frames := p.get_idle_frames()
		view.sprite.sprite_frames = idle_frames
		if idle_frames != null and idle_frames.has_animation("default"):
			view.sprite.play("default")


func play_skill_vfx(actor: CombatParticipant, targets: Array[CombatParticipant], sequence: Array[VfxStep]) -> void:
	print("Enter play skill vfx")
	if sequence.is_empty():
		return

	var caster_view: CombatTargetView = view_by_participant.get(actor)

	for target in targets:
		var target_view: CombatTargetView = view_by_participant.get(target)
		var context := {
			"caster_view": caster_view,
			"target_view": target_view,
			"vfx_parent": self,  # CombatScene elle-même, garantie d'être la bonne scène
		}
		for step in sequence:
			step.play(context)


func _flash_hit(sprite: AnimatedSprite2D, target: CombatParticipant) -> void:
	if !target.is_player:
		var tween := create_tween()
		tween.tween_property(sprite, "modulate", Color.RED, 0.05)
		tween.tween_property(sprite, "modulate", Color.WHITE, 0.15)


# Retour à l'animation idle
func _reset_to_idle(p: CombatParticipant) -> void:
	var view: CombatTargetView = view_by_participant.get(p)
	if view == null or not p.is_alive():
		return  # un participant KO garde son animation KO, pas l'idle
	var frames := p.get_idle_frames()
	view.sprite.sprite_frames = frames
	if frames != null and frames.has_animation("default"):
		view.sprite.play("default")
