extends Node
## Her level: experience from the work she already does - every sword blow
## that lands on a tree or a rock pays a little, and every monster she
## defeats pays by its size. Level gates the finer pieces in the shop.
## The level and its progress persist in user://level.cfg.

signal exp_changed(level: int, into: int, needed: int)
signal level_up(level: int)

const SAVE_PATH := "user://level.cfg"
const HIT_EXP := 3 # Per blow landed on a tree or a rock.

var farm
var level := 1
var exp := 0 # Experience into the current level.

var _foes: Array = []
var _scan_clock := 0.0


func _ready() -> void:
	name = "Progression"
	_load()
	if farm != null:
		farm.counts_changed.connect(_on_farm_counts)
	call_deferred("_scan_foes")


func xp_to_next(for_level: int) -> int:
	return 100 + (for_level - 1) * 75


func add_exp(amount: int) -> void:
	if amount <= 0:
		return
	exp += amount
	var leveled := false
	while exp >= xp_to_next(level):
		exp -= xp_to_next(level)
		level += 1
		leveled = true
	_save()
	exp_changed.emit(level, exp, xp_to_next(level))
	if leveled:
		level_up.emit(level)


func _on_farm_counts(_wood: int, _stone: int, kind: String) -> void:
	if kind == "wood" or kind == "stone":
		add_exp(HIT_EXP)


func _physics_process(delta: float) -> void:
	_scan_clock += delta
	if _scan_clock >= 1.0:
		_scan_clock = 0.0
		_scan_foes()


func _scan_foes() -> void:
	for i in range(_foes.size() - 1, -1, -1):
		if not is_instance_valid(_foes[i]):
			_foes.remove_at(i)
	for foe in get_tree().get_nodes_in_group("targetable_enemies"):
		if _foes.has(foe):
			continue
		_foes.append(foe)
		if foe.has_signal("defeated") and not foe.defeated.is_connected(_on_foe_defeated):
			foe.defeated.connect(_on_foe_defeated)


func _on_foe_defeated(enemy: Node) -> void:
	var hp := float(enemy.get("max_hp"))
	add_exp(clampi(int(hp * 0.2), 15, 60))


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		level = maxi(1, int(cfg.get_value("progression", "level", 1)))
		exp = maxi(0, int(cfg.get_value("progression", "exp", 0)))


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progression", "level", level)
	cfg.set_value("progression", "exp", exp)
	cfg.save(SAVE_PATH)
