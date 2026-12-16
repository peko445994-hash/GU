class_name CombatHUD
extends CanvasLayer

## Warm Bronze-and-Parchment Frontier Guild HUD + Pre-Hunt Loadout + Tab Live Tuning & Sparring Drawer
## + Victory/Defeat Quest Report. Renders cleanly on CanvasLayer 10 above the Oil Post-Process shader.

@export var arena_path: NodePath = NodePath("../ArenaGlade")

var arena: ArenaGlade = null

# Core Containers
var _root: Control = null
var _hud_layer: Control = null
var _loadout_overlay: ColorRect = null
var _tuning_drawer: PanelContainer = null
var _result_overlay: ColorRect = null

# Top-Left Hunter Vitals
var _hp_red_bar: ProgressBar = null
var _hp_green_bar: ProgressBar = null
var _hp_lbl: Label = null
var _stamina_bar: ProgressBar = null
var _sharp_bar: ProgressBar = null
var _sharp_lbl: Label = null
var _spirit_bar: ProgressBar = null
var _spirit_lbl: Label = null
var _valor_row: HBoxContainer = null
var _valor_bar: ProgressBar = null
var _valor_lbl: Label = null
var _art_bars: Array[ProgressBar] = []
var _art_labels: Array[Label] = []
var _art_rows: Array[HBoxContainer] = []
var _meta_lbl: Label = null
var _fireblight_lbl: Label = null

# Top-Center Boss Panel
var _boss_hp_bar: ProgressBar = null
var _boss_name_lbl: Label = null
var _boss_tags_lbl: Label = null

# Top-Right Clock, Actions & Live Derivation Tree Panel
var _clock_lbl: Label = null
var _carts_lbl: Label = null
var _mute_btn: Button = null
var _combo_panel: PanelContainer = null
var _combo_stance_lbl: Label = null
var _combo_phase_lbl: Label = null
var _combo_rows: Array[HBoxContainer] = []
var _combo_key_lbls: Array[Label] = []
var _combo_move_lbls: Array[Label] = []

# Bottom Cheat-Sheet
var _cheatsheet_lbl: Label = null

# Loadout UI Controls
var _style_btns: Dictionary = {}
var _art1_opt: OptionButton = null
var _art2_opt: OptionButton = null
var _art2_row: HBoxContainer = null
var _armor_opt: OptionButton = null
var _armor_skills_lbl: Label = null
var _style_desc_lbl: Label = null

# Tuning Drawer Telemetry
var _telemetry_lbl: Label = null
var _tuning_open: bool = false

# Result Report Labels
var _result_title_lbl: Label = null
var _result_body_lbl: Label = null


func _ready() -> void:
	layer = 10
	arena = get_node_or_null(arena_path) as ArenaGlade
	_build_ui()
	GameState.mode_changed.connect(_on_mode_changed)
	_on_mode_changed(GameState.mode)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_tuning"):
		_toggle_tuning_drawer()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"toggle_pause"):
		if _tuning_open:
			_toggle_tuning_drawer(false)
		elif GameState.mode == &"playing":
			GameState.set_mode(&"loadout")
		elif GameState.mode == &"loadout" and arena != null:
			GameState.set_mode(&"playing")
		get_viewport().set_input_as_handled()


func _make_panel_style(bg: Color = Color(0.085, 0.072, 0.058, 0.90), border: Color = Color(0.68, 0.52, 0.28, 0.92), radius: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 3
	sb.border_width_bottom = 2
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


func _make_bar_style(fill: Color, bg: Color = Color(0.08, 0.07, 0.06, 0.92)) -> Array[StyleBoxFlat]:
	var sb_bg := StyleBoxFlat.new()
	sb_bg.bg_color = bg
	sb_bg.border_color = Color(0.45, 0.36, 0.22, 0.75)
	sb_bg.set_border_width_all(1)
	sb_bg.set_corner_radius_all(3)

	var sb_fg := StyleBoxFlat.new()
	sb_fg.bg_color = fill
	sb_fg.set_corner_radius_all(2)
	return [sb_bg, sb_fg]


func _style_bar(bar: ProgressBar, fill: Color, bg: Color = Color(0.08, 0.07, 0.06, 0.92)) -> void:
	var styles := _make_bar_style(fill, bg)
	bar.add_theme_stylebox_override("background", styles[0])
	bar.add_theme_stylebox_override("fill", styles[1])
	bar.show_percentage = false


func _set_bar_color(bar: ProgressBar, fill: Color) -> void:
	var sb := bar.get_theme_stylebox("fill")
	if sb is StyleBoxFlat and (sb as StyleBoxFlat).bg_color != fill:
		(sb as StyleBoxFlat).bg_color = fill


func _make_button(text: String, accent: bool = false) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(0, 34)
	var bg := Color(0.46, 0.30, 0.14, 0.95) if accent else Color(0.18, 0.15, 0.12, 0.92)
	var hov := Color(0.62, 0.42, 0.18, 0.98) if accent else Color(0.28, 0.23, 0.17, 0.96)
	var bdr := Color(0.92, 0.74, 0.40) if accent else Color(0.56, 0.44, 0.26)
	btn.add_theme_stylebox_override("normal", _make_panel_style(bg, bdr, 6))
	btn.add_theme_stylebox_override("hover", _make_panel_style(hov, Color(1.0, 0.84, 0.48), 6))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(bg.darkened(0.2), bdr, 6))
	btn.add_theme_color_override("font_color", Color(0.97, 0.93, 0.84))
	return btn


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_hud_layer = Control.new()
	_hud_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hud_layer)

	_build_hunter_panel()
	_build_boss_panel()
	_build_top_right_panel()
	_build_combo_route_panel()
	_build_bottom_cheatsheet()
	_build_tuning_drawer()
	_build_loadout_overlay()
	_build_result_overlay()


