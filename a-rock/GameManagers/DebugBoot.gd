# DebugBoot.gd — autoload de debug, à placer EN DERNIER dans la liste des autoloads.
#
# Permet de lancer n'importe quelle scène (F6) avec les valeurs d'une sauvegarde,
# sans passer par l'écran titre et Load Game.
#
# Arguments de lancement (Debug > Customize Run Instances > Main Run Args) :
#   --save=0                                  -> slot joueur user://saves/slot_0.save
#   --save=res://debug/saves/desert_lvl5.save -> sauvegarde de test versionnée
#
# Inactif dans un jeu exporté (OS.is_debug_build() vaut false).
extends Node

const SAVE_ARG := "--save="


func _ready() -> void:
	if not OS.is_debug_build():
		return

	var save_value := _find_save_arg()
	if save_value == "":
		# Diagnostic : montre ce que l'éditeur a réellement transmis.
		print("DebugBoot : pas d'argument --save= (reçu : %s)" % [OS.get_cmdline_args() + OS.get_cmdline_user_args()])
		return

	var path := save_value
	var loaded := false
	if save_value.is_valid_int():
		# Par numéro : comme Load Game, les sauvegardes suivantes iront dans ce slot.
		path = SaveManager.get_slot_path(save_value.to_int())
		loaded = SaveManager.load_game(save_value.to_int())
	else:
		# Par chemin (sauvegarde de test) : une sauvegarde en jeu prendra un slot libre.
		loaded = SaveManager.load_game_from_path(path)

	if not loaded:
		push_warning("DebugBoot : impossible de charger %s" % path)
		return

	# Lancée en F6, une scène d'exploration ne passe pas par GameManager.goto_scene :
	# on met l'état qu'elle aurait eu. (L'écran titre remet TITLESCREEN dans son _ready.)
	GameManager.change_state(GameManager.GameState.EXPLORATION)
	print("DebugBoot : sauvegarde chargée -> %s" % path)


# Cherche l'argument avec ou sans séparateur "--" (selon la façon dont il est passé).
func _find_save_arg() -> String:
	for arg in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if arg.begins_with(SAVE_ARG):
			return arg.trim_prefix(SAVE_ARG)
	return ""
