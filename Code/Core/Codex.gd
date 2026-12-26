class_name Codex
extends RefCounted
## 工场手记（纯逻辑 / 数据层）：记录 6 条「尤里卡物理规律」的发现条件与图鉴目录。
##
## 它不引用任何节点；接到 SimEvents 上后，玩家在实战中每首次触发一条规律，
## 就自动记入已发现列表并发出信号，由 Main 写入 SaveService 并在 HUD 弹出提示。

signal DiscoveryUnlocked(discovery_id: String, title: String)
signal GhostDiscovered(type_id: String, ghost_name: String, summary: String)
signal GhostIntelAdvanced(type_id: String, stage: int, note: String)

## 每种怪机器的「渐进解析情报」：
##   peek       —— 阶段 0（卡片初始泄露的最基本表象，绝不剧透规则）
##   clue_short —— 阶段 1（近距第一人称观察 / 选中 / 放置后初析出的行动线索）
##   parsed     —— 阶段 2（实战触发破译后的完整规则精炼版，直接标明在卡片上）
##   riddle     —— 详情面板与凝视卡的悬念谜面
##   summary    —— 破译横幅与图鉴的完整总结
const GHOST_MYSTERIES := {
	"waver": {
		"peek": "一脚悬空 · 2.0s 基拍",
		"clue_short": "顶起翘脚扶正 · 推身反会倒",
		"parsed": "顶脚立正 · 振1.0",
		"riddle": "这只单脚歪站的家伙一动不动。看看它翘起的那只脚——若有机关往那只脚顶去，会怎样？",
		"summary": "单脚失稳 · 顶起翘脚立正后每 2.0s 脉冲；两只同相叠出金白清场线。",
	},
	"relay": {
		"peek": "环状机身 · 无翘脚",
		"clue_short": "机关推它无效 · 感应脉冲接力",
		"parsed": "免机关 · 接力传波",
		"riddle": "通电机关抵在它身旁毫无反应，它甚至没有翘起的脚……它究竟在听谁的动静？",
		"summary": "完全不用机关 · 被任何脉冲扫到后 0.12s 自动再发一波，可连成跨场脉冲链。",
	},
	"hammer": {
		"peek": "前倾重锤 · 易失稳",
		"clue_short": "扶正无声 · 推背倒下砸邻格",
		"parsed": "推背砸邻 · 高俯砸",
		"riddle": "试着把它扶正，它却一声不吭。如果顺着它倾斜的方向、从它背后狠狠推倒呢？",
		"summary": "倾倒触发 · 从背后推倒时会重锤砸向前方邻格并放出强脉冲（高层可 1.45× 俯砸低层）。",
	},
	"pendulum": {
		"peek": "静悬钟摆 · 无自驱",
		"clue_short": "慢推不动 · 需邻格重击荡起",
		"parsed": "挨砸猛荡 · 振1.15",
		"riddle": "既不肯立正，也推不翻。它像一具沉重的悬摆，在等一阵足够猛的横向撞击……",
		"summary": "速度阈值 · 不吃普通慢推，挨锤鬼一砸荡出角速度后就会高频连发脉冲。",
	},
	"anchor": {
		"peek": "双足巨躯 · 两盏指示灯",
		"clue_short": "单机关顶不起 · 需两处支撑",
		"parsed": "双撑立正 · 振2.3",
		"riddle": "一台顶足或长撬使尽全力，它依然纹丝不动——仔细看它底座的两盏指示灯。",
		"summary": "双支撑巨鬼 · 必须同时有两个支撑（双机关或顶升机+顶足）才立正，单只振幅即破清场线。",
	},
}