func _build_hunter_panel() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 16)
	panel.custom_minimum_size = Vector2(365, 0)
	panel.add_theme_stylebox_override("panel", _make_panel_style())
	_hud_layer.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	# Dual Green + Red Recoverable HP Bar
	var hp_head := HBoxContainer.new()
	vb.add_child(hp_head)
	var hp_tag := Label.new()
	hp_tag.text = "体力 HP"
	hp_tag.add_theme_color_override("font_color", Color(0.92, 0.85, 0.72))
	hp_head.add_child(hp_tag)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_head.add_child(sp)
	_hp_lbl = Label.new()
	_hp_lbl.text = "150 / 150"
	_hp_lbl.add_theme_color_override("font_color", Color(0.75, 0.95, 0.72))
	hp_head.add_child(_hp_lbl)

	var hp_stack := Control.new()
	hp_stack.custom_minimum_size = Vector2(0, 16)
	vb.add_child(hp_stack)

	_hp_red_bar = ProgressBar.new()
	_hp_red_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_red_bar.max_value = Hunter.MAX_HP
	_style_bar(_hp_red_bar, Color(0.84, 0.24, 0.18, 0.95))
	hp_stack.add_child(_hp_red_bar)

	_hp_green_bar = ProgressBar.new()
	_hp_green_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_green_bar.max_value = Hunter.MAX_HP
	_style_bar(_hp_green_bar, Color(0.32, 0.80, 0.36, 0.98), Color(0, 0, 0, 0))
	hp_stack.add_child(_hp_green_bar)

	# Stamina Bar
	_stamina_bar = ProgressBar.new()
	_stamina_bar.custom_minimum_size = Vector2(0, 10)
	_stamina_bar.max_value = Hunter.MAX_STAMINA
	_style_bar(_stamina_bar, Color(0.94, 0.74, 0.24))
	vb.add_child(_stamina_bar)

	# Sharpness Row
	var sh_row := HBoxContainer.new()
	vb.add_child(sh_row)
	_sharp_lbl = Label.new()
	_sharp_lbl.text = "白斩 100%"
	_sharp_lbl.custom_minimum_size = Vector2(88, 0)
	sh_row.add_child(_sharp_lbl)
	_sharp_bar = ProgressBar.new()
	_sharp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sharp_bar.custom_minimum_size = Vector2(0, 11)
	_sharp_bar.max_value = 100.0
	_style_bar(_sharp_bar, Color(0.95, 0.97, 1.0))
	sh_row.add_child(_sharp_bar)

	# Spirit Gauge Row
	var sp_row := HBoxContainer.new()
	vb.add_child(sp_row)
	_spirit_lbl = Label.new()
	_spirit_lbl.text = "炼气 · 素铁"
	_spirit_lbl.custom_minimum_size = Vector2(88, 0)
	sp_row.add_child(_spirit_lbl)
	_spirit_bar = ProgressBar.new()
	_spirit_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spirit_bar.custom_minimum_size = Vector2(0, 11)
	_spirit_bar.max_value = 100.0
	_style_bar(_spirit_bar, Color(0.96, 0.56, 0.22))
	sp_row.add_child(_spirit_bar)

	# Breaker Valor Y-Gauge Row
	_valor_row = HBoxContainer.new()
	vb.add_child(_valor_row)
	_valor_lbl = Label.new()
	_valor_lbl.text = "破势 Y 槽"
	_valor_lbl.custom_minimum_size = Vector2(88, 0)
	_valor_lbl.add_theme_color_override("font_color", Color(0.45, 0.85, 1.0))
	_valor_row.add_child(_valor_lbl)
	_valor_bar = ProgressBar.new()
	_valor_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_valor_bar.custom_minimum_size = Vector2(0, 11)
	_valor_bar.max_value = 100.0
	_style_bar(_valor_bar, LongbladeDB.VALOR_BLUE_COLOR)
	_valor_row.add_child(_valor_bar)

	# Secret Technique Slots (1 or 2)
	for i in range(2):
		var row := HBoxContainer.new()
		vb.add_child(row)
		var lbl := Label.new()
		lbl.text = "[%d] 奥义" % (i + 1)
		lbl.custom_minimum_size = Vector2(118, 0)
		lbl.add_theme_font_size_override("font_size", 13)
		row.add_child(lbl)
		var bar := ProgressBar.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size = Vector2(0, 10)
		bar.max_value = 100.0
		_style_bar(bar, Color(0.92, 0.76, 0.34))
		row.add_child(bar)
		_art_rows.append(row)
		_art_labels.append(lbl)
		_art_bars.append(bar)

	# Potions + Active Skills + Gamepad Summary
	_meta_lbl = Label.new()
	_meta_lbl.add_theme_font_size_override("font_size", 12)
	_meta_lbl.add_theme_color_override("font_color", Color(0.84, 0.78, 0.66))
	_meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_meta_lbl)

	_fireblight_lbl = Label.new()
	_fireblight_lbl.text = "🔥 火异常灼烧中! 连续翻滚 ×3 解除"
	_fireblight_lbl.add_theme_color_override("font_color", Color(1.0, 0.42, 0.18))
	_fireblight_lbl.visible = false
	vb.add_child(_fireblight_lbl)


