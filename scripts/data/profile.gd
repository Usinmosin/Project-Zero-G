extends Resource
class_name Profile

# 玩家所有持久数据的唯一真相源。只存 item_id，反序列化时通过 ContentRegistry 查回 ItemData。
# 由 GameState 持有，由 SaveSystem 序列化到 user://profile.json。

const VERSION := 6

@export var version: int = VERSION
@export var stash: Array[ItemStack] = []
@export var equipped_weapons: Array[ItemStack] = [null, null, null, null]
@export var backpack: Array[ItemStack] = []
@export var equipment: Dictionary = {}       # 槽位 id -> ItemStack（服装/头盔/防弹衣/弹挂）
@export var skills: Dictionary = {}          # {"shooting": {"level": 1, "exp": 0}}
@export var body_modifications: Array[String] = []  # 已安装身体变异/器官改造 id
@export var bionic_power_kj: float = 50.0          # 仿生电力（kJ），基地充电
@export var blacked_parts: Array[String] = []       # 残废占位：持久化黑肢；默认不启用
@export var known_recipes: Array[String] = []       # 已学会的制造配方 id
@export var workbench_tools: Dictionary = {}        # {"crafting": tool_id, "gunsmithing": tool_id}
@export var workbench_tier: int = 1                 # 工作台等级
@export var medical_tool: String = ""               # 医疗终端安装的工具 id
@export var station_tools: Dictionary = {}          # {"workbench": [tool_id...], "medical": [tool_id...]}
@export var npc_affinity: Dictionary = {}    # {npc_id: int} 每个 NPC 单独好感度
@export var dialogue_flags: Dictionary = {}  # {npc_id: {flag: true}} 对话一次性/剧情标记
@export var unlocked_maps: Array[String] = []
@export var currency: int = 0
@export var death_drop_mode: int = 0          # 0=ALL, 1=EQUIPMENT_KEPT, 2=NONE
@export var difficulty: DifficultySettings   # 新存档难度；旧档为空时按标准
@export var stats: Dictionary = {"raids": 0, "extractions": 0, "kills": 0}
@export var quick_items: Array[String] = ["", "", "", "", "", "", "", "", "", ""]
@export var active_tasks: Array[String] = []
@export var completed_tasks: Array[String] = []
@export var task_progress: Dictionary = {}   # task_id -> {objective_index: count}


func get_difficulty() -> DifficultySettings:
	if difficulty == null:
		difficulty = DifficultySettings.new()
	return difficulty
