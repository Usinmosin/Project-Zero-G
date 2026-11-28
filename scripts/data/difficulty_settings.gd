extends Resource
class_name DifficultySettings

# 新存档难度。每个选项独立可调；预设只负责填默认值。

enum Preset { EASY, NORMAL, HARD, CUSTOM }

@export var preset: Preset = Preset.NORMAL
@export var loot_multiplier: float = 1.0
@export var enemy_accuracy_multiplier: float = 1.0 # >1 更准
@export var enemy_aim_time_multiplier: float = 1.0 # >1 更慢/更宽容
@export var modification_failure_multiplier: float = 1.0 # 0=无失败
@export var permanent_loss_recovery_multiplier: float = 1.0
@export_enum("全部掉落", "武器/穿戴物保留", "不掉落") var death_drop_mode: int = 0


func apply_preset(p: Preset) -> void:
	preset = p
	match p:
		Preset.EASY:
			loot_multiplier = 1.3
			enemy_accuracy_multiplier = 0.7
			enemy_aim_time_multiplier = 1.3
			modification_failure_multiplier = 0.5
			permanent_loss_recovery_multiplier = 0.8
			death_drop_mode = 1
		Preset.HARD:
			loot_multiplier = 0.7
			enemy_accuracy_multiplier = 1.3
			enemy_aim_time_multiplier = 0.7
			modification_failure_multiplier = 1.5
			permanent_loss_recovery_multiplier = 1.5
			death_drop_mode = 0
		_:
			loot_multiplier = 1.0
			enemy_accuracy_multiplier = 1.0
			enemy_aim_time_multiplier = 1.0
			modification_failure_multiplier = 1.0
			permanent_loss_recovery_multiplier = 1.0
			death_drop_mode = 0
			if p == Preset.CUSTOM:
				preset = Preset.CUSTOM


func copy() -> DifficultySettings:
	var d := DifficultySettings.new()
	d.from_dict(to_dict())
	return d


func to_dict() -> Dictionary:
	return {
		"preset": preset,
		"loot_multiplier": loot_multiplier,
		"enemy_accuracy_multiplier": enemy_accuracy_multiplier,
		"enemy_aim_time_multiplier": enemy_aim_time_multiplier,
		"modification_failure_multiplier": modification_failure_multiplier,
		"permanent_loss_recovery_multiplier": permanent_loss_recovery_multiplier,
		"death_drop_mode": death_drop_mode,
	}


func from_dict(d: Dictionary) -> void:
	preset = int(d.get("preset", Preset.NORMAL))
	loot_multiplier = float(d.get("loot_multiplier", 1.0))
	enemy_accuracy_multiplier = float(d.get("enemy_accuracy_multiplier", 1.0))
	enemy_aim_time_multiplier = float(d.get("enemy_aim_time_multiplier", 1.0))
	modification_failure_multiplier = float(d.get("modification_failure_multiplier", 1.0))
	permanent_loss_recovery_multiplier = float(d.get("permanent_loss_recovery_multiplier", 1.0))
	death_drop_mode = clampi(int(d.get("death_drop_mode", 0)), 0, 2)


func summary_text() -> String:
	return "物资 %.1fx · 敌人精准 %.1fx · 瞄准时间 %.1fx · 改造失败 %.1fx · 找回成本 %.1fx · 死亡掉落 %s" % [
		loot_multiplier, enemy_accuracy_multiplier, enemy_aim_time_multiplier,
		modification_failure_multiplier, permanent_loss_recovery_multiplier,
		death_drop_text(),
	]


func death_drop_text() -> String:
	match death_drop_mode:
		1: return "武器/穿戴物保留"
		2: return "不掉落"
		_: return "全部掉落"