func _build_boss_panel() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.offset_left = -255
	panel.offset_right = 255
	panel.offset_top = 16
	panel.offset_bottom = 94
	panel.add_theme_stylebox_override("panel", _make_panel_style())
	_hud_layer.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	panel.add_child(vb)

	var row := HBoxContainer.new()
	vb.add_child(row)
	_boss_name_lbl = Label.new()
	_boss_name_lbl.text = "炽镰龙 · 苍林幼体"
	_boss_name_lbl.add_theme_font_size_override("font_size", 17)
	_boss_name_lbl.add_theme_color_override("font_color", Color(0.98, 0.90, 0.74))
	row.add_child(_boss_name_lbl)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	_boss_tags_lbl = Label.new()
	_boss_tags_lbl.text = "巡猎"
	_boss_tags_lbl.add_theme_font_size_override("font_size", 13)
	_boss_tags_lbl.add_theme_color_override("font_color", Color(1.0, 0.66, 0.30))
	row.add_child(_boss_tags_lbl)

	_boss_hp_bar = ProgressBar.new()
	_boss_hp_bar.custom_minimum_size = Vector2(0, 16)
	_boss_hp_bar.max_value = IgnisScytheBoss.MAX_HP
	_style_bar(_boss_hp_bar, Color(0.84, 0.24, 0.16))
	vb.add_child(_boss_hp_bar)


func _build_top_right_panel() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -265
	panel.offset_right = -18
	panel.offset_top = 16
	panel.offset_bottom = 114
	panel.add_theme_stylebox_override("panel", _make_panel_style())
	_hud_layer.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	_clock_lbl = Label.new()
	_clock_lbl.text = "00:00"
	_clock_lbl.add_theme_font_size_override("font_size", 16)
	_clock_lbl.add_theme_color_override("font_color", Color(0.96, 0.90, 0.76))
	top.add_child(_clock_lbl)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	_carts_lbl = Label.new()
	_carts_lbl.text = "生命 3/3"
	_carts_lbl.add_theme_color_override("font_color", Color(0.98, 0.68, 0.42))
	top.add_child(_carts_lbl)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 6)
	vb.add_child(btns)
	var tune_btn := _make_button("调参[F1]")
	tune_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tune_btn.pressed.connect(func(): _toggle_tuning_drawer())
	btns.add_child(tune_btn)

	_mute_btn = _make_button("音效:开")
	_mute_btn.pressed.connect(_on_toggle_mute)
	btns.add_child(_mute_btn)

	var menu_btn := _make_button("配装")
	menu_btn.pressed.connect(func(): GameState.set_mode(&"loadout"))
	btns.add_child(menu_btn)


func _build_combo_route_panel() -> void:
	_combo_panel = PanelContainer.new()
	_combo_panel.name = "ComboRoutePanel"
	_combo_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_combo_panel.offset_left = -295
	_combo_panel.offset_right = -18
	_combo_panel.offset_top = 124
	_combo_panel.offset_bottom = 310
	_combo_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.07, 0.06, 0.82), Color(0.68, 0.52, 0.28, 0.85), 8))
	_hud_layer.add_child(_combo_panel)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 5)
	_combo_panel.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(hdr)

	_combo_stance_lbl = Label.new()
	_combo_stance_lbl.text = "收刀待机"
	_combo_stance_lbl.add_theme_font_size_override("font_size", 14)
	_combo_stance_lbl.add_theme_color_override("font_color", Color(0.98, 0.92, 0.78))
	_combo_stance_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_child(_combo_stance_lbl)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_child(sp)

	_combo_phase_lbl = Label.new()
	_combo_phase_lbl.text = "待机"
	_combo_phase_lbl.add_theme_font_size_override("font_size", 12)
	_combo_phase_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.36))
	_combo_phase_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_child(_combo_phase_lbl)

	var sep := HSeparator.new()
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(sep)

	for _i in range(6):
		var r := HBoxContainer.new()
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_theme_constant_override("separation", 8)
		vb.add_child(r)

		var kl := Label.new()
		kl.custom_minimum_size = Vector2(56, 0)
		kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		kl.add_theme_font_size_override("font_size", 12)
		kl.add_theme_stylebox_override("normal", _make_panel_style(Color(0.18, 0.14, 0.10, 0.95), Color(0.76, 0.58, 0.30, 0.85), 4))
		kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_child(kl)

		var ml := Label.new()
		ml.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ml.add_theme_font_size_override("font_size", 13)
		ml.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_child(ml)

		_combo_rows.append(r)
		_combo_key_lbls.append(kl)
		_combo_move_lbls.append(ml)


func _build_bottom_cheatsheet() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -540
	panel.offset_right = 540
	panel.offset_top = -54
	panel.offset_bottom = -14
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.07, 0.06, 0.80), Color(0.48, 0.38, 0.22, 0.75), 6))
	_hud_layer.add_child(panel)

	_cheatsheet_lbl = Label.new()
	_cheatsheet_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cheatsheet_lbl.add_theme_font_size_override("font_size", 13)
	_cheatsheet_lbl.add_theme_color_override("font_color", Color(0.92, 0.86, 0.74))
	panel.add_child(_cheatsheet_lbl)


