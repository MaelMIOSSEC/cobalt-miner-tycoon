class_name HowToPlayModal
extends CanvasLayer

## Menu « Comment Jouer » — Manuel de l'Enclos (Écran 6 — maquettes_ui.html) :
## - Coque modale industrielle avec bande de chantier 5 px
## - Rangée haute : 4 cartes numérotées de la boucle de jeu (Étape 01 à Étape 04 or)
## - Rangée basse : Tableau 2 colonnes des raccourcis clavier (keycaps clairs) à gauche
##   + 3 cartes de règles vitales à bordure colorée (Cobalt, Orange, Rouge) à droite.

signal closed

@onready var backdrop: ColorRect = $Root/Backdrop
@onready var main_panel: PanelContainer = $Root/MainPanel
@onready var shell_vbox: VBoxContainer = $Root/MainPanel/ShellVBox


func _ready() -> void:
	visible = false
	_build_ui()


func open_modal() -> void:
	visible = true
	UIStyle.animate_modal_open(main_panel, backdrop)


func close_modal() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause"):
		close_modal()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	main_panel.add_theme_stylebox_override("panel", UIStyle.make_modal_shell_box())
	shell_vbox.add_child(UIStyle.make_hazard_stripe_bar(5.0))

	_build_header()
	_build_body()
	_build_footer()


func _build_header() -> void:
	var header: PanelContainer = PanelContainer.new()
	header.add_theme_stylebox_override("panel", UIStyle.make_modal_header_box(false))
	shell_vbox.add_child(header)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	header.add_child(hbox)

	var icon_box: PanelContainer = PanelContainer.new()
	icon_box.custom_minimum_size = Vector2(34.0, 34.0)
	icon_box.add_theme_stylebox_override("panel", UIStyle.make_icon_tile_box(UIPalette.AMBER))
	hbox.add_child(icon_box)
	icon_box.add_child(UIStyle.make_icon(HudIcon.IconType.HELP, 18.0, UIPalette.AMBER))

	var title_vb: VBoxContainer = VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 1)
	hbox.add_child(title_vb)

	var title_lbl: Label = Label.new()
	title_lbl.text = "COMMENT JOUER — MANUEL DE L'ENCLOS"
	title_lbl.add_theme_font_size_override("font_size", 18)
	title_lbl.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	title_vb.add_child(title_lbl)

	var sub_lbl: Label = Label.new()
	sub_lbl.text = "Comprendre l'extraction Marching Cubes, la trémie des geôliers, l'automatisation et les commandes"
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_lbl.add_theme_font_size_override("font_size", 10)
	sub_lbl.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
	title_vb.add_child(sub_lbl)

	var goal_pill: PanelContainer = PanelContainer.new()
	goal_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	goal_pill.add_theme_stylebox_override(
		"panel",
		UIStyle.make_box(Color(0.2196, 0.7412, 0.9725, 0.10), Color(0.2196, 0.7412, 0.9725, 0.35), 1, 9, 0, 12, 6)
	)
	hbox.add_child(goal_pill)
	var g_lbl: Label = Label.new()
	g_lbl.text = "Objectif Final : 1 000 000 €"
	g_lbl.add_theme_font_size_override("font_size", 11)
	g_lbl.add_theme_color_override("font_color", UIPalette.COBALT_ELECTRIC)
	goal_pill.add_child(g_lbl)

	var close_btn: Button = Button.new()
	close_btn.text = "[ESC] Fermer"
	close_btn.custom_minimum_size = Vector2(96.0, 32.0)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_btn.add_theme_font_size_override("font_size", 11)
	UIStyle.apply_button_variant(close_btn, "secondary")
	close_btn.pressed.connect(close_modal)
	hbox.add_child(close_btn)


