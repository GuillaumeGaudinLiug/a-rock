# item_effect_heal.gd
class_name HealRawEffect
extends AbstractEffect

@export var amount: int = 20
@export_range(0.0, 1.0, 0.01) var percentage: float = 0.1


func _execute(context: Dictionary, result : EffectResult) -> void:
	var target = context.get("target")
	if target == null:
		return
	# Un personnage KO (EP ou SP à 0) ne peut pas être soigné.
	# (CombatParticipant et CharacterInstance ont tous deux is_alive().)
	if not target.is_alive():
		result.hit = false
		result.kind = EffectResult.Kind.INFO
		result.value_label = "No effect"
		return
	
	var healing_amount :int = amount + target.max_ep * percentage
	result.value = healing_amount
	result.kind = EffectResult.Kind.HEAL
	target.current_ep = min(
		target.current_ep + healing_amount, target.max_ep
		)