func _build_tuning_drawer() -> void:
	_tuning_drawer = PanelContainer.new()
	_tuning_drawer.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_tuning_drawer.offset_left = -345
	_tuning_drawer.offset_right = -18
	_tuning_drawer.offset_top = -275
	_tuning_drawer.offset_bottom = 295
	_tuning_drawer.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.08, 0.07, 0.95), Color(0.76, 0.58, 0.30), 10))
	_tuning_drawer.visible = false
	_root.add_child(_tuning_drawer)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tuning_drawer.add_child(scroll)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8)
	scroll.add_child(vb)

	var title := Label.new()
	title.text = "⚔ 战斗手感实时调参 & 招式对练室"
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.44))
	vb.add_child(title)

	# Live Sliders
	_add_tuning_slider(vb, "破势 GP 判定帧", "valor_gp_frames", 6.0, 22.0, 1.0, "F")
	_add_tuning_slider(vb, "影步 J回判定窗", "adept_window_frames", 8.0, 24.0, 1.0, "F")
	_add_tuning_slider(vb, "翻滚基础无敌帧", "roll_iframes", 6.0, 20.0, 1.0, "F")
	_add_tuning_slider(vb, "卡肉顿帧倍率", "hitstop_scale", 0.4, 1.8, 0.1, "×")
	_add_tuning_slider(vb, "怪物动作速度", "boss_speed_scale", 0.5, 1.5, 0.1, "×")
	_add_tuning_slider(vb, "怪物伤害倍率", "boss_damage_scale", 0.2, 2.0, 0.1, "×")
	_add_tuning_slider(vb, "猎人伤害倍率", "hunter_damage_scale", 0.5, 3.0, 0.1, "×")

	# Sparring Forced Attack Dropdown
	var spar_lbl := Label.new()
	spar_lbl.text = "对练模式 · 锁定怪物出招:"
	spar_lbl.add_theme_font_size_override("font_size", 13)
	vb.add_child(spar_lbl)

	var spar_opt := OptionButton.new()
	var spar_items: Array[Array] = [
		["自动实战 AI", &"auto"],
		["炽镰重砸 (练GP/J回)", &"tailSlam"],
		["衔尾熔旋斩 360° (练绝反)", &"biteSpin"],
		["回旋甩尾 (练侧袈裟/GP)", &"tailSweep"],
		["熔焰吐息 (练火异常翻滚)", &"fireball"],
		["突进撕咬", &"lungeBite"],
		["威慑咆哮 (练滚吼/GP吼)", &"roar"],
	]
	for idx in range(spar_items.size()):
		spar_opt.add_item(spar_items[idx][0], idx)
		spar_opt.set_item_metadata(idx, spar_items[idx][1])
	spar_opt.item_selected.connect(func(idx: int):
		GameState.tuning["boss_forced_attack"] = spar_opt.get_item_metadata(idx)
	)
	vb.add_child(spar_opt)

	# Debug Checkboxes
	var cb_hb := CheckBox.new()
	cb_hb.text = "显示部位肉质判定圈"
	cb_hb.focus_mode = Control.FOCUS_NONE
	cb_hb.button_pressed = bool(GameState.tuning["show_hitboxes"])
	cb_hb.toggled.connect(func(v: bool): GameState.tuning["show_hitboxes"] = v)
	vb.add_child(cb_hb)

	var cb_tel := CheckBox.new()
	cb_tel.text = "显示地面预警轮廓 (关闭可纯看动作)"
	cb_tel.focus_mode = Control.FOCUS_NONE
	cb_tel.button_pressed = bool(GameState.tuning["show_telegraphs"])
	cb_tel.toggled.connect(func(v: bool): GameState.tuning["show_telegraphs"] = v)
	vb.add_child(cb_tel)

	var cb_aim := CheckBox.new()
	cb_aim.text = "攻击软锁微调辅助"
	cb_aim.focus_mode = Control.FOCUS_NONE
	cb_aim.button_pressed = bool(GameState.tuning["soft_aim_assist"])
	cb_aim.toggled.connect(func(v: bool): GameState.tuning["soft_aim_assist"] = v)
	vb.add_child(cb_aim)

	# Quick Sandbox Action Buttons
	var row_b := HBoxContainer.new()
	vb.add_child(row_b)
	var b_fill := _make_button("全槽蓄满", true)
	b_fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_fill.pressed.connect(func():
		if arena:
			arena.debug_fill_gauges()
	)
	row_b.add_child(b_fill)

	var b_rage := _make_button("强制发怒")
	b_rage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_rage.pressed.connect(func():
		if arena:
			arena.debug_force_boss_rage()
	)
	row_b.add_child(b_rage)

	var b_pos := _make_button("重置站位")
	b_pos.pressed.connect(func():
		if arena:
			arena.debug_reset_positions()
	)
	vb.add_child(b_pos)

	# Live Frame Telemetry
	_telemetry_lbl = Label.new()
	_telemetry_lbl.add_theme_font_size_override("font_size", 12)
	_telemetry_lbl.add_theme_color_override("font_color", Color(0.75, 0.88, 0.96))
	_telemetry_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_telemetry_lbl)