func _build_body() -> void:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shell_vbox.add_child(scroll)

	var margin: MarginContainer = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	scroll.add_child(margin)

	var body_vb: VBoxContainer = VBoxContainer.new()
	body_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_vb.add_theme_constant_override("separation", 12)
	margin.add_child(body_vb)

	# 4 ÉTAPES DE LA BOUCLE DE JEU
	var steps_row: HBoxContainer = HBoxContainer.new()
	steps_row.add_theme_constant_override("separation", 10)
	body_vb.add_child(steps_row)

	var steps_data: Array[Dictionary] = [
		{
			"num": "ÉTAPE 01",
			"title": "CREUSER LA PLAINE",
			"desc": "Excave le terrain déformable en profondeur pour traverser terre, calcaire, granit et atteindre le basalte de cobalt.",
			"icon": HudIcon.IconType.PICKAXE,
			"col": UIPalette.AMBER,
			"gold": false,
		},
		{
			"num": "ÉTAPE 02",
			"title": "VENDRE À LA TRÉMIE",
			"desc": "Remonte au sas blindé [E] pour expédier Fer, Or, Cobalt et Diamant. Jetpack & torches sont rechargés gratuitement.",
			"icon": HudIcon.IconType.COBALT_CRYSTAL,
			"col": UIPalette.COBALT_ELECTRIC,
			"gold": false,
		},
		{
			"num": "ÉTAPE 03",
			"title": "AUTOMATISER",
			"desc": "Déploie jusqu'à 4 Robots IA et pose Foreuses (3 max) + Tapis roulants [B] pour générer un flux continu.",
			"icon": HudIcon.IconType.DRILL_MACHINE,
			"col": UIPalette.HAZARD_ORANGE,
			"gold": false,
		},
		{
			"num": "ÉTAPE 04",
			"title": "ACHETER TA LIBERTÉ",
			"desc": "Améliore tes outils et ton équipement pour accumuler 1 000 000 € et briser ton enfermement dans l'enclos.",
			"icon": HudIcon.IconType.STAR,
			"col": UIPalette.GOLD,
			"gold": true,
		},
	]

	for st: Dictionary in steps_data:
		var is_gold: bool = bool(st["gold"])
		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if is_gold:
			card.add_theme_stylebox_override(
				"panel",
				UIStyle.make_box(Color(0.165, 0.148, 0.118, 1.0), Color(0.9843, 0.7490, 0.1412, 0.55), 1, 11, 0, 12, 10)
			)
		else:
			card.add_theme_stylebox_override("panel", UIStyle.make_section_card_box(12, 10))
		steps_row.add_child(card)

		var c_vb: VBoxContainer = VBoxContainer.new()
		c_vb.add_theme_constant_override("separation", 6)
		card.add_child(c_vb)

		var top: HBoxContainer = HBoxContainer.new()
		c_vb.add_child(top)
		var pill: PanelContainer = PanelContainer.new()
		pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pill.add_theme_stylebox_override("panel", UIStyle.make_section_pill_box(UIPalette.AMBER))
		top.add_child(pill)
		var n_lbl: Label = Label.new()
		n_lbl.text = String(st["num"])
		n_lbl.add_theme_font_size_override("font_size", 9)
		n_lbl.add_theme_color_override("font_color", UIPalette.AMBER)
		pill.add_child(n_lbl)

		var sp: Control = Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(sp)

		var ico_box: PanelContainer = PanelContainer.new()
		ico_box.custom_minimum_size = Vector2(28.0, 28.0)
		ico_box.add_theme_stylebox_override(
			"panel",
			UIStyle.make_box(Color(0.106, 0.118, 0.137, 1.0), UIPalette.GOLD if is_gold else UIPalette.SLATE_BORDER, 1, 7, 0, 4, 4)
		)
		top.add_child(ico_box)
		ico_box.add_child(UIStyle.make_icon(st["icon"] as HudIcon.IconType, 16.0, st["col"] as Color))

		var t_lbl: Label = Label.new()
		t_lbl.text = String(st["title"])
		t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t_lbl.add_theme_font_size_override("font_size", 12)
		t_lbl.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
		c_vb.add_child(t_lbl)

		var d_lbl: Label = Label.new()
		d_lbl.text = String(st["desc"])
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_lbl.add_theme_font_size_override("font_size", 10)
		d_lbl.add_theme_color_override("font_color", UIPalette.TEXT_SECONDARY)
		c_vb.add_child(d_lbl)

	# RANGÉE BASSE : COMMANDES À GAUCHE + RÈGLES VITALES À DROITE
	var bottom_row: HBoxContainer = HBoxContainer.new()
	bottom_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bottom_row.add_theme_constant_override("separation", 14)
	body_vb.add_child(bottom_row)

	# Gauche : Commandes
	var ctrl_card: PanelContainer = PanelContainer.new()
	ctrl_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl_card.size_flags_stretch_ratio = 1.10
	ctrl_card.add_theme_stylebox_override("panel", UIStyle.make_section_card_box(14, 10))
	bottom_row.add_child(ctrl_card)

	var ctrl_vb: VBoxContainer = VBoxContainer.new()
	ctrl_vb.add_theme_constant_override("separation", 8)
	ctrl_card.add_child(ctrl_vb)

	_make_sec_head(ctrl_vb, HudIcon.IconType.KEYBOARD, UIPalette.COBALT_ELECTRIC, "COMMANDES & RACCOURCIS CLAVIER", "AZERTY / SOURIS")

	var keys_grid: GridContainer = GridContainer.new()
	keys_grid.columns = 2
	keys_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	keys_grid.add_theme_constant_override("h_separation", 8)
	keys_grid.add_theme_constant_override("v_separation", 6)
	ctrl_vb.add_child(keys_grid)

	var bindings: Array[Array] = [
		["Se déplacer", ["Z", "Q", "S", "D"]],
		["Sauter / Jetpack", ["Espace"]],
		["Miner / Creuser", ["Clic G"]],
		["Poser une torche", ["F"]],
		["Lampe frontale", ["L"]],
		["Lancer dynamite", ["G"]],
		["Trémie & Coffres", ["E"]],
		["Construction auto", ["B"]],
		["Rappel surface", ["R"]],
		["Vue 1re / 3e pers.", ["V"]],
		["Établi rapide", ["TAB"]],
		["Menu Pause", ["ESC"]],
	]

	for entry: Array in bindings:
		var item: PanelContainer = PanelContainer.new()
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.add_theme_stylebox_override("panel", UIStyle.make_row_card_box(UIPalette.SLATE_BORDER_SOFT, 10, 6))
		keys_grid.add_child(item)

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		item.add_child(row)

		var act: Label = Label.new()
		act.text = String(entry[0])
		act.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		act.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		act.add_theme_font_size_override("font_size", 10)
		act.add_theme_color_override("font_color", UIPalette.TEXT_LIGHT)
		row.add_child(act)

		var keys_hb: HBoxContainer = HBoxContainer.new()
		keys_hb.add_theme_constant_override("separation", 3)
		row.add_child(keys_hb)
		for k_txt: String in (entry[1] as Array):
			keys_hb.add_child(UIStyle.make_keycap_light(k_txt, 9))

	# Droite : Règles vitales & Conseils
	var tips_card: PanelContainer = PanelContainer.new()
	tips_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tips_card.size_flags_stretch_ratio = 0.90
	tips_card.add_theme_stylebox_override("panel", UIStyle.make_section_card_box(14, 10))
	bottom_row.add_child(tips_card)

	var tips_vb: VBoxContainer = VBoxContainer.new()
	tips_vb.add_theme_constant_override("separation", 8)
	tips_card.add_child(tips_vb)

	_make_sec_head(tips_vb, HudIcon.IconType.WARNING, UIPalette.HAZARD_ORANGE, "RÈGLES VITALES & CONSEILS", "SURVIE MINIÈRE")

	var tips_data: Array[Dictionary] = [
		{
			"title": "DURETÉ DES STRATES & ALLIAGES",
			"desc": "Plus tu descends, plus la roche durcit (Terre → Calcaire → Granit → Basalte). Forge de nouveaux outils et monte tes niveaux d'alliage à l'Établi pour forer les filons profonds.",
			"accent": UIPalette.COBALT_ELECTRIC,
		},
		{
			"title": "LOGISTIQUE & AUTOMATISATION [B]",
			"desc": "Relie tes foreuses verticales à la trémie via des tapis roulants modulaires (Droit, Virages 90°, Pentes) avec snap magnétique. Les robots IA se téléportent vendre automatiquement.",
			"accent": UIPalette.HAZARD_ORANGE,
		},
		{
			"title": "AUTONOMIE & RAPPEL D'URGENCE [R]",
			"desc": "Surveille toujours ton carburant jetpack avant de descendre profondément. Maintenir [R] 1,5 s te ramène devant la trémie mais vide ton sac de minerais non vendus.",
			"accent": UIPalette.URGENT,
		},
	]

	for td: Dictionary in tips_data:
		var t_panel: PanelContainer = PanelContainer.new()
		t_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		t_panel.add_theme_stylebox_override("panel", UIStyle.make_card_box(td["accent"] as Color, UIPalette.SLATE_ROW))
		tips_vb.add_child(t_panel)

		var t_vb: VBoxContainer = VBoxContainer.new()
		t_vb.add_theme_constant_override("separation", 3)
		t_panel.add_child(t_vb)

		var tt: Label = Label.new()
		tt.text = String(td["title"])
		tt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tt.add_theme_font_size_override("font_size", 11)
		tt.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
		t_vb.add_child(tt)

		var dd: Label = Label.new()
		dd.text = String(td["desc"])
		dd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dd.add_theme_font_size_override("font_size", 10)
		dd.add_theme_color_override("font_color", UIPalette.TEXT_SECONDARY)
		t_vb.add_child(dd)


