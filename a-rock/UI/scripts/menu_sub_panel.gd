# menu_sub_panel.gd — base commune des sous-menus du menu d'exploration
# (Status, Weapons, Skills, Inventory, End day).
#
# Interface utilisée par exploration_menu.gd :
#   refresh()             : relire les données (GameData) à l'ouverture ;
#   grab_initial_focus()  : placer le curseur ;
#   handle_cancel()       : Échap / X. Renvoie true si le panneau a fermé un niveau
#                           intérieur (choix de cible…) ; false = revenir au menu ;
#   keeps_main_page       : true = s'affiche PAR-DESSUS la page principale (fenêtre de dialogue).
class_name MenuSubPanel
extends PixelUIRoot

signal back_requested  # demande de retour au menu principal (bouton, fin d'action…)

@export var keeps_main_page := false


func refresh() -> void:
	pass


func grab_initial_focus() -> void:
	pass


func handle_cancel() -> bool:
	return false


# Haut / bas parcourent les contrôles en boucle ; gauche / droite restent sur place
# (le panneau peut les utiliser pour changer de personnage ou d'onglet).
static func link_vertical_loop(controls: Array) -> void:
	for i in controls.size():
		var control: Control = controls[i]
		var next_path := (controls[(i + 1) % controls.size()] as Control).get_path()
		var previous_path := (controls[(i - 1 + controls.size()) % controls.size()] as Control).get_path()
		control.focus_neighbor_bottom = next_path
		control.focus_neighbor_top = previous_path
		control.focus_next = next_path
		control.focus_previous = previous_path
		control.focus_neighbor_left = control.get_path()
		control.focus_neighbor_right = control.get_path()
