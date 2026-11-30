extends Node
var world
var panel: PanelContainer
var summary: Label
var tabs: TabContainer
var land_grid: GridContainer
var shop_grid: GridContainer
var stock_grid: GridContainer
var notice: Label
var busy := false
var pending_requests := {}
var catalog: Array = []
const INK := Color("263e36")
const GREEN := Color("355c48")
const PAPER := Color("f1ebdd")
const MUTED := Color("6d786c")

func style(color: Color, border: Color = Color("c8c7b6"), radius: int = 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color=color; s.border_color=border
	s.set_border_width_all(1);s.set_corner_radius_all(radius)
	s.content_margin_left=16;s.content_margin_right=16;s.content_margin_top=12;s.content_margin_bottom=12
	return s

func label(value: String, size: int = 18, color: Color = INK) -> Label:
	var l := Label.new();l.text=value;l.add_theme_font_size_override("font_size",size);l.add_theme_color_override("font_color",color)
	return l

func button(value: String, action: Callable, primary: bool = false) -> Button:
	var b := Button.new();b.text=value;b.custom_minimum_size.y=40
	b.add_theme_color_override("font_color",Color.WHITE if primary else INK)
	b.add_theme_color_override("font_hover_color",Color.WHITE if primary else INK)
	b.add_theme_color_override("font_disabled_color",MUTED)
	b.add_theme_stylebox_override("normal",style(GREEN if primary else Color("e5e6d7")))
	b.add_theme_stylebox_override("hover",style(Color("47745c") if primary else Color("d6decc")))
	b.add_theme_stylebox_override("disabled",style(Color("deded5")))
	b.pressed.connect(action)
	return b

func tile_style(color: Color) -> StyleBoxFlat:
	var s:=style(color,Color("a5b39c"),4)
	s.content_margin_left=2;s.content_margin_right=2;s.content_margin_top=1;s.content_margin_bottom=1
	return s

func _ready() -> void:
	world=get_parent()
	catalog=JSON.parse_string(FileAccess.get_file_as_string("res://assets/test_furniture/catalog.json"))
	var layer:=CanvasLayer.new();layer.layer=15;add_child(layer)
	panel=PanelContainer.new();panel.position=Vector2(24,142);panel.size=Vector2(1392,710)
	panel.add_theme_stylebox_override("panel",style(PAPER))
	var font:=SystemFont.new();font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei"])
	panel.add_theme_font_override("font",font);layer.add_child(panel)
	var stack:=VBoxContainer.new();stack.add_theme_constant_override("separation",12);panel.add_child(stack)
	var head:=HBoxContainer.new();stack.add_child(head)
	var title:=label("建设与家具",28);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;head.add_child(title)
	head.add_child(button("返回诊所  B",func(): world.toggle_build()))
	summary=label("",18);stack.add_child(summary)
	tabs=TabContainer.new();tabs.size_flags_vertical=Control.SIZE_EXPAND_FILL
	tabs.add_theme_stylebox_override("panel",style(Color("f8f5ed")))
	tabs.add_theme_stylebox_override("tab_selected",style(GREEN))
	tabs.add_theme_stylebox_override("tab_unselected",style(Color("e4e5d7")))
	tabs.add_theme_color_override("font_selected_color",Color.WHITE);tabs.add_theme_color_override("font_unselected_color",INK)
	stack.add_child(tabs)
	var land:=HBoxContainer.new();land.name="地块扩建";land.add_theme_constant_override("separation",30);tabs.add_child(land)
	var map_box:=VBoxContainer.new();land.add_child(map_box)
	map_box.add_child(label("北侧街道 · 保留入口",16,MUTED))
	land_grid=GridContainer.new();land_grid.columns=18;land_grid.add_theme_constant_override("h_separation",4);land_grid.add_theme_constant_override("v_separation",4);map_box.add_child(land_grid)
	for z in range(12):
		for x in range(-9,9):
			var cell:=Vector2i(x,z)
			var b:=Button.new();b.custom_minimum_size=Vector2(34,30);b.set_meta("cell",cell)
			b.pressed.connect(func(): await buy_land(cell))
			land_grid.add_child(b)
	var details:=VBoxContainer.new();details.add_theme_constant_override("separation",18);land.add_child(details)
	details.add_child(label("给诊所留一点生长空间",24))
	details.add_child(label("从相邻地块开始扩建\n每块 1 m²，价格逐块递增\n北侧街道不可购买",18,MUTED))
	details.add_child(label("■ 已有房间     + 可购买\n· 尚未连通",18,GREEN))
	details.add_child(button("撤销最后一次扩建",func(): await undo_land()))
	details.add_child(label("已放家具的地块需先腾空。\n初始 24 m² 房间会一直保留。",16,MUTED))
	shop_grid=make_cards_tab("家具商店")
	stock_grid=make_cards_tab("我的仓库")
	notice=label("家具买入后存放在仓库，合法摆放后才提供收益。",16,GREEN);stack.add_child(notice)
	tabs.tab_changed.connect(func(_index): refresh())
	panel.hide()

func make_cards_tab(title: String) -> GridContainer:
	var scroll:=ScrollContainer.new();scroll.name=title;tabs.add_child(scroll)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	var cards:=GridContainer.new();cards.columns=4;cards.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("h_separation",12);cards.add_theme_constant_override("v_separation",12);scroll.add_child(cards)
	return cards

func clear_cards(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child);child.queue_free()

func card(spec: Dictionary, state_text: String) -> VBoxContainer:
	var frame:=PanelContainer.new();frame.custom_minimum_size.x=318;frame.add_theme_stylebox_override("panel",style(Color("fffdf7")))
	var box:=VBoxContainer.new();box.set_meta("frame",frame);frame.add_child(box)
	var picture:=TextureRect.new();picture.custom_minimum_size=Vector2(270,112);picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var path: String="res://assets/test_furniture/%s.png" % spec.id
	if ResourceLoader.exists(path): picture.texture=load(path)
	box.add_child(picture)
	box.add_child(label(spec.label,20));box.add_child(label(state_text,14,GREEN))
	box.add_child(label("%.1f × %.1f m  ·  %.1f m²" % [spec.width,spec.depth,float(spec.width)*float(spec.depth)],15,MUTED))
	box.add_child(label("装饰 +%s  ·  声誉 +%s" % [spec.decoration,spec.reputation],15))
	return box

func refresh() -> void:
	if not is_instance_valid(summary): return
	var cash:=float(world.game_state.get("finance",{}).get("cash",0))
	summary.text="可用资金  ¥%.0f       诊所面积  %d m²       下一块地  ¥%d" % [cash,world.tiles.size(),(world.history.size()+1)*100]
	for b in land_grid.get_children():
		var cell: Vector2i=b.get_meta("cell");var owned: bool=world.tiles.has(cell);var allowed: bool=world.allowed(cell)
		b.disabled=busy or not allowed or cash<(world.history.size()+1)*100
		b.text="■" if owned else ("+" if allowed else "·")
		b.add_theme_color_override("font_color",GREEN);b.add_theme_color_override("font_disabled_color",Color("dce8d6") if owned else MUTED)
		b.add_theme_stylebox_override("normal",tile_style(Color("d3e1c8")))
		b.add_theme_stylebox_override("disabled",tile_style(GREEN if owned else Color("e8e7de")))
		b.tooltip_text="购买此地块 ¥%d" % ((world.history.size()+1)*100) if allowed else "已有房间" if owned else "请先购买相邻地块"
	clear_cards(shop_grid);clear_cards(stock_grid)
	for spec in catalog:
		var box:=card(spec,"购买后进入仓库")
		shop_grid.add_child(box.get_meta("frame"))
		var buy:=button("购入  ¥%d" % spec.price,func(): await buy_furniture(spec.id),true)
		buy.disabled=busy or cash<float(spec.price) or not world.world_ready;box.add_child(buy)
		if cash<float(spec.price): buy.text="资金不足 · ¥%d" % spec.price
	if world.furniture_placement == null: return
	for i in range(4,world.furniture_placement.items.size()):
		var item: Dictionary=world.furniture_placement.items[i]
		var id: String=world.furniture_placement.item_id(item).get_slice("#",0)
		for spec in catalog:
			if spec.id != id: continue
			var box:=card(spec,"仓库中 · 暂无收益" if item.stored else "已摆放 · 收益按同类递减")
			stock_grid.add_child(box.get_meta("frame"))
			var place:=button("摆放到诊所" if item.stored else "移动 / 旋转",func(): place_item(i),true)
			place.disabled=busy;box.add_child(place)
			if not item.stored:
				box.add_child(button("收回仓库",func(): store_item(i)))

func place_item(index: int) -> void:
	if busy: return
	world.furniture_placement.start();world.furniture_placement.select_item(index)

func store_item(index: int) -> void:
	if busy: return
	world.furniture_placement.set_stored(index,true)
	world.save_world_state.call_deferred();refresh()
	notice.text="已收回仓库，家具的装饰与声誉加成立即撤销。"

func buy_furniture(id: String) -> void:
	if busy: return
	busy=true;refresh();notice.text="正在办理购买…"
	# Keep the token on failure; a retry cannot double-charge a completed request.
	if not pending_requests.has(id): pending_requests[id]="%s-%s" % [Time.get_unix_time_from_system(),randi()]
	var success: bool=await world.purchase_furniture(id,str(pending_requests[id]).replace(".","-"))
	busy=false
	if success:
		pending_requests.erase(id);notice.text="购买成功，已放入我的仓库。摆放后才会生效。"
	else: notice.text=world.api.last_error if world.api else "存档尚未连接，请稍后重试。"
	refresh()

func buy_land(cell: Vector2i) -> void:
	if busy: return
	busy=true;refresh();await world.purchase_expansion(cell);busy=false;refresh()
	notice.text="地块信息已更新。" if world.api.last_error.is_empty() else world.api.last_error

func undo_land() -> void:
	if busy: return
	busy=true;await world.request_undo_expansion();busy=false;refresh()

func load_catalog() -> void:
	var result: Variant = await world.api.call_api("world","getfurniturecatalog",{})
	if result is Array:
		catalog=result
		refresh()
