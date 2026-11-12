class_name EnemyStateMachine
extends Node

# 极简状态机：状态是 RefCounted 脚本，注册后在 _physics_process 里驱动。
# 新增状态：写一个 EnemyState 子类，在 Enemy._setup_state_machine() 里 add_state 即可。

var enemy = null
var _states: Dictionary = {}
var _current: EnemyState = null


func setup(owner_enemy) -> void:
	enemy = owner_enemy


func add_state(state_name: String, state: EnemyState) -> void:
	_states[state_name] = state
	state.enemy = enemy
	state.machine = self


func change_state(state_name: String) -> void:
	if not _states.has(state_name):
		push_warning("EnemyStateMachine: 未注册状态 " + state_name)
		return
	if _current != null:
		_current.exit()
	_current = _states[state_name]
	_current.enter()


func update(delta: float) -> void:
	if _current != null:
		_current.update(delta)


func current_state_name() -> String:
	for key in _states:
		if _states[key] == _current:
			return str(key)
	return ""