const DISCOVERIES := [
	{
		"id": "first_pulse",
		"title": "被动之躯",
		"clue": "鬼不会自己干活——给它力，它才肯响。",
		"detail": "用任意机关顶起一只鬼的脚，让它立正并发出第一次脉冲。所有鬼都是被动的，动力只能来自鬼能机关。",
	},
	{
		"id": "clear_line",
		"title": "一拱全爆",
		"clue": "单只鬼顶不穿清场线；两只同拍的鬼站对了地方，场会烧白。",
		"detail": "让两只及以上同周期鬼的合成振幅越过清场线（1.45），直接抹杀范围内的魅——清场线无视血量与护甲。",
	},
	{
		"id": "resonance",
		"title": "机器共振",
		"clue": "同一拍一起响的鬼够多，整台工场会跟着震一下。",
		"detail": "同一 tick 内两只以上同频鬼的振幅总和越过阈值（3.0），触发机器共振：大范围穿透伤害，并给地上鬼晶充能。",
	},
	{
		"id": "auto_logistics",
		"title": "自持产线",
		"clue": "手搬总是慢一步；让传送带与装卸臂替你跑腿。",
		"detail": "用传送带与装卸臂完成自动换晶/送料。空晶随轨道绕经脉冲区充能，再被装卸臂塞回机关，整座机器便可永动自转。",
	},
	{
		"id": "hammer_chain",
		"title": "机巧联动",
		"clue": "倒下的鬼不是废物——它砸向哪一格，哪一格就吃一记冲量。",
		"detail": "触发鬼对鬼的物理砸击（如顶足推倒锤鬼砸向摆锤鬼，或二层锤鬼高空俯砸一层）。砸脚帮对方立正，砸身把对方推倒。",
	},
	{
		"id": "outlaw_annex",
		"title": "先斩后奏",
		"clue": "领地外也能落子，只是要付利息——守到扩地，它就是你的。",
		"detail": "在允许越界的夜里于领地外建造造物，并守住这一波直到领地扩张将其收编合法化。",
	},
]

const ENEMY_ENTRIES := [
	{
		"name": "普通魅",
		"tag": "均衡 · 直行",
		"desc": "无视一切物理碰撞，径直走向中央保护区。受普通脉冲伤害，也吃清场线抹杀。",
	},
	{
		"name": "疾魅",
		"tag": "高速 · 脆壳",
		"desc": "血量薄但速度极快（0.95 格/秒），常常 360° 齐冲。考验场区覆盖的完整度，不能只守一面。",
	},
	{
		"name": "甲魅",
		"tag": "厚甲 · 减伤",
		"desc": "护甲只吃普通脉冲 40%–50% 的持续伤害，硬磨非常慢；但清场线无视护甲，越线即瞬间抹杀。",
	},
	{
		"name": "魅王",
		"tag": "终波 · 一漏即败",
		"desc": "血厚、重甲（仅吃 20% 持续伤）、移速慢，但一旦踏入中央立即判负。把清场泡盖在它必经之路上是唯一干脆的破法。",
	},
]

var discovered: Dictionary = {}
var discovered_ghosts: Dictionary = {}
var ghost_intel: Dictionary = {}  # type_id -> int (0=未接触, 1=初析观察, 2=完全破译)


## 从存档数组初始化已发现集合。
func LoadList(list: Array) -> void:
	discovered.clear()
	var valid_disc := {}
	for entry in DISCOVERIES:
		valid_disc[String(entry.get("id", ""))] = true
	for id in list:
		var s := String(id)
		if valid_disc.has(s):
			discovered[s] = true


## 从存档数组初始化已破译的怪机器集合（自动过滤已精简的旧版条目）。
func LoadGhostList(list: Array) -> void:
	discovered_ghosts.clear()
	for id in list:
		var s := String(id)
		if GHOST_MYSTERIES.has(s):
			discovered_ghosts[s] = true
			ghost_intel[s] = 2


## 从存档字典初始化渐进解析阶段（0 / 1 / 2，自动过滤已精简的旧版条目）。
func LoadGhostIntel(map: Dictionary) -> void:
	ghost_intel.clear()
	for k in map.keys():
		var s := String(k)
		if GHOST_MYSTERIES.has(s):
			var st := clampi(int(map[k]), 0, 2)
			if st > 0:
				ghost_intel[s] = st
	for gid in discovered_ghosts.keys():
		ghost_intel[String(gid)] = 2


## 导出渐进解析阶段字典。
func ExportGhostIntel() -> Dictionary:
	var out: Dictionary = {}
	for gid in GHOST_MYSTERIES.keys():
		var s := String(gid)
		var st := GhostIntelStage(s)
		if st > 0:
			out[s] = st
	return out


## 返回某类鬼当前的卡片解析阶段：0=仅露基本表象, 1=已近距初析线索, 2=完全破译。
func GhostIntelStage(type_id: String) -> int:
	if discovered_ghosts.has(type_id):
		return 2
	return clampi(int(ghost_intel.get(type_id, 0)), 0, 2)


## 近距观察 / 选中 / 建造后将某类鬼从阶段 0 推进到阶段 1（初析线索，绝不跳过实战破译）。
func ObserveGhost(type_id: String) -> bool:
	if type_id.is_empty() or GhostIntelStage(type_id) >= 1:
		return false
	if GameData.Ghost(type_id).is_empty():
		return false
	ghost_intel[type_id] = 1
	GhostIntelAdvanced.emit(type_id, 1, GhostClueShort(type_id))
	return true