func _add_tuning_slider(parent: VBoxContainer, label_text: String, key: String, min_v: float, max_v: float, step_v: float, suffix: String) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var lbl := Label.new()
	lbl.text = "%s: %.1f%s" % [label_text, float(GameState.tuning[key]), suffix]
	lbl.custom_minimum_size = Vector2(158, 0)
	lbl.add_theme_font_size_override("font_size", 12)
	row.add_child(lbl)

	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.value = float(GameState.tuning[key])
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.value_changed.connect(func(v: float):
		GameState.tuning[key] = v
		lbl.text = "%s: %.1f%s" % [label_text, v, suffix]
	)
	row.add_child(sl)


func _build_loadout_overlay() -> void:
	_loadout_overlay = ColorRect.new()
	_loadout_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loadout_overlay.color = Color(0.05, 0.06, 0.05, 0.72)
	_root.add_child(_loadout_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loadout_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(720, 0)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.11, 0.09, 0.07, 0.96), Color(0.78, 0.60, 0.30), 12))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var title := Label.new()
	title.text = "苍刃誓约 · Project GU  [M1 垂直切片 Demo]"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.48))
	vb.add_child(title)

	var sub := Label.new()
	sub.text = "狩猎目标：炽镰龙（苍林空地） · 武器：苍铁长太刀 · 3D 俯视角动作狩猎"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color(0.84, 0.78, 0.66))
	vb.add_child(sub)

	# 1. Style Selector
	var st_lbl := Label.new()
	st_lbl.text = "① 选择狩猎流派 (3 种核心节奏)"
	st_lbl.add_theme_color_override("font_color", Color(0.95, 0.82, 0.56))
	vb.add_child(st_lbl)

	var st_row := HBoxContainer.new()
	st_row.add_theme_constant_override("separation", 10)
	vb.add_child(st_row)
	var styles_meta := [
		[GameState.HuntingStyle.CLASSIC, "苍铁本家 (见切+特纳+登龙 · 推荐)"],
		[GameState.HuntingStyle.BREAKER, "破势流 (勇气GP弹反)"],
		[GameState.HuntingStyle.PHANTOM, "影步流 (武士道J回)"],
	]
	for item in styles_meta:
		var sid: int = item[0]
		var btn := _make_button(item[1])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func(): _select_style(sid))
		st_row.add_child(btn)
		_style_btns[sid] = btn

	_style_desc_lbl = Label.new()
	_style_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_desc_lbl.add_theme_font_size_override("font_size", 13)
	_style_desc_lbl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.94))
	vb.add_child(_style_desc_lbl)

	# 2. Secret Technique Selector
	var art_lbl := Label.new()
	art_lbl.text = "② 装备狩猎奥义"
	art_lbl.add_theme_color_override("font_color", Color(0.95, 0.82, 0.56))
	vb.add_child(art_lbl)

	var art_ids: Array[StringName] = [&"readiness", &"juncture", &"sakura"]
	var r1 := HBoxContainer.new()
	vb.add_child(r1)
	var l1 := Label.new()
	l1.text = "奥义槽 [1]: "
	l1.custom_minimum_size = Vector2(96, 0)
	r1.add_child(l1)
	_art1_opt = OptionButton.new()
	_art1_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(art_ids.size()):
		var aid := art_ids[i]
		_art1_opt.add_item("%s — %s" % [LongbladeDB.HUNTER_ARTS[aid]["name"], LongbladeDB.HUNTER_ARTS[aid]["desc"]], i)
		_art1_opt.set_item_metadata(i, aid)
	_art1_opt.item_selected.connect(func(idx: int):
		GameState.selected_arts[0] = _art1_opt.get_item_metadata(idx)
	)
	r1.add_child(_art1_opt)

	_art2_row = HBoxContainer.new()
	vb.add_child(_art2_row)
	var l2 := Label.new()
	l2.text = "奥义槽 [2]: "
	l2.custom_minimum_size = Vector2(96, 0)
	_art2_row.add_child(l2)
	_art2_opt = OptionButton.new()
	_art2_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(art_ids.size()):
		var aid := art_ids[i]
		_art2_opt.add_item("%s — %s" % [LongbladeDB.HUNTER_ARTS[aid]["name"], LongbladeDB.HUNTER_ARTS[aid]["desc"]], i)
		_art2_opt.set_item_metadata(i, aid)
	_art2_opt.select(1)
	_art2_opt.item_selected.connect(func(idx: int):
		GameState.selected_arts[1] = _art2_opt.get_item_metadata(idx)
	)
	_art2_row.add_child(_art2_opt)

	# 3. Classic +10/+15/+20 Skill-Point Armor Loadout Selector
	var arm_lbl := Label.new()
	arm_lbl.text = "③ 选择边境猎装配装 (经典 +10 / +15 技能点发动)"
	arm_lbl.add_theme_color_override("font_color", Color(0.95, 0.82, 0.56))
	vb.add_child(arm_lbl)

	_armor_opt = OptionButton.new()
	for i in range(ArmorSkillDB.ARMOR_SETS.size()):
		var s: Dictionary = ArmorSkillDB.ARMOR_SETS[i]
		_armor_opt.add_item("%s  [%s]" % [s["name"], s["summary"]], i)
		_armor_opt.set_item_metadata(i, s["id"])
	_armor_opt.item_selected.connect(func(idx: int):
		GameState.selected_armor_set_id = _armor_opt.get_item_metadata(idx)
		GameState.recompute_skills()
		_refresh_armor_label()
	)
	vb.add_child(_armor_opt)

	_armor_skills_lbl = Label.new()
	_armor_skills_lbl.add_theme_font_size_override("font_size", 13)
	_armor_skills_lbl.add_theme_color_override("font_color", Color(0.56, 0.92, 0.62))
	vb.add_child(_armor_skills_lbl)

	# Launch Hunt Button
	var start_btn := _make_button("⚔ 踏入林间斗技场 · 开始狩猎", true)
	start_btn.custom_minimum_size = Vector2(0, 48)
	start_btn.add_theme_font_size_override("font_size", 18)
	start_btn.pressed.connect(func():
		if arena:
			arena.start_new_hunt(true)
	)
	vb.add_child(start_btn)

	_select_style(GameState.selected_style)
	_refresh_armor_label()


