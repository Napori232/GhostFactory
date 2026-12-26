class_name SaveService
extends RefCounted
## 存档：只存「元进度」（解锁、最佳波次、设置、统计），不存波次中途状态。
## 存档带版本号；旧档通过 Migrate 升级，新增字段一律给默认值，
## 保证老存档永远能读——这是「长期维护」的硬要求。

const CURRENT_VERSION := 2
const DEFAULT_PATH := "user://save.json"

var path: String = DEFAULT_PATH


func _init(save_path: String = DEFAULT_PATH) -> void:
	path = save_path


## 默认（新档）内容。
static func DefaultMeta() -> Dictionary:
	return {
		"version": CURRENT_VERSION,
		"unlocks": ["waver", "pusher", "crystal"],
		"best_wave": 0,
		"best_endless_wave": 0,
		"inc_best_tier": 1,
		"current_level": "inc",
		"tutorial_done": false,
		"cleared_levels": {},
		"cleared_by_mod": {},
		"discoveries": [],
		"discovered_ghosts": [],
		"ghost_intel": {},
		"settings": {
			"volume": 0.8,
			"muted": false,
			"shake": true,
			"fx_quality": "high",
			"camera_speed": 1.0,
		},
		"stats": {
			"runs": 0,
			"cleared_waves": 0,
			"pulses": 0,
		},
	}


## 写盘。返回是否成功。
func SaveMeta(data: Dictionary) -> bool:
	var payload := data.duplicate(true)
	payload["version"] = CURRENT_VERSION
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("SaveService: 无法写入 " + path + "（" + str(FileAccess.get_open_error()) + "）")
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	return true


## 读盘。文件不存在或损坏时返回默认档，不抛错。
func LoadMeta() -> Dictionary:
	if not FileAccess.file_exists(path):
		return DefaultMeta()
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		return DefaultMeta()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("SaveService: 存档损坏，已回退默认档 " + path)
		return DefaultMeta()
	return Migrate(parsed)


## 版本迁移。v0 / v1 → 当前版本（v2）。
static func Migrate(data: Dictionary) -> Dictionary:
	var defaults := DefaultMeta()
	var out := defaults.duplicate(true)
	var version := int(data.get("version", 0))
	# 逐字段合并：老档有的用老档，没有的保留默认值。
	for key in data.keys():
		if key == "settings" and data[key] is Dictionary:
			var s: Dictionary = out["settings"]
			for sk in data[key].keys():
				s[sk] = data[key][sk]
			out["settings"] = s
		elif key == "stats" and data[key] is Dictionary:
			var st: Dictionary = out["stats"]
			for stk in data[key].keys():
				st[stk] = data[key][stk]
			out["stats"] = st
		else:
			out[key] = data[key]
	for key in defaults.keys():
		if not out.has(key):
			out[key] = defaults[key]
	if not (out.get("cleared_levels") is Dictionary):
		out["cleared_levels"] = {}
	if not (out.get("cleared_by_mod") is Dictionary):
		out["cleared_by_mod"] = {}
	# 兼容旧档：若 cleared_by_mod 为空但 cleared_levels 有通关记录，自动拆分成按难度独立的进度。
	var by_mod: Dictionary = out["cleared_by_mod"]
	var legacy_cleared: Dictionary = out["cleared_levels"]
	if by_mod.is_empty() and not legacy_cleared.is_empty():
		var std_bucket: Dictionary = {}
		for lid in legacy_cleared.keys():
			var rec: Variant = legacy_cleared[lid]
			if not (rec is Dictionary):
				continue
			var rdict: Dictionary = rec
			std_bucket[String(lid)] = {
				"tags": rdict.get("tags", []).duplicate(),
				"best_breaches": int(rdict.get("best_breaches", 0)),
			}
			for m in rdict.get("modifiers", []):
				var mk := String(m)
				if mk.is_empty():
					continue
				if not by_mod.has(mk):
					by_mod[mk] = {}
				(by_mod[mk] as Dictionary)[String(lid)] = {
					"tags": rdict.get("tags", []).duplicate(),
					"best_breaches": int(rdict.get("best_breaches", 0)),
				}
		if not std_bucket.is_empty():
			by_mod["standard"] = std_bucket
		out["cleared_by_mod"] = by_mod
	if not (out.get("discoveries") is Array):
		out["discoveries"] = []
	if not (out.get("discovered_ghosts") is Array):
		out["discovered_ghosts"] = []
	if not (out.get("ghost_intel") is Dictionary):
		out["ghost_intel"] = {}
	if version < 1:
		pass
	out["version"] = CURRENT_VERSION
	return out