static func GhostPeek(type_id: String) -> String:
	var entry: Dictionary = GHOST_MYSTERIES.get(type_id, {})
	return String(entry.get("peek", "未知物理构型"))


static func GhostClueShort(type_id: String) -> String:
	var entry: Dictionary = GHOST_MYSTERIES.get(type_id, {})
	return String(entry.get("clue_short", "尝试以不同方向触碰它"))


static func GhostParsedLine(type_id: String) -> String:
	var entry: Dictionary = GHOST_MYSTERIES.get(type_id, {})
	return String(entry.get("parsed", GhostRuleSummary(type_id)))


## 导出为存档数组（保持声明顺序）。
func ExportList() -> Array:
	var out: Array = []
	for entry in DISCOVERIES:
		var id := String(entry["id"])
		if discovered.has(id):
			out.append(id)
	return out


## 导出已破译怪机器列表。
func ExportGhostList() -> Array:
	var out: Array = []
	for gid in GHOST_MYSTERIES.keys():
		if discovered_ghosts.has(String(gid)):
			out.append(String(gid))
	return out


func IsDiscovered(id: String) -> bool:
	return discovered.has(id)


func IsGhostDiscovered(type_id: String) -> bool:
	return discovered_ghosts.has(type_id)


func Count() -> int:
	return discovered.size()


func GhostDiscoveredCount() -> int:
	return discovered_ghosts.size()


static func Total() -> int:
	return DISCOVERIES.size()


static func GhostTotal() -> int:
	return GHOST_MYSTERIES.size()


static func GhostRiddle(type_id: String) -> String:
	var entry: Dictionary = GHOST_MYSTERIES.get(type_id, {})
	return String(entry.get("riddle", "这只怪机器的触发条件尚未明朗。试着用不同方向、机关或邻鬼去触碰它。"))


static func GhostRuleSummary(type_id: String) -> String:
	var entry: Dictionary = GHOST_MYSTERIES.get(type_id, {})
	return String(entry.get("summary", ""))


## 一句白话触发公式（用于底栏悬停提示、3D 详情栏与触发图鉴，让所有组件的输入→触发→输出一目了然）。
static func TriggerFormula(kind: String, type_id: String) -> String:
	match type_id:
		"waver":
			return "【翘脚鬼】怎么触发：在旁边放「顶足/长撬/下方顶升」对准它即可 ➔ 效果：每 2s 跳起发波，并给轨道上的空晶充能"
		"relay":
			return "【接力鬼】怎么触发：免机关！只需摆在任意发波鬼的射程圈内 ➔ 效果：被波扫到后 360° 旋身自动接力再发一圈波"
		"hammer":
			return "【锤鬼】怎么触发：任意「顶足/长撬」对准它推动即可（按 R 调挥锤方向）➔ 效果：挥重锤砸向前方邻格发强波，专砸「摆锤鬼」"
		"pendulum":
			return "【摆锤鬼】怎么触发：普通机关推不动！必须让「锤鬼」从旁边重砸它 ➔ 效果：被砸出大幅钟摆荡动后高频连发脉冲"
		"anchor":
			return "【锚鬼】怎么触发：任意「2 台机关」同时对准它（双侧顶足，或下方顶升+侧面顶足）➔ 效果：顿地放出 2.3 超强波"
		"pusher":
			return "【顶足机关】怎么用：插有电鬼晶（4电撑8秒），箭头对准相邻鬼即可驱动！紧贴旁边铺一圈闭合传送带即可自动换晶"
		"crank":
			return "【长撬机关】怎么用：插有电鬼晶，箭头伸出 2 格同时驱动并排两只鬼！紧贴旁边铺闭合传送带即可自动换晶"
		"lifter":
			return "【顶升机关】怎么用：摆在龙门机架正下方并插电 ➔ 垂直穿架顶起正上方二层的鬼，不占上层格子"
		"belt":
			return "【传送带】怎么用：紧贴机关铺成一圈闭合环路（如 2×2 四格环）并放上备用晶 ➔ 机关自动吸满晶、吐空晶绕发波鬼充满永动！"
		"elevator":
			return "【升降梯】怎么用：摆在低层、正上方建龙门机架 ➔ 把底层充满电的鬼晶垂直运上二/三层高塔"
		"arm":
			return "【装卸臂】怎么用：进阶跨格/跨层高速换晶臂！摆在传送带与多台机关之间（支持跨 ±1 层），无需贴边也能自动换晶"
		"gantry":
			return "【龙门机架】怎么用：切到 L1/L2 层搭建 ➔ 凌空搭起承重平台（高层鬼振幅射程递增，切回底层自动隐藏上层）"
		"crystal":
			return "【鬼晶】怎么用：唯一能源容器！满电插机关消耗，耗尽后经传送带绕过发波鬼光圈自动充满（壳永不消失）"
	match kind:
		"ghost":
			return "【鬼】被动发波体，需对应机关或邻鬼联动触发"
		"mechanism":
			return "【机关】插有电鬼晶持续发力，紧贴闭合传送带自动换晶"
	return ""