func _select_style(style_id: int) -> void:
	GameState.selected_style = style_id
	for sid in _style_btns.keys():
		var btn: Button = _style_btns[sid]
		var active: bool = (sid == style_id)
		var bg := Color(0.46, 0.30, 0.14, 0.98) if active else Color(0.18, 0.15, 0.12, 0.90)
		var bdr := Color(1.0, 0.82, 0.38) if active else Color(0.48, 0.38, 0.24)
		btn.add_theme_stylebox_override("normal", _make_panel_style(bg, bdr, 6))

	_art2_row.visible = (style_id == GameState.HuntingStyle.CLASSIC)
	match style_id:
		GameState.HuntingStyle.BREAKER:
			_style_desc_lbl.text = "【破势流】长按 [Alt/Q/侧键] 进入 210° 蓄势纳刀（受流滑步可立即反斩）或派发纳刀连斩快速攒满 Y 槽；进入苍焰破势态后 [右键/K] 刚刃一式自带 13F GP 弹反！"
		GameState.HuntingStyle.PHANTOM:
			_style_desc_lbl.text = "【影步流】在怪物命中的瞬间按 [Space/B] 触发 16F 完美见切，零伤进入疾影奔袭并直接派生 [追影一文字 → 无双断刃] 瞬升刃色！"
		GameState.HuntingStyle.CLASSIC:
			_style_desc_lbl.text = "【古剑流】经典稳健太刀体验：可同时携带 2 枚狩猎奥义，拥有完整气刃三连 → 苍穹大回旋与方向袈裟踏步斩派生。"


func _refresh_armor_label() -> void:
	var labels := ArmorSkillDB.get_active_skill_labels(GameState.selected_armor_set_id)
	_armor_skills_lbl.text = "已发动技能： " + "  |  ".join(labels)


func _build_result_overlay() -> void:
	_result_overlay = ColorRect.new()
	_result_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_overlay.color = Color(0.05, 0.05, 0.04, 0.78)
	_result_overlay.visible = false
	_root.add_child(_result_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(540, 0)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.11, 0.09, 0.07, 0.96), Color(0.86, 0.68, 0.34), 12))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	_result_title_lbl = Label.new()
	_result_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_title_lbl.add_theme_font_size_override("font_size", 28)
	vb.add_child(_result_title_lbl)

	_result_body_lbl = Label.new()
	_result_body_lbl.add_theme_font_size_override("font_size", 15)
	_result_body_lbl.add_theme_color_override("font_color", Color(0.94, 0.89, 0.78))
	vb.add_child(_result_body_lbl)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vb.add_child(row)

	var rematch := _make_button("⚔ 再次挑战", true)
	rematch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rematch.pressed.connect(func():
		if arena:
			arena.start_new_hunt(true)
	)
	row.add_child(rematch)

	var reequip := _make_button("更换流派配装")
	reequip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reequip.pressed.connect(func(): GameState.set_mode(&"loadout"))
	row.add_child(reequip)


func _on_mode_changed(new_mode: StringName) -> void:
	_loadout_overlay.visible = (new_mode == &"loadout")
	_result_overlay.visible = (new_mode == &"victory" or new_mode == &"defeat")
	if new_mode == &"playing":
		var fo := get_viewport().gui_get_focus_owner()
		if fo:
			fo.release_focus()
	if new_mode == &"victory" or new_mode == &"defeat":
		_populate_result_report(new_mode == &"victory")


func _populate_result_report(is_victory: bool) -> void:
	_result_title_lbl.text = "🏆 讨伐成功 · 炽镰龙已伏诛!" if is_victory else "💀 狩猎失败 · 三猫力尽"
	_result_title_lbl.add_theme_color_override(
		"font_color",
		Color(1.0, 0.86, 0.42) if is_victory else Color(1.0, 0.36, 0.28)
	)
	var st := GameState.stats
	var sec := int(float(st.get("elapsed_sec", 0.0)))
	var t_str := "%02d:%02d" % [sec / 60, sec % 60]
	_result_body_lbl.text = (
		"流派：%s   |   用时：%s   |   力尽次数：%d / %d\n" % [GameState.get_style_name(), t_str, int(st["carts"]), GameState.max_carts] +
		"总计输出：%d   |   单次最高伤害：%d\n" % [int(st["total_damage"]), int(st["max_hit"])] +
		"刚刃 GP 弹反：%d 次   |   影步见切：%d 次   |   破势受流：%d 次\n" % [int(st["gp_count"]), int(st["adept_count"]), int(st["valor_sheathe_count"])] +
		"失衡倒地：%d 次   |   奥义释放：%d 次   |   回复药：%d 瓶\n" % [int(st["topples"]), int(st["arts_used"]), int(st["potions_used"])] +
		"部位破坏：头部[%s]   断尾[%s]   剥取断尾[%s]" % [
			"✓" if bool(st["head_broken"]) else "—",
			"✓" if bool(st["tail_severed"]) else "—",
			"✓" if bool(st["tail_carved"]) else "—",
		]
	)


