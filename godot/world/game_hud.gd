extends Node

var world: Node3D
var drawers: Array[Control] = []
var collapsed := false
var paused := false
var status: Label
var prompt: Label
var clock: Label
var pause_panel: PanelContainer
var font: SystemFont
var day_label: Label
var cash_label: Label
var income_label: Label
var reputation_label: Label
var reputation_bar: ProgressBar
var business_label: Label
var furniture_label: Label
var base_reputation := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if world == null: world = get_parent()
	world.set_meta("formal_hud", true)
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimHei"])
	build()

func style(color: Color, border: Color = Color("78939a"), radius: int = 10) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(3)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 12
	box.content_margin_bottom = 12
	return box

func drawer(parent: Control, position: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.position = position
	panel.add_theme_stylebox_override("panel", style(Color(.91,.92,.86,.95), Color("6b8991"), 12))
	parent.add_child(panel)
	drawers.append(panel)
	return panel

func text(value: String, size: int = 18, color: Color = Color("193d61")) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

func menu_button(value: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size = Vector2(112,68)
	button.add_theme_font_override("font", font)
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", Color("193d61"))
	button.add_theme_stylebox_override("normal", style(Color("f1eee1"), Color("7a959d"), 8))
	var hover := style(Color("dce7c4"), Color("5b7e8a"), 8)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.pressed.connect(action)
	return button

func build() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var left := drawer(root, Vector2(18,18))
	left.custom_minimum_size = Vector2(355,224)
	var left_box := VBoxContainer.new()
	left.add_child(left_box)
	left_box.add_child(text("仁心诊所",27))
	day_label = text("DAY 1",19,Color("34535e"))
	day_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	left_box.add_child(day_label)
	var money := HBoxContainer.new()
	left_box.add_child(money)
	cash_label = text("现金\n¥ 0",21)
	cash_label.custom_minimum_size.x = 156
	money.add_child(cash_label)
	income_label = text("今日收入\n+ ¥ 0",21)
	money.add_child(income_label)
	reputation_label = text("诊所声誉                         0 / 100",17)
	left_box.add_child(reputation_label)
	reputation_bar = ProgressBar.new()
	reputation_bar.show_percentage = false
	reputation_bar.custom_minimum_size.y = 17
	left_box.add_child(reputation_bar)
	furniture_label = text("装饰度 0 · 小费 ×1.00 · 家具声誉 +0",14)
	left_box.add_child(furniture_label)
	status = text("B 扩建 · F 家具 · E 坐下 / 起身",14,Color("45656b"))
	world.status = status
	left_box.add_child(status)

	var nav := drawer(root, Vector2(385,18))
	var nav_box := HBoxContainer.new()
	nav.add_child(nav_box)
	for spec in [["✚\n接诊", func(): world.open_management_panel("consultation")], ["⚕\n药房", func(): world.open_management_panel("pharmacy")], ["♟\n员工", func(): world.open_management_panel("staff")], ["¥\n财务", func(): world.open_management_panel("finance")], ["▣\n扩建", open_expansion]]:
		nav_box.add_child(menu_button(spec[0], spec[1]))

	var right := drawer(root, Vector2(1060,18))
	right.custom_minimum_size = Vector2(330,185)
	var right_box := VBoxContainer.new()
	right.add_child(right_box)
	var date := text("第 1 年 · 春季 1 日（周一）",17,Color("eef3f2"))
	date.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right_box.add_child(date)
	clock = text("09:40",44,Color("ffffff"))
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right_box.add_child(clock)
	business_label = text("●  准备中",20,Color("e4d4a1"))
	business_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right_box.add_child(business_label)
	right.add_theme_stylebox_override("panel", style(Color(.17,.28,.30,.93), Color("7a999d"), 12))

	var settings := menu_button("⚙  设置", toggle_pause)
	settings.position = Vector2(18,806)
	settings.custom_minimum_size = Vector2(150,55)
	root.add_child(settings)

	prompt = text("",21,Color.WHITE)
	world.prompt = prompt
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	prompt.offset_top = -72
	prompt.offset_bottom = -28
	prompt.add_theme_color_override("font_shadow_color",Color.BLACK)
	prompt.add_theme_constant_override("shadow_offset_x",2)
	prompt.add_theme_constant_override("shadow_offset_y",2)
	root.add_child(prompt)
	var crosshair := text("·",30,Color.WHITE)
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.position -= Vector2(5,20)
	root.add_child(crosshair)

	pause_panel = PanelContainer.new()
	pause_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pause_panel.position -= Vector2(180,130)
	pause_panel.custom_minimum_size = Vector2(360,260)
	pause_panel.add_theme_stylebox_override("panel",style(Color(.09,.15,.16,.98),Color("91afb2"),14))
	root.add_child(pause_panel)
	var pause_box := VBoxContainer.new()
	pause_panel.add_child(pause_box)
	var title := text("游戏暂停",28,Color("ffffff"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_box.add_child(title)
	pause_box.add_child(text("R 收起或展开经营抽屉",16,Color("c9d7d5")))
	pause_box.add_child(menu_button("继续游戏", toggle_pause))
	pause_box.add_child(menu_button("重新开始社区", restart))
	pause_box.add_child(menu_button("返回主菜单", menu))
	pause_panel.hide()

func open_expansion() -> void:
	if not world.building: world.toggle_build()
	world.show_hint("已打开扩建地图")

func toggle_drawers() -> void:
	collapsed = not collapsed
	for control in drawers: control.visible = not collapsed

func toggle_pause() -> void:
	paused = not paused
	pause_panel.visible = paused
	world.game_paused = paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED

func restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://world/MainMenu.tscn")

func _process(_delta: float) -> void:
	if world.get("furniture_placement") == null: return
	var bonus: Dictionary = world.furniture_placement.bonuses()
	furniture_label.text = "装饰度 %.1f · 小费 ×%.3f\n家具声誉 +%.1f" % [bonus.decoration,bonus.tipMultiplier,bonus.reputation]
	var effective := minf(100.0,base_reputation+float(bonus.reputation))
	reputation_label.text = "诊所声誉                         %.1f / 100" % effective
	reputation_bar.value = effective

func set_game_state(state: Dictionary, is_open: bool) -> void:
	if state.is_empty(): return
	var minute := int(state.get("currentMinute", 510))
	var cash := float(state.get("finance", {}).get("cash", 0.0))
	var reputation := float(state.get("reputation", {}).get("score", 0.0))
	base_reputation = reputation
	var raw_flow: Variant = state.get("finance", {}).get("cashFlow", {})
	var flow: Dictionary = raw_flow if raw_flow is Dictionary else {}
	day_label.text = "DAY %d" % int(state.get("currentDay", 1))
	cash_label.text = "现金\n¥ %.0f" % cash
	income_label.text = "今日收入\n+ ¥ %.0f" % float(flow.get("income", 0.0))
	reputation_label.text = "诊所声誉                         %.0f / 100" % reputation
	reputation_bar.value = reputation
	clock.text = "%02d:%02d" % [minute / 60, minute % 60]
	business_label.text = "●  正在营业" if is_open else "●  准备 / 打烊"
	business_label.add_theme_color_override("font_color", Color("a7e49b") if is_open else Color("e4d4a1"))
