class_name ItemFilterBar
extends HBoxContainer

# 物品列表顶部的分类 / 排序条：仓库、背包、局内 Tab 共用。
# 两个下拉框保持紧凑，窄面板（基地仓库）也放得下；改动写进 Settings，所有列表同步刷新。

signal changed(category: String, sort_mode: String)

var category: String = "all"
var sort_mode: String = "category"
# true：写进 Settings，和仓库/背包/Tab 同步；false：本面板独立（商人货架用）
var persist_to_settings: bool = true

var _category_option: OptionButton = null
var _sort_option: OptionButton = null
var _count_label: Label = null


func _ready() -> void:
	add_theme_constant_override("separation", 6)

	var cat_label := Label.new()
	cat_label.text = "分类"
	cat_label.add_theme_font_size_override("font_size", 12)
	cat_label.modulate = Color(1, 1, 1, 0.6)
	add_child(cat_label)

	_category_option = OptionButton.new()
	_category_option.add_theme_font_size_override("font_size", 12)
	_category_option.custom_minimum_size = Vector2(96, 26)
	for entry in ItemCatalog.CATEGORIES:
		_category_option.add_item(str(entry["name"]))
	_category_option.item_selected.connect(_on_category_selected)
	add_child(_category_option)

	var sort_label := Label.new()
	sort_label.text = "排序"
	sort_label.add_theme_font_size_override("font_size", 12)
	sort_label.modulate = Color(1, 1, 1, 0.6)
	add_child(sort_label)

	_sort_option = OptionButton.new()
	_sort_option.add_theme_font_size_override("font_size", 12)
	_sort_option.custom_minimum_size = Vector2(104, 26)
	for entry in ItemCatalog.SORT_MODES:
		_sort_option.add_item("按" + str(entry["name"]))
	_sort_option.item_selected.connect(_on_sort_selected)
	add_child(_sort_option)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(spacer)

	_count_label = Label.new()
	_count_label.add_theme_font_size_override("font_size", 11)
	_count_label.modulate = Color(1, 1, 1, 0.5)
	add_child(_count_label)

	if persist_to_settings:
		if not Settings.inventory_view_changed.is_connected(_on_global_view_changed):
			Settings.inventory_view_changed.connect(_on_global_view_changed)
		apply_state(Settings.inventory_category, Settings.inventory_sort, false)
	else:
		apply_state(category, sort_mode, false)


# 外部（测试/父界面）可直接设定；emit=true 时按 persist_to_settings 决定是否写回 Settings
func apply_state(new_category: String, new_sort: String, emit: bool = false) -> void:
	category = new_category
	sort_mode = new_sort
	_sync_controls()
	if emit:
		if persist_to_settings:
			Settings.set_inventory_view(category, sort_mode)
		changed.emit(category, sort_mode)


func set_counts(shown: int, total: int) -> void:
	if _count_label != null:
		_count_label.text = "显示 %d / %d" % [shown, total]


func _on_category_selected(index: int) -> void:
	if index < 0 or index >= ItemCatalog.CATEGORIES.size():
		return
	apply_state(str(ItemCatalog.CATEGORIES[index]["id"]), sort_mode, true)


func _on_sort_selected(index: int) -> void:
	if index < 0 or index >= ItemCatalog.SORT_MODES.size():
		return
	apply_state(category, str(ItemCatalog.SORT_MODES[index]["id"]), true)


func _on_global_view_changed(new_category: String, new_sort: String) -> void:
	apply_state(new_category, new_sort, false)


func _sync_controls() -> void:
	if _category_option != null:
		for i in range(ItemCatalog.CATEGORIES.size()):
			if str(ItemCatalog.CATEGORIES[i]["id"]) == category:
				_category_option.select(i)
				break
	if _sort_option != null:
		for i in range(ItemCatalog.SORT_MODES.size()):
			if str(ItemCatalog.SORT_MODES[i]["id"]) == sort_mode:
				_sort_option.select(i)
				break