func _toggle_tuning_drawer(force_state = null) -> void:
	_tuning_open = (not _tuning_open) if force_state == null else bool(force_state)
	_tuning_drawer.visible = _tuning_open


func _on_toggle_mute() -> void:
	AudioManager.muted = not AudioManager.muted
	_mute_btn.text = "音效:关" if AudioManager.muted else "音效:开"


func _process(_dt: float) -> void:
	if arena == null or arena.hunter == null or arena.boss == null:
		return
	var h := arena.hunter
	var b := arena.boss

	# Hunter Vitals
	_hp_red_bar.value = h.red_hp
	_hp_green_bar.value = h.hp
	_hp_lbl.text = "%d / %d" % [int(ceilf(h.hp)), int(Hunter.MAX_HP)]
	_stamina_bar.value = h.stamina

	var sharp := LongbladeDB.get_sharpness_info(h.sharpness)
	_sharp_bar.value = h.sharpness
	_sharp_lbl.text = "%s %d%%" % [str(sharp["label"]), int(h.sharpness)]
	_sharp_lbl.add_theme_color_override("font_color", sharp["color"])
	_set_bar_color(_sharp_bar, sharp["color"])

	_spirit_bar.value = h.spirit_gauge
	var sp_info: Dictionary = LongbladeDB.SPIRIT_LEVELS[clampi(h.spirit_level, 0, 3)]
	if h.valor_active:
		_spirit_lbl.text = "苍焰 · 破势!"
		_spirit_lbl.add_theme_color_override("font_color", LongbladeDB.VALOR_BLUE_COLOR)
		_set_bar_color(_spirit_bar, LongbladeDB.VALOR_BLUE_COLOR)
	else:
		_spirit_lbl.text = "炼气 · %s" % str(sp_info["label"])
		_spirit_lbl.add_theme_color_override("font_color", sp_info["color"])
		_set_bar_color(_spirit_bar, sp_info["color"])

	_valor_row.visible = (GameState.selected_style == GameState.HuntingStyle.BREAKER)
	if _valor_row.visible:
		_valor_bar.value = h.valor_gauge
		_valor_lbl.text = "破势激活!" if h.valor_active else "破势 Y 槽"

	var slots := GameState.get_style_art_slots()
	for i in range(2):
		_art_rows[i].visible = (i < slots)
		if i < slots and i < GameState.selected_arts.size():
			var aid: StringName = GameState.selected_arts[i]
			var info: Dictionary = LongbladeDB.HUNTER_ARTS[aid]
			var cost := float(info["cost"])
			var cur := h.art_charges[i]
			_art_bars[i].max_value = cost
			_art_bars[i].value = cur
			var ready_tag := " [就绪!]" if cur >= cost else ""
			var key_hint := "1/X" if i == 0 else "2/C"
			_art_labels[i].text = "[%s] %s%s" % [key_hint, str(info["short_name"]), ready_tag]
			_art_labels[i].add_theme_color_override("font_color", info["accent"] if cur >= cost else Color(0.84, 0.78, 0.68))
			_set_bar_color(_art_bars[i], info["accent"])

	var pad_txt := " | 🎮 手柄已连接" if arena.input_buf.gamepad_connected else ""
	var skill_txt := " · ".join(ArmorSkillDB.get_active_skill_labels(GameState.selected_armor_set_id))
	_meta_lbl.text = "[R]喝药(可走)×%d  [G]磨刀  [Shift]冲刺  [E]看破/收刀/剥取%s\n%s" % [h.potions, pad_txt, skill_txt]
	_fireblight_lbl.visible = h.fireblight_timer > 0.0
	_update_combo_route_panel(h)

	# Boss Status
	_boss_hp_bar.value = b.hp
	var tags: PackedStringArray = PackedStringArray()
	if b.enraged:
		tags.append("🔥愤怒")
	if b.tail_heated:
		tags.append("炽尾软化")
	if b.exhausted:
		tags.append("💧疲劳")
	if b.is_weakened():
		tags.append("💀濒死")
	if b.head_broken:
		tags.append("破头")
	if b.tail_severed:
		tags.append("已断尾" if b.severed_tail_carved else "断尾可剥取[E]")
	if b.state == &"topple":
		tags.append("★倒地输出窗!")
	_boss_tags_lbl.text = " | ".join(tags) if tags.size() > 0 else b.get_state_label()

	# Clock & Carts
	var sec := int(float(GameState.stats.get("elapsed_sec", 0.0)))
	_clock_lbl.text = "⏱ %02d:%02d" % [sec / 60, sec % 60]
	var rem_lives := maxi(0, GameState.max_carts - int(GameState.stats.get("carts", 0)))
	_carts_lbl.text = "生命 %d/%d" % [rem_lives, GameState.max_carts]

	# Dynamic Bottom Style Cheat-Sheet
	match GameState.selected_style:
		GameState.HuntingStyle.BREAKER:
			_cheatsheet_lbl.text = "【破势流】WASD移动 | Tab/中键锁定 | 左键/右键连斩 | F袈裟 | 连段[E]看破 [Q/Alt]特纳双居合 | [Z]突刺登龙 | 立定长按Q破势纳刀 | F1调参"
		GameState.HuntingStyle.PHANTOM:
			_cheatsheet_lbl.text = "【影步流】WASD移动 | Tab/中键锁定 | 左键/右键连斩 | Space极限闪步 | F袈裟 | 连段[E]看破 [Q/Alt]特纳双居合 | [Z]突刺登龙 | F1调参"
		GameState.HuntingStyle.CLASSIC:
			_cheatsheet_lbl.text = "【苍铁太刀】WASD移动 | Tab/中键锁定 | 左键纵斩 右键气刃 | F袈裟 | [E]看破 | [Q]特殊纳刀双居合 | [Z]突刺登龙 | R喝药 G磨刀 | F1调参"

	# Live Frame Telemetry inside Tab Drawer
	if _tuning_open:
		var flags: PackedStringArray = PackedStringArray()
		if h.is_in_valor_gp():
			flags.append("GP_ACTIVE")
		if h.is_in_foresight_evade():
			flags.append("FORESIGHT")
		if h.is_in_iai_counter():
			flags.append("IAI_COUNTER")
		if h.is_in_adept_window():
			flags.append("ADEPT_WIN")
		if h.is_invulnerable():
			flags.append("IFRAME")
		var lock_txt := "开" if arena.locked_on else "关"
		_telemetry_lbl.text = (
			"猎人状态: %s | 招式: %s (%.1fF) | 锁定: %s\n判定标记: %s\nBoss状态: %s (HP %d/%d | 耐力 %d)" % [
				str(h.state), h.get_active_attack_name(), h.state_frame, lock_txt,
				", ".join(flags) if flags.size() > 0 else "NONE",
				b.get_state_label(), int(b.hp), int(IgnisScytheBoss.MAX_HP), int(b.boss_stamina)
			]
		)