## 破译一种怪机器的物理规律；首次破译返回 true 并广播 GhostDiscovered。
func UnlockGhost(type_id: String) -> bool:
	if type_id.is_empty() or discovered_ghosts.has(type_id):
		return false
	var def := GameData.Ghost(type_id)
	if def.is_empty():
		return false
	discovered_ghosts[type_id] = true
	ghost_intel[type_id] = 2
	var gname := String(def.get("name", type_id))
	GhostIntelAdvanced.emit(type_id, 2, GhostParsedLine(type_id))
	GhostDiscovered.emit(type_id, gname, GhostRuleSummary(type_id))
	return true


## 手动记入一条发现；首次发现返回 true 并广播信号。
func Unlock(id: String) -> bool:
	if discovered.has(id):
		return false
	var title := ""
	for entry in DISCOVERIES:
		if String(entry["id"]) == id:
			title = String(entry["title"])
			break
	if title.is_empty():
		return false
	discovered[id] = true
	DiscoveryUnlocked.emit(id, title)
	return true


## 接到 Sim 上，监听真实玩法事件自动解锁规律。使用 WeakRef 避免循环引用。
func Bind(sim: Sim) -> void:
	var weak_self: WeakRef = weakref(self)
	var weak_sim: WeakRef = weakref(sim)
	sim.events.GhostPulse.connect(func(gid: int, _pos: Vector2, _amp: float, _period: float):
		var c: Codex = weak_self.get_ref() as Codex
		var s: Sim = weak_sim.get_ref() as Sim
		if c == null:
			return
		c.Unlock("first_pulse")
		if s != null:
			var g: SimGhost = s.ghosts.get(gid)
			if g != null:
				c.UnlockGhost(g.type_id)
	)
	sim.events.GhostStood.connect(func(gid: int):
		var c: Codex = weak_self.get_ref() as Codex
		var s: Sim = weak_sim.get_ref() as Sim
		if c != null and s != null:
			var g: SimGhost = s.ghosts.get(gid)
			if g != null and not g.IsBrace():
				c.UnlockGhost(g.type_id)
	)
	sim.events.EnemyKilled.connect(func(_eid: int, _pos: Vector2, by_clear: bool):
		var c: Codex = weak_self.get_ref() as Codex
		if c != null and by_clear:
			c.Unlock("clear_line")
	)
	sim.events.ResonanceBurst.connect(func(_pos: Vector2, _amp: float, _rad: float):
		var c: Codex = weak_self.get_ref() as Codex
		if c != null:
			c.Unlock("resonance")
	)
	sim.events.SwapperWorked.connect(func(_sid: int, _mid: int, _cid: int):
		var c: Codex = weak_self.get_ref() as Codex
		if c != null:
			c.Unlock("auto_logistics")
	)
	sim.events.BeltDelivered.connect(func(_bid: int, _cid: int):
		var c: Codex = weak_self.get_ref() as Codex
		if c != null:
			c.Unlock("auto_logistics")
	)
	sim.events.GhostStruck.connect(func(striker_id: int, _b: int, _pos: Vector2, _helps: bool):
		var c: Codex = weak_self.get_ref() as Codex
		var s: Sim = weak_sim.get_ref() as Sim
		if c != null:
			c.Unlock("hammer_chain")
			if s != null:
				var sg: SimGhost = s.ghosts.get(striker_id)
				if sg != null:
					c.UnlockGhost(sg.type_id)
	)
	sim.events.TerritoryExpanded.connect(func(_rect: Rect2i, annexed: int):
		var c: Codex = weak_self.get_ref() as Codex
		if c != null and annexed > 0:
			c.Unlock("outlaw_annex")
	)
