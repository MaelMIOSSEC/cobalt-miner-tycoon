class_name HowToPlayModal
extends CanvasLayer

## Modale "Comment jouer" : rappel concis des règles de minage et des commandes.

signal closed

@onready var backdrop: ColorRect = $Root/Backdrop
@onready var main_panel: PanelContainer = $Root/CenterContainer/MainPanel
@onready var eyebrow_label: Label = $Root/CenterContainer/MainPanel/Margin/MainVBox/Header/TitleVBox/Eyebrow
@onready var title_label: Label = $Root/CenterContainer/MainPanel/Margin/MainVBox/Header/TitleVBox/TitleLabel
@onready var close_button: Button = $Root/CenterContainer/MainPanel/Margin/MainVBox/Header/CloseButton
@onready var rules_panel: PanelContainer = $Root/CenterContainer/MainPanel/Margin/MainVBox/Body/RulesPanel
@onready var rules_title: Label = $Root/CenterContainer/MainPanel/Margin/MainVBox/Body/RulesPanel/RulesVBox/SectionTitle
@onready var steps_list: VBoxContainer = $Root/CenterContainer/MainPanel/Margin/MainVBox/Body/RulesPanel/RulesVBox/StepsList
@onready var controls_panel: PanelContainer = $Root/CenterContainer/MainPanel/Margin/MainVBox/Body/ControlsPanel
@onready var controls_title: Label = $Root/CenterContainer/MainPanel/Margin/MainVBox/Body/ControlsPanel/ControlsVBox/SectionTitle
@onready var keys_list: VBoxContainer = $Root/CenterContainer/MainPanel/Margin/MainVBox/Body/ControlsPanel/ControlsVBox/KeysList


func _ready() -> void:
	visible = false
	_apply_styles()
	_populate_rules()
	_populate_controls()
	close_button.pressed.connect(close_modal)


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


func _apply_styles() -> void:
	var frame: StyleBoxFlat = UIStyle.make_box(
		UIPalette.SURFACE_PANEL,
		UIPalette.COPPER_PRIMARY,
		2,
		UIPalette.RADIUS_LG,
		18,
		0,
		0
	)
	main_panel.add_theme_stylebox_override("panel", frame)
	eyebrow_label.add_theme_color_override("font_color", UIPalette.COPPER_BRIGHT)
	title_label.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)

	var sub_box: StyleBoxFlat = UIStyle.make_box(UIPalette.SURFACE_INSET, UIPalette.COPPER_BORDER_SOFT, 1, UIPalette.RADIUS_MD, 0, 14, 12)
	rules_panel.add_theme_stylebox_override("panel", sub_box)
	controls_panel.add_theme_stylebox_override("panel", sub_box)

	rules_title.add_theme_color_override("font_color", UIPalette.AMBER_WARM)
	controls_title.add_theme_color_override("font_color", UIPalette.COBALT_GLOW)
	UIStyle.apply_button_variant(close_button, "secondary")


func _populate_rules() -> void:
	var cards: Array[Dictionary] = [
		{
			"title": "1. Forez les strates géologiques",
			"desc": "Creusez sous la clairière pour traverser la terre, le calcaire, le granit et atteindre le basalte de cobalt.",
			"accent": UIPalette.COPPER_BRIGHT,
		},
		{
			"title": "2. Extrayez les filons & trésors",
			"desc": "Fer, Or, Cobalt électrique et Diamant : plus vous descendez, plus les minerais rapportent. Ouvrez les coffres enfouis !",
			"accent": UIPalette.COBALT_ELECTRIC,
		},
		{
			"title": "3. Livrez & améliorez à la Trémie",
			"desc": "Remontez au sas blindé des geôliers [E] pour expédier vos minerais, acheter outils, robots IA (4 max), foreuses verticales (3 max), tapis roulants [B] et recharger gratuitement jetpack & torches.",
			"accent": UIPalette.SUCCESS,
		},
		{
			"title": "4. Surveillez votre autonomie",
			"desc": "Gardez du carburant jetpack pour remonter. En cas de blocage, maintenez [R] pour un rappel d'urgence (vide le sac non vendu).",
			"accent": UIPalette.URGENT,
		},
	]

	for item: Dictionary in cards:
		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", UIStyle.make_card_box(item["accent"] as Color))
		steps_list.add_child(card)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 3)
		card.add_child(vb)

		var t: Label = Label.new()
		t.text = String(item["title"])
		t.add_theme_font_size_override("font_size", 14)
		t.add_theme_color_override("font_color", (item["accent"] as Color).lerp(UIPalette.TEXT_PRIMARY, 0.45))
		vb.add_child(t)

		var d: Label = Label.new()
		d.text = String(item["desc"])
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.add_theme_font_size_override("font_size", 12)
		d.add_theme_color_override("font_color", UIPalette.TEXT_SECONDARY)
		vb.add_child(d)


func _populate_controls() -> void:
	var bindings: Array[Array] = [
		["Z Q S D / Flèches", "Se déplacer"],
		["Espace (maintenir)", "Sauter / Activer le jetpack"],
		["Clic Gauche", "Creuser la roche & extraire les filons"],
		["F  ou  Clic Droit", "Poser une torche murale"],
		["L", "Allumer / éteindre la lampe frontale"],
		["G", "Lancer un bâton de dynamite"],
		["E", "Interagir (Comptoir & Coffres)"],
		["R (maintenir 1.5 s)", "Rappel d'urgence en surface"],
		["Échap", "Menu Pause / Libérer le curseur"],
	]

	for entry: Array in bindings:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		keys_list.add_child(row)

		var key_badge: PanelContainer = PanelContainer.new()
		key_badge.custom_minimum_size = Vector2(150, 0)
		key_badge.add_theme_stylebox_override(
			"panel",
			UIStyle.make_box(UIPalette.SURFACE_ELEVATED, UIPalette.COPPER_PRIMARY, 1, UIPalette.RADIUS_SM, 0, 10, 5)
		)
		row.add_child(key_badge)

		var key_lbl: Label = Label.new()
		key_lbl.text = String(entry[0])
		key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key_lbl.add_theme_font_size_override("font_size", 12)
		key_lbl.add_theme_color_override("font_color", UIPalette.AMBER_WARM)
		key_badge.add_child(key_lbl)

		var action_lbl: Label = Label.new()
		action_lbl.text = String(entry[1])
		action_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		action_lbl.add_theme_font_size_override("font_size", 13)
		action_lbl.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
		row.add_child(action_lbl)