func _update_combo_route_panel(h: Hunter) -> void:
	if _combo_panel == null:
		return
	_combo_panel.visible = (GameState.mode == &"playing" and not _tuning_open)
	if not _combo_panel.visible:
		return

	_combo_stance_lbl.text = h.get_active_attack_name()
	if h.state == &"special_sheathe":
		_combo_phase_lbl.text = "特纳双居合!"
		_combo_phase_lbl.add_theme_color_override("font_color", Color(0.45, 0.92, 1.0))
	elif h.foresight_counter_success:
		_combo_phase_lbl.text = "看破成功!"
		_combo_phase_lbl.add_theme_color_override("font_color", Color(0.45, 0.94, 1.0))
	elif h.state == &"attack" and h.current_attack != null:
		var atk := h.current_attack
		if h.state_frame >= float(atk.combo_cancel_frame):
			_combo_phase_lbl.text = "★可派生"
			_combo_phase_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.34))
		elif h.state_frame >= float(atk.active_start) and h.state_frame <= float(atk.active_end):
			_combo_phase_lbl.text = "判定中"
			_combo_phase_lbl.add_theme_color_override("font_color", Color(1.0, 0.62, 0.32))
		else:
			_combo_phase_lbl.text = "前摇"
			_combo_phase_lbl.add_theme_color_override("font_color", Color(0.76, 0.72, 0.64))
	elif h.state == &"dodge":
		_combo_phase_lbl.text = "翻滚派生" if h.state_frame >= 14.0 else "无敌闪避"
		_combo_phase_lbl.add_theme_color_override("font_color", Color(0.95, 0.84, 0.44))
	else:
		_combo_phase_lbl.text = "起手就绪"
		_combo_phase_lbl.add_theme_color_override("font_color", Color(0.76, 0.90, 0.68))

	var branches: Array[Dictionary] = LongbladeDB.get_available_branches(h)
	for i in range(_combo_rows.size()):
		if i >= branches.size():
			_combo_rows[i].visible = false
			continue
		var br: Dictionary = branches[i]
		_combo_rows[i].visible = true
		_combo_key_lbls[i].text = str(br["key_hint"])
		var lbl_txt: String = "→ %s" % str(br["label"])
		var reason: String = str(br.get("reason", ""))
		if not bool(br["enabled"]) and reason != "":
			lbl_txt += " [%s]" % reason
		_combo_move_lbls[i].text = lbl_txt

		if bool(br["highlight"]):
			_combo_key_lbls[i].add_theme_color_override("font_color", Color(1.0, 0.90, 0.48))
			_combo_move_lbls[i].add_theme_color_override("font_color", Color(0.99, 0.96, 0.88))
		elif bool(br["enabled"]):
			_combo_key_lbls[i].add_theme_color_override("font_color", Color(0.84, 0.78, 0.66))
			_combo_move_lbls[i].add_theme_color_override("font_color", Color(0.78, 0.74, 0.66))
		else:
			_combo_key_lbls[i].add_theme_color_override("font_color", Color(0.52, 0.50, 0.48))
			_combo_move_lbls[i].add_theme_color_override("font_color", Color(0.56, 0.54, 0.52))