func _make_sec_head(parent: VBoxContainer, icon_type: HudIcon.IconType, icon_col: Color, title_text: String, pill_text: String) -> void:
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	parent.add_child(head)
	head.add_child(UIStyle.make_icon(icon_type, 14.0, icon_col))
	var t_lbl: Label = Label.new()
	t_lbl.text = title_text
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_lbl.add_theme_font_size_override("font_size", 11)
	t_lbl.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	head.add_child(t_lbl)
	var pill: PanelContainer = PanelContainer.new()
	pill.add_theme_stylebox_override("panel", UIStyle.make_section_pill_box(UIPalette.GOLD))
	head.add_child(pill)
	var p_lbl: Label = Label.new()
	p_lbl.text = pill_text
	p_lbl.add_theme_font_size_override("font_size", 9)
	p_lbl.add_theme_color_override("font_color", UIPalette.GOLD)
	pill.add_child(p_lbl)
	parent.add_child(HSeparator.new())


func _build_footer() -> void:
	var footer: PanelContainer = PanelContainer.new()
	footer.add_theme_stylebox_override("panel", UIStyle.make_modal_header_box(true))
	shell_vbox.add_child(footer)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	footer.add_child(hbox)

	hbox.add_child(UIStyle.make_keycap_dark("ESC", 9))
	var hint: Label = Label.new()
	hint.text = "Revenir au jeu"
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", UIPalette.TEXT_SECONDARY)
	hbox.add_child(hint)

	var cta: Button = Button.new()
	cta.text = "J'ai compris — Retourner miner"
	cta.custom_minimum_size = Vector2(210.0, 32.0)
	cta.add_theme_font_size_override("font_size", 11)
	UIStyle.apply_button_variant(cta, "primary")
	cta.pressed.connect(close_modal)
	hbox.add_child(cta)
