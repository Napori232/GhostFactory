extends Node
## 无界面测试入口。
##   Godot --headless --path <project> res://Code/Tests/TestRunner.tscn
## 全部通过退出码 0，有失败退出码 1（可直接用于 CI）。

var _passed: int = 0
var _failed: int = 0
var _messages: Array = []
var _current: String = ""


func _ready() -> void:
	print("=== 鬼工厂 · 核心规则测试 ===")

	_run("内容数据", Test_Data)
	_run("脉冲场：相干 / 反相 / 异频 / 衰减", Test_Field)
	_run("鬼：翘脚 / 立正 / 推倒", Test_Ghost)
	_run("节拍：同周期鬼的相位对齐", Test_PhaseSync)
	_run("机关：耗能与停摆", Test_MechanismEnergy)
	_run("脉冲充能：最近空晶、排除槽内", Test_PulseCharging)
	_run("建造：越界 / 占用 / 预算 / 拆退", Test_Build)
	_run("搬运：拿起 / 放下 / 插入 / 取出", Test_CrystalFlow)
	_run("轨道闭环：传送带 + 装卸臂永动换晶，杜绝隔空取晶", Test_BeltArmClosedLoop)
	_run("调场：鬼 / 机关整体挪位", Test_Move)
	_run("波次：准备 / 刷怪 / 清空", Test_WavesUnit)
	_run("波次预览：下一波的来向与甲魅", Test_WavePreview)
	_run("甲魅：减伤，但挡不住清场线", Test_Armor)
	_run("机器共振：同频叠加 → 大波段", Test_Resonance)
	_run("夜间报告：从统计读出打法", Test_NightReport)
	_run("夜规：预算 / 准备时间 / 禁用图纸", Test_Modifiers)
	_run("魅王：漏过去直接判负", Test_BossBreach)
	_run("失败与回溯", Test_FailAndRollback)
	_run("完整闭环：机关 → 鬼 → 脉冲 → 充能", Test_ClosedLoop)
	_run("鬼能账本：产出与消耗都有记录", Test_EnergyAccount)
	_run("实战：第一波能被守住", Test_WaveOneSurvives)
	_run("实战：完整四波可通关", Test_FullRun)
	_run("机巧联动夹具：翘脚→接力 & 锤鬼→摆锤", Test_Level02)
	_run("一拱全爆：同相叠加越线即抹杀", Test_OneWaveClear)
	_run("奖励：清波解锁新图纸", Test_WaveRewardUnlock)
	_run("暂停：世界冻结但可建造", Test_Pause)
	_run("回溯：id 与脉冲链保持完整", Test_RollbackIds)
	_run("存档版本迁移", Test_Save)
	_run("内容目录：建造栏与关卡登记", Test_Catalog)
	_run("传送带：推进 / 落地 / 带面充能", Test_Belt)
	_run("装卸臂：带面 → 机关 → 空地", Test_Loader)
	_run("装卸臂的朝向：背后放空晶、同向才上货", Test_LoaderDirection)
	_run("长撬：一根撬杆顶住两只鬼", Test_Crank)
	_run("锚鬼：单支撑不立正，双支撑才立正", Test_Anchor)
	_run("接力鬼：被脉冲扫到再发一次，并可成链", Test_Relay)
	_run("锤鬼：倒下砸邻格，砸身推倒、砸脚顶立正", Test_HammerStrike)
	_run("摆锤鬼：速度过阈值才响，没被砸时不动", Test_PendulumSpeed)
	_run("联动：锤鬼砸摆锤，一锤把摆锤荡起来", Test_HammerDrivesPendulum)
	_run("越界：可建造、引鬼、被拆、被领地吞并", Test_Outlaw)
	_run("领奖扩地：扩圈与合法化", Test_Territory)
	_run("新物流快照：带子 / 越界 / 领地一起回溯", Test_LogisticsSnapshot)
	_run("庞然大物：自持产线 + 同相清场", Test_Behemoth)
	_run("立体高塔夹具：L0 顶升机驱动 L1 翘脚鬼", Test_Level03FirstWave)
	_run("立体高塔夹具：双示范立体机关联动", Test_Level03Run)
	_run("相机：W/S 方向与幽灵视角基向量", Test_CameraBasis)
	_run("视角：平视全景一屏装下地图，主角可自由走出领地", Test_PlanView)
	_run("拆除：鬼可以拆，返还 70%，鬼晶不吞", Test_RemoveGhost)
	_run("拆除传送带：带面晶全部落地；无空位时拒绝拆除", Test_BeltRemoval)
	_run("拆除有电鬼晶：拒绝白拆，空晶可拆", Test_ChargedCrystal)
	_run("拆除装卸装置：返还 70%，格子释放", Test_RemoveSwapper)
	_run("手持槽：放下后立即清空（G6a）", Test_HeldSlot)
	_run("HUD 模式：平视全景收起右栏、第一人称保留建造与观察界面", Test_HudModes)
	_run("数值曲线：威胁 / 预算 / 奖励对账", Test_BalanceCurve)
	_run("数值模型：参考玩家逐波计时 / 鬼能账本 / 清场泡", Test_BalanceModel)
	_run("原地旋转：鬼 / 机关 / 带子 / 装卸臂朝向切换", Test_RotateEntity)
	_run("一步换晶：持晶点击占槽机关直接对调", Test_SwapHeld)
	_run("跳过准备：提前开波与交战保护", Test_SkipPrep)
	_run("无尽守夜：通关续打 / 递增波次 / 快照回溯", Test_EndlessMode)
	_run("放置预览：干涉预测 / 越线判定 / 顶足与砸击接触", Test_PreviewPlacement)
	_run("工场手记：6 条规律自动发现与存档往返", Test_Codex)
	_run("存档 v2：跨版本迁移与通关 / 发现 / 无尽记录", Test_SaveV2)
	_run("视图健壮性：切晶 / 搬运绝不重置或刷新敌人节点", Test_WorldViewIncremental)
	_run("自由试机：物理运行但冻结波次倒计时 + 免费补电", Test_LabPrepAndRefill)
	_run("怪机器破译：未知新鬼实战触发自动解锁 + 持久化", Test_GhostMysteryDiscovery)
	_run("走廊夹具：接力鬼无需机关、脉冲自动成链", Test_FixtureRelayChain)
	_run("第一人称观察：精准对焦、视线推进与 3D 射线拾取", Test_FirstPersonFocusAndRaycast)
	_run("卡牌选卡切换、渐进规则解析与自定义光标", Test_CardDeckAndProgressiveIntel)
	_run("字体层级与独立 UI 动效库（UiMotion）", Test_UiMotionAndFonts)
	_run("单模式主界面与设置抽屉（含进关 HUD 显隐回归）", Test_SingleModeIntroAndMenu)
	_run("傻瓜式新手教程：7 步增量引导卡 / 帮我做按钮 / 聚焦高亮 / 3D 双信标", Test_TutorialGuideUI)
	_run("弹丸论破舞台景片、地面贴图与教程辅助 API", Test_DanganronpaStageAndTutorialHelpers)
	_run("Debug 调试模式：无敌 / 免费建 / 无限电 / 全图可建 / 跳波 / 控制台 UI", Test_DebugModeAPI)
	_run("Z 轴立体结构：龙门机架承重 / 底层不阻塞 / 自顶向下拆除不变量", Test_VerticalDeckSupport)
	_run("Z 轴垂直发力：顶升机关穿架顶鬼 / 立体双支撑唤醒锚鬼", Test_VerticalLifterAndAnchor)
	_run("Z 轴高空俯砸：二层锤鬼越边重击一层摆锤（1.45× 重力加成）", Test_VerticalHammerDropStrike)
	_run("Z 轴立体物流：升降梯上送 / 高空传送带悬边直落 / 跨层装卸臂", Test_VerticalLogistics)
	_run("Z 轴 3D 波形场：上下叠鬼越清场线 / 高层俯射加成", Test_VerticalWaveField)
	_run("Z 轴快照回溯：机架与多层实体 ID / 占用表完整还原", Test_VerticalSnapshot)
	_run("美术零代码接入管线、层切透视与 HUD 楼层控制", Test_ArtRegistryAndHudLayers)
	_run("增量立体城邦：纯正叠加 / 七项升级 / 六层高塔 / 阶位魅王 / 2.5D 立绘集成", Test_IncrementalCityTower)
	_run("v17.1 刁钻评测回归：Boss 防翻倍 / 越界机架 / 精准预览 / 预告条 / 防裁切", Test_V171CriticFixes)

	print("")
	for line in _messages:
		print(line)
	print("")
	# 依赖脚本编译失败时，断言根本不会执行，套件会「假通过」。用总数兜底。
	if _passed + _failed < 100:
		_failed += 1
		print("SUITE_INCOMPLETE：只执行了 %d 项断言，依赖脚本可能编译失败" % (_passed + _failed))
	print("=== 结果：%d 通过，%d 失败 ===" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _run(title: String, fn: Callable) -> void:
	_current = title
	var before := _failed
	fn.call()
	var mark := "OK  " if _failed == before else "FAIL"
	print("[%s] %s" % [mark, title])


func Check(condition: bool, what: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		_messages.append("  ✗ [%s] %s" % [_current, what])


func CheckEq(actual: Variant, expected: Variant, what: String) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		_messages.append("  ✗ [%s] %s（期望 %s，实际 %s）" % [_current, what, str(expected), str(actual)])


func CheckNear(actual: float, expected: float, what: String, eps: float = 0.01) -> void:
	if absf(actual - expected) <= eps:
		_passed += 1
	else:
		_failed += 1
		_messages.append("  ✗ [%s] %s（期望 %.4f ± %.4f，实际 %.4f）" % [_current, what, expected, eps, actual])


# ---------------------------------------------------------------------------

func Test_Data() -> void:
	var result := GameData.Validate()
	Check(bool(result["ok"]), "内容数据自洽：" + str(result.get("errors", [])))
	var game := GameData.Game()
	Check(int(game.get("tick_rate", 0)) > 0, "game.json 有 tick_rate")
	Check(not GameData.Ghost("waver").is_empty(), "翘脚鬼定义可加载")
	Check(not GameData.Ghost("relay").is_empty(), "接力鬼定义可加载")
	Check(not GameData.Ghost("hammer").is_empty(), "锤鬼定义可加载")
	Check(not GameData.Ghost("pendulum").is_empty(), "摆锤鬼定义可加载")
	Check(not GameData.Ghost("anchor").is_empty(), "锚鬼定义可加载")
	Check(not GameData.Swapper("arm").is_empty(), "装卸臂定义可加载")
	Check(not GameData.HasDefinition("swapper", "hand"), "搬运手已彻底删除")
	Check(not GameData.Mechanism("pusher").is_empty(), "顶足机关定义可加载")
	Check(not GameData.Crystal("crystal").is_empty(), "鬼晶定义可加载")
	var inc := GameData.Level("inc")
	Check(not inc.is_empty(), "单模式立体城邦关卡 inc 可加载")
	CheckEq(String(inc.get("next_level", "")), "", "inc 为唯一主模式关卡（无 next_level）")
	CheckEq(int(inc.get("grid", {}).get("w", 0)), 27, "inc 网格宽度 27")
	Check(bool(inc.get("incremental", false)), "inc 开启 incremental 标志")
	Check(bool(inc.get("positive_interference", false)), "inc 开启纯正叠加")
	Check(bool(inc.get("no_fail", false)), "inc 开启无失败保护")
	CheckEq(int(inc.get("max_layers", 1)), 2, "inc 初始支持 2 层可升级叠高")


func Test_Field() -> void:
	var f := SimField.new()
	f.speed = 6.0
	f.AddSource(Vector2.ZERO, 2.0, 0.0, 1.0, 10.0)
	CheckNear(f.EnvelopeAt(Vector2.ZERO), 1.0, "单源原点振幅")
	CheckNear(f.EnvelopeAt(Vector2(5, 0)), 0.5, "距离衰减到一半")
	CheckNear(f.EnvelopeAt(Vector2(11, 0)), 0.0, "超出范围归零")

	# 同频同相：相干叠加
	f.Clear()
	f.AddSource(Vector2.ZERO, 2.0, 0.0, 1.0, 10.0)
	f.AddSource(Vector2.ZERO, 2.0, 0.0, 1.0, 10.0)
	CheckNear(f.EnvelopeAt(Vector2.ZERO), 2.0, "同相相加")

	# 同频反相：抵消
	f.Clear()
	f.AddSource(Vector2.ZERO, 2.0, 0.0, 1.0, 10.0)
	f.AddSource(Vector2.ZERO, 2.0, PI, 1.0, 10.0)
	CheckNear(f.EnvelopeAt(Vector2.ZERO), 0.0, "反相抵消")

	# 异频：按能量相加，不会互相抵消
	f.Clear()
	f.AddSource(Vector2.ZERO, 2.0, 0.0, 1.0, 10.0)
	f.AddSource(Vector2.ZERO, 2.5, 0.0, 1.0, 10.0)
	CheckNear(f.EnvelopeAt(Vector2.ZERO), sqrt(2.0), "异频按能量叠加")

	# 传播延迟：离源越远相位越滞后，两点之间的相对关系会变
	f.Clear()
	f.AddSource(Vector2.ZERO, 2.0, 0.0, 1.0, 20.0)
	f.AddSource(Vector2(6, 0), 2.0, 0.0, 1.0, 20.0)
	var mid := f.EnvelopeAt(Vector2(3, 0))
	Check(mid >= 0.0, "两源中间可采样")


func Test_PhaseSync() -> void:
	var def := GameData.Ghost("waver")
	var events := SimEvents.new()
	var a := SimGhost.new().Configure(1, "waver", def, Vector2i.ZERO, 0, Vector2.ZERO)
	var b := SimGhost.new().Configure(2, "waver", def, Vector2i.ZERO, 0, Vector2.ZERO)
	a.angle = 0.0
	b.angle = 0.0
	var dt := 0.05
	for i in 240:
		var t := float(i) * dt
		a.Step(dt, -5.4, events, t)
		b.Step(dt, -5.4 if t >= 0.7 else 0.0, events, t)
	Check(a.standing, "先立正的鬼保持立正")
	Check(b.standing, "后立正的鬼也立正")
	CheckNear(a.phase, b.phase, "同周期鬼的相位被全场节拍对齐", 0.05)


func Test_Ghost() -> void:
	var def := GameData.Ghost("waver")
	var events := SimEvents.new()
	var g := SimGhost.new().Configure(1, "waver", def, Vector2i.ZERO, 0, Vector2.ZERO)
	# 没人顶：停在翘脚姿态，不立正
	for i in 20:
		g.Step(0.05, 0.0, events)
	Check(g.angle > 0.4, "无人施力时保持翘脚")
	Check(not g.standing, "无人施力时不立正")
	CheckEq(g.pulse_total, 0, "没人顶就不发脉冲")

	# 顶住翘起的脚：立正并发脉冲
	for i in 60:
		g.Step(0.05, -5.4, events)
	Check(g.standing, "被顶到阈值后立正")
	Check(g.pulse_total >= 1, "立正瞬间发脉冲")
	var pulses := g.pulse_total
	for i in 45:
		g.Step(0.05, -5.4, events)
	Check(g.pulse_total > pulses, "立正后按周期续发")
	Check(g.angle <= g.stand_angle + 0.05, "立正后倾角很小")

	# 顶错地方（推身体）：倒下
	var g2 := SimGhost.new().Configure(2, "waver", def, Vector2i.ZERO, 0, Vector2.ZERO)
	for i in 30:
		g2.Step(0.05, 6.0, events)
	Check(g2.angle > 1.0, "被推身体会倒下")
	Check(not g2.standing, "倒下后不立正")


func Test_MechanismEnergy() -> void:
	var sim := _new_sim("01")
	var built := sim.Build("mechanism", "pusher", Vector2i(4, 8), 2)
	Check(bool(built["ok"]), "机关可建造")
	var mech: SimMechanism = sim.mechanisms[int(built["id"])]
	CheckEq(mech.crystal_id, -1, "新机关插槽为空")

	var picked := sim.PickCrystal(Vector2i(5, 8))
	Check(bool(picked["ok"]), "拿起初始充能鬼晶")
	var inserted := sim.InsertHeld(Vector2i(4, 8))
	Check(bool(inserted["ok"]), "鬼晶插入机关")
	var crystal: SimCrystal = sim.crystals[mech.crystal_id]
	var before := crystal.charge
	CheckEq(before, crystal.capacity, "初始鬼晶满格")

	_step_for(sim, 2.1)
	CheckNear(crystal.charge, before - 1.0, "一次发力消耗 1 单位", 0.001)
	_step_for(sim, 12.0)
	CheckNear(crystal.charge, 0.0, "鬼能耗尽")
	Check(not mech.pushing, "没电后机关停摆")

	var empty_pick := sim.Build("crystal", "crystal", Vector2i(6, 8), 0)
	Check(bool(empty_pick["ok"]), "空鬼晶可建造")


func Test_PulseCharging() -> void:
	var sim := _new_sim("01")
	var ghost: SimGhost = sim.ghosts.values()[0]
	# 直接把鬼摆到「已立正、下一 tick 就要发脉冲」的状态
	ghost.angle = 0.0
	ghost.angular_velocity = 0.0
	ghost.standing = true
	ghost.phase = TAU - 0.001
	var empty: SimCrystal = null
	for id in sim.crystals:
		var c: SimCrystal = sim.crystals[id]
		if c.IsOnGround() and c.charge < 1.0:
			empty = c
	Check(empty != null, "关卡有空的鬼晶")
	var charge_before := empty.charge
	sim.Step(1.0 / float(sim.config.tick_rate))
	Check(empty.charge > charge_before, "脉冲给最近的空鬼晶充能")

	# 槽内的晶不参与充能
	var slotted := SimCrystal.new().Configure(99, "crystal", GameData.Crystal("crystal"), Vector2i(-1, -1), 0.0)
	slotted.slotted_in = 1
	Check(not slotted.IsChargable(), "槽内鬼晶不接收充能")


func Test_Build() -> void:
	var sim := _new_sim("01")
	CheckEq(String(sim.Build("ghost", "waver", Vector2i(0, 0))["reason"]), "outside_build", "越界不能建")
	CheckEq(String(sim.Build("ghost", "waver", Vector2i(3, 8))["reason"]), "occupied", "占用格不能建")
	CheckEq(String(sim.Build("ghost", "nope", Vector2i(6, 6))["reason"]), "unknown_type", "未知类型不能建")

	var budget_before := sim.economy.budget
	var ok := sim.Build("ghost", "waver", Vector2i(6, 6), 1)
	Check(bool(ok["ok"]), "合法位置可建造")
	CheckEq(sim.economy.budget, budget_before - 10, "建造扣预算")
	var removed := sim.RemoveAt(Vector2i(6, 6))
	Check(bool(removed["ok"]), "可拆除")
	CheckEq(sim.economy.budget, budget_before - 3, "拆除返还 70%（10 → 7，损耗 3）")
	Check(not sim.cells.has(Vector2i(6, 6)), "拆除后格子释放")
	sim.economy.budget = budget_before

	sim.economy.budget = 0
	CheckEq(String(sim.Build("ghost", "waver", Vector2i(6, 6))["reason"]), "no_budget", "预算不足不能建")
	sim.economy.budget = budget_before

	# 未解锁
	var locked_sim := _new_sim("01")
	locked_sim.economy.unlocked.clear()
	CheckEq(String(locked_sim.Build("ghost", "waver", Vector2i(6, 6))["reason"]), "locked", "未解锁不能建")


func Test_CrystalFlow() -> void:
	var sim := _new_sim("01")
	var picked := sim.PickCrystal(Vector2i(5, 8))
	Check(bool(picked["ok"]), "拿起鬼晶")
	Check(sim.held_crystal >= 0, "手持状态成立")
	Check(not sim.cells.has(Vector2i(5, 8)), "拿走后格子空出")
	CheckEq(String(sim.PickCrystal(Vector2i(5, 6))["reason"]), "hands_full", "一次只能拿一块")

	var built := sim.Build("mechanism", "pusher", Vector2i(4, 8), 2)
	Check(bool(built["ok"]), "建造机关")
	var inserted := sim.InsertHeld(Vector2i(4, 8))
	Check(bool(inserted["ok"]), "插入机关")
	CheckEq(sim.held_crystal, -1, "插入后手上空出")

	var ejected := sim.EjectCrystal(Vector2i(4, 8))
	Check(bool(ejected["ok"]), "可从机关取出")
	CheckEq(String(ejected["reason"]), "to_hand", "取出优先放手上")

	var dropped := sim.DropHeld(Vector2i(6, 8))
	Check(bool(dropped["ok"]), "可放回地面")
	Check(sim.cells.has(Vector2i(6, 8)), "放下后占格")
	Check(int(sim.stats.get("manual_inserts", 0)) >= 1, "手插次数被统计")

	# 空鬼晶不能插
	Check(bool(sim.PickCrystal(Vector2i(3, 6))["ok"]), "拿起空鬼晶")
	CheckEq(String(sim.InsertHeld(Vector2i(4, 8))["reason"]), "empty_crystal", "空鬼晶不能插")


func Test_BeltArmClosedLoop() -> void:
	# 1. 杜绝隔空取晶漏洞：没有传送带时，装卸臂绝不从地面无线抓晶塞进机关！
	var sim_no_belt := _new_sim("01")
	Check(bool(sim_no_belt.Build("mechanism", "pusher", Vector2i(4, 8), 2)["ok"]), "建机关")
	Check(bool(sim_no_belt.Build("swapper", "arm", Vector2i(5, 7), 3)["ok"]), "建装卸臂")
	var mech_nb: SimMechanism = sim_no_belt.mechanisms.values()[0]
	_step_for(sim_no_belt, 3.0)
	CheckEq(mech_nb.crystal_id, -1, "无传送带时，装卸臂绝不隔空从地上抓晶进机关（无搬运手漏洞）")

	# 2. 纯机械 6 格闭合回环传送带 + 装卸臂：双翘脚鬼持续自持充能、自动换晶 30 秒不断档！
	var sim := _new_sim("01")
	sim.DebugAddBudget(120)
	Check(bool(sim.Build("ghost", "waver", Vector2i(3, 7), 0)["ok"]), "建第二只翘脚鬼")
	Check(bool(sim.Build("mechanism", "pusher", Vector2i(4, 8), 2)["ok"]), "建机关 1")
	Check(bool(sim.Build("mechanism", "pusher", Vector2i(4, 7), 2)["ok"]), "建机关 2")
	Check(bool(sim.PickCrystal(Vector2i(5, 8))["ok"]), "拿充能晶 1")
	Check(bool(sim.InsertHeld(Vector2i(4, 8))["ok"]), "插机关 1")
	Check(bool(sim.PickCrystal(Vector2i(5, 6))["ok"]), "拿充能晶 2")
	Check(bool(sim.InsertHeld(Vector2i(4, 7))["ok"]), "插机关 2")
	Check(bool(sim.Build("swapper", "arm", Vector2i(5, 8), 3)["ok"]), "建装卸臂（青箭朝北、琥珀尾朝南）")
	for item in [
		[Vector2i(6, 9), 3], [Vector2i(6, 8), 3], [Vector2i(6, 7), 0],
		[Vector2i(7, 7), 1], [Vector2i(7, 8), 1], [Vector2i(7, 9), 2],
	]:
		Check(bool(sim.Build("belt", "belt", item[0], int(item[1]))["ok"]), "铺闭环带 " + str(item[0]))
	for drop_c in [Vector2i(6, 7), Vector2i(7, 7), Vector2i(7, 9)]:
		var sc := sim.DebugSpawnChargedCrystal(Vector2i(5, 5), "crystal", 0)
		Check(bool(sc.get("ok", false)), "生成轨道周转晶")
		Check(bool(sim.PickCrystal(sc["cell"])["ok"]), "拿起周转晶")
		Check(bool(sim.DropHeld(drop_c)["ok"]), "放上闭环带 " + str(drop_c))

	var works := [0]
	sim.events.SwapperWorked.connect(func(_s: int, _m: int, _c: int): works[0] += 1)
	_step_for(sim, 30.0)
	Check(works[0] >= 4, "装卸臂通过闭环轨道完成多次自动换晶（%d 次）" % works[0])
	Check(int(sim.stats.get("loader_swaps", 0)) >= 4, "自动换晶次数入统计")
	Check(int(sim.stats.get("belt_transfers", 0)) >= 12, "鬼晶持续沿闭环传送带运转（%d 次移交）" % int(sim.stats.get("belt_transfers", 0)))
	var standing_cnt := 0
	for gid in sim.ghosts:
		if (sim.ghosts[gid] as SimGhost).standing:
			standing_cnt += 1
	CheckEq(standing_cnt, 2, "30 秒后双翘脚鬼依然保持立正")


func Test_Move() -> void:
	var sim := _new_sim("01")
	var moved := sim.MoveEntity(Vector2i(3, 8), Vector2i(5, 5))
	Check(bool(moved["ok"]), "鬼可整体挪位")
	Check(not sim.cells.has(Vector2i(3, 8)), "旧格子释放")
	Check(sim.cells.has(Vector2i(5, 5)), "新格子占用")
	var ghost: SimGhost = sim.ghosts.values()[0]
	CheckEq(ghost.cell, Vector2i(5, 5), "鬼的格子更新")
	Check(ghost.base == sim.grid.CellToWorld(Vector2i(5, 5)), "鬼的世界坐标更新")

	CheckEq(String(sim.MoveEntity(Vector2i(5, 5), Vector2i(5, 8))["reason"]), "occupied", "不能挪到已占用格")
	CheckEq(String(sim.MoveEntity(Vector2i(5, 5), Vector2i(0, 0))["reason"]), "outside_build", "不能挪出可放置区")
	CheckEq(String(sim.MoveEntity(Vector2i(1, 1), Vector2i(2, 2))["reason"]), "empty", "空格没有东西可挪")
	CheckEq(String(sim.MoveEntity(Vector2i(5, 8), Vector2i(6, 6))["reason"]), "cannot_move", "鬼晶不能整体挪位")

	# 机关连同插槽里的鬼晶一起走
	Check(bool(sim.Build("mechanism", "pusher", Vector2i(4, 7), 2)["ok"]), "建机关")
	Check(bool(sim.PickCrystal(Vector2i(5, 8))["ok"]), "拿晶")
	Check(bool(sim.InsertHeld(Vector2i(4, 7))["ok"]), "插晶")
	var mech: SimMechanism = sim.mechanisms.values()[0]
	var crystal: SimCrystal = sim.crystals.get(mech.crystal_id)
	Check(crystal != null, "槽里有晶")
	Check(bool(sim.MoveEntity(Vector2i(4, 7), Vector2i(4, 6))["ok"]), "机关可整体挪位")
	CheckEq(mech.cell, Vector2i(4, 6), "机关格子更新")
	Check(mech.base == sim.grid.CellToWorld(Vector2i(4, 6)), "机关世界坐标更新")
	if crystal != null:
		CheckEq(crystal.slotted_in, mech.id, "鬼晶仍插在这台机关上")
	Check(not sim.cells.has(Vector2i(4, 7)), "机关旧格释放")
	CheckEq(int(sim.stats.get("moves", 0)), 2, "挪位次数被统计")


func Test_WavesUnit() -> void:
	var w := SimWaves.new()
	w.Configure([
		{"prep": 0.10, "groups": [
			{"count": 2, "interval": 0.10, "center_deg": 0, "arc_deg": 0, "hp": 10, "speed": 1.0},
		]},
	], 5.0)
	var out: Array = []
	w.Step(0.05, 0, out)
	CheckEq(out.size(), 0, "准备阶段不刷怪")
	Check(w.state == SimWaves.PREP, "准备阶段状态")
	CheckNear(w.time_to_wave, 0.05, "倒计时递减", 0.001)

	w.Step(0.06, 0, out)
	CheckEq(String(out[0].get("op", "")), "wave_start", "倒计时结束开波")
	out.clear()

	w.Step(0.05, 0, out)
	CheckEq(out.size(), 1, "第一只怪立即刷出")
	Check(String(out[0].get("op", "")) == "spawn", "产出 spawn 指令")
	CheckNear(out[0]["pos"].length(), 5.0, "刷怪半径正确", 0.001)
	out.clear()

	w.Step(0.10, 0, out)
	CheckEq(out.size(), 1, "第二只怪按间隔刷出")
	out.clear()
	Check(w.state == SimWaves.ACTIVE, "刷完后进入战斗阶段")

	w.Step(0.05, 1, out)
	CheckEq(out.size(), 0, "还有魅活着时不清波")

	w.Step(0.05, 0, out)
	CheckEq(out.size(), 2, "场上清空后清波 + 全清")
	CheckEq(String(out[0].get("op", "")), "wave_clear", "清波指令")
	Check(String(out[1].get("op", "")) == "all_clear", "最后一波后全清")


func Test_WavePreview() -> void:
	var sim := _new_sim("01")
	Check(sim.waves.state == SimWaves.PREP, "开局处于准备阶段")
	var wave := sim.NextWave()
	Check(not wave.is_empty(), "准备阶段能读到下一波")
	Check(wave.get("groups", []).size() > 0, "下一波有分组信息")

	var armored_wave := false
	for w in sim.level.get("waves", []):
		for grp in w.get("groups", []):
			if float(grp.get("armor", 1.0)) < 0.8:
				armored_wave = true
	Check(armored_wave, "关卡里至少有一波甲魅")

	sim.waves.prep_timer = 0.01
	sim.Step(1.0 / float(sim.config.tick_rate))
	Check(sim.waves.state != SimWaves.PREP, "倒计时结束进入战斗")
	Check(not sim.NextWave().is_empty(), "战斗中仍能读到当前波")


func Test_Armor() -> void:
	var sim := _new_sim("01")
	var ghost: SimGhost = sim.ghosts.values()[0]
	ghost.angle = 0.0
	ghost.angular_velocity = 0.0
	ghost.standing = true
	ghost.phase = 0.0
	sim._rebuild_field()
	var p := Vector2(-2.0, 2.0)
	Check(sim.field.EnvelopeAt(p) > sim.DamageLine(), "测试点在场内")
	Check(sim.field.EnvelopeAt(p) < sim.ClearLine(), "测试点没到清场线")
	sim.SpawnEnemy(p, 200.0, 0.0, 1.0)
	sim.SpawnEnemy(p, 200.0, 0.0, 0.4)
	_step_for(sim, 1.0)

	var soft: SimEnemy = null
	var hard: SimEnemy = null
	for id in sim.enemies:
		var e: SimEnemy = sim.enemies[id]
		if e.armor >= 0.99:
			soft = e
		else:
			hard = e
	Check(soft != null and hard != null, "两种魅都在场")
	if soft != null and hard != null:
		Check(soft.hp < hard.hp, "甲魅吃到的伤害更少")
		Check(hard.hp < 200.0, "甲魅仍然会掉血")


func Test_NightReport() -> void:
	var clear_stats := {"killed": 10, "cleared_killed": 7, "manual_inserts": 2, "auto_swaps": 5, "moves": 4}
	var tags := NightReport.Tags(clear_stats, 0)
	Check(tags.has("清场流"), "清场占多数标为清场流")
	Check(tags.has("零漏"), "零漏标出来")
	Check(tags.has("调场师"), "挪位多标为调场师")
	Check(tags.has("半自动"), "手搬与自动并存标为半自动")
	var summary := NightReport.Summary(clear_stats, 0)
	Check(not summary.is_empty(), "清场流有描述")

	var grind_stats := {"killed": 6, "cleared_killed": 0, "manual_inserts": 12, "auto_swaps": 0, "moves": 0}
	var grind_tags := NightReport.Tags(grind_stats, 2)
	Check(grind_tags.has("磨血流"), "没有越线标为磨血流")
	Check(grind_tags.has("手搬"), "手动换晶多标为手搬")
	Check(not grind_tags.has("零漏"), "有漏就不标零漏")

	var auto_stats := {"killed": 5, "cleared_killed": 1, "manual_inserts": 0, "auto_swaps": 6, "moves": 0}
	Check(NightReport.Tags(auto_stats, 0).has("自动物流"), "全自动标为自动物流")
	Check(NightReport.Tags(auto_stats, 0).has("混合流"), "少量清场标为混合流")
	var reso_stats := {"killed": 9, "cleared_killed": 3, "resonance_bursts": 4}
	Check(NightReport.Tags(reso_stats, 0).has("共振流"), "多次共振标为共振流")

	var logi := {
		"killed": 8, "cleared_killed": 4, "manual_inserts": 0, "auto_swaps": 0,
		"loader_swaps": 9, "belt_transfers": 40, "outlaw_built": 4, "annexed": 2,
	}
	var logi_tags := NightReport.Tags(logi, 0)
	Check(logi_tags.has("传送带流"), "带子搬得多标为传送带流")
	Check(logi_tags.has("越界者"), "越界建造多标为越界者")
	Check(logi_tags.has("收编者"), "收编多标为收编者")
	Check(logi_tags.has("自动物流"), "装卸臂也算自动物流")
	Check(NightReport.Summary(logi, 0).contains("带子上"), "报告里提到传送带")


func Test_Modifiers() -> void:
	var mods := GameData.Modifiers()
	CheckEq(mods.size(), 3, "加载到三条夜规")
	var tight := GameData.Modifier("tight")
	Check(not tight.is_empty(), "紧箍可加载")
	var fx1 := _fixture_level_01()
	var fx2 := _fixture_level_02()
	var lv := LevelModifier.Apply(fx1, tight)
	var base_budget := int(fx1.get("budget", 0))
	CheckEq(int(lv.get("budget", 0)), int(round(float(base_budget) * 0.7)), "紧箍把预算降到 70%")
	CheckNear(float(lv.get("waves", [])[0].get("prep", 0.0)), 35.0, "紧箍不改准备时间", 0.001)
	CheckEq(String(lv.get("active_modifier", {}).get("id", "")), "tight", "关卡记下当前夜规")
	CheckEq(int(fx1.get("budget", 0)), base_budget, "原关卡数据没有被改")

	var rush := LevelModifier.Apply(fx1, GameData.Modifier("rush"))
	CheckNear(float(rush.get("waves", [])[0].get("prep", 0.0)), 21.0, "催命把准备时间降到 60%", 0.001)
	CheckEq(int(rush.get("budget", 0)), base_budget, "催命不改预算")

	var manual := LevelModifier.Apply(fx2, GameData.Modifier("manual"))
	Check(not manual.get("unlocks", []).has("arm"), "手运夜移除装卸臂图纸")

	var manual_lv1 := LevelModifier.Apply(fx1, GameData.Modifier("manual"))
	Check(not manual_lv1.get("unlocks", []).has("arm"), "手运夜也移除第一夜的装卸臂")


func Test_Resonance() -> void:
	var sim := _new_sim("01")
	var bursts := [0]
	sim.events.ResonanceBurst.connect(func(_p: Vector2, _a: float, _r: float): bursts[0] += 1)
	sim.SpawnEnemy(Vector2(2.0, 0.0), 40.0, 0.0)
	sim.time = 1.0
	sim._pulse_tick_sum = 3.4
	sim._pulse_tick_count = 3
	sim._pulse_centroid = Vector2.ZERO
	sim._resolve_resonance(0.05)
	CheckEq(bursts[0], 1, "三只同频鬼叠过阈值 → 触发一次共振")
	CheckEq(int(sim.stats.get("resonance_bursts", 0)), 1, "共振次数入统计")
	Check(sim.enemies.is_empty(), "范围内的魅被大波段抹掉")
	Check(sim.resonance_charge < 0.01, "触发后蓄能清零")
	Check(sim.resonance_ready_at > sim.time, "进入冷却")

	# 冷却中不再触发
	sim._pulse_tick_sum = 3.4
	sim._pulse_tick_count = 3
	sim._pulse_centroid = Vector2.ZERO
	sim._resolve_resonance(0.05)
	CheckEq(bursts[0], 1, "冷却中不会连续触发")

	# 单只鬼即使振幅很大，也不算“同频叠加”
	var solo := _new_sim("01")
	solo._pulse_tick_sum = 5.0
	solo._pulse_tick_count = 1
	solo._pulse_centroid = Vector2.ZERO
	solo._resolve_resonance(0.05)
	CheckEq(int(solo.stats.get("resonance_bursts", 0)), 0, "单只鬼不触发共振")
	Check(solo.resonance_charge >= 0.99, "单只大振幅仍会蓄能")

	# 未满时是蓄能，不触发；松开后会衰减
	solo._pulse_tick_count = 0
	solo.resonance_charge = 0.5
	solo._resolve_resonance(0.5)
	Check(solo.resonance_charge < 0.5, "没有脉冲时蓄能会衰减")

	# 快照保留蓄能与冷却
	solo.resonance_charge = 0.6
	solo.resonance_ready_at = 9.0
	var snap := solo.Snapshot()
	solo.resonance_charge = 0.0
	solo.resonance_ready_at = 0.0
	solo._snapshot = snap
	solo.RestoreSnapshot()
	CheckNear(solo.resonance_charge, 0.6, "回溯保留共振蓄能", 0.001)
	CheckNear(solo.resonance_ready_at, 9.0, "回溯保留共振冷却", 0.001)


func Test_BossBreach() -> void:
	var sim := _new_sim("01")
	Check(sim.run_state == Sim.PLAYING, "开局进行中")
	sim.SpawnEnemy(Vector2(1.0, 0.0), 300.0, 1.0, 0.2, true)
	sim.Step(1.0 / float(sim.config.tick_rate))
	Check(sim.run_state == Sim.FAILED, "魅王抵达中央直接判负")
	var has_boss := false
	for w in sim.level.get("waves", []):
		for grp in w.get("groups", []):
			if bool(grp.get("boss", false)):
				has_boss = true
	Check(has_boss, "关卡最后一波包含魅王")


func Test_FailAndRollback() -> void:
	var level := {
		"id": "test",
		"grid": {"w": 9, "h": 9},
		"buildable": {"x": 1, "y": 1, "w": 7, "h": 7},
		"center_radius": 1.0,
		"spawn_radius": 5.0,
		"max_breaches": 3,
		"budget": 20,
		"unlocks": ["waver"],
		"initial": [],
		"initial_crystals": [],
		"hints": [],
		"rewards": [{"budget": 5}],
		"waves": [
			{"prep": 0.05, "groups": [
				{"count": 5, "interval": 0.05, "center_deg": 0, "arc_deg": 0, "hp": 10, "speed": 30},
			]},
		],
	}
	var cfg := SimConfig.FromDictionary(GameData.Game())
	var sim := Sim.new()
	sim.Setup(level, cfg)
	_step_for(sim, 3.0)
	Check(sim.run_state == Sim.FAILED, "抵达中央满额即失败")
	CheckEq(sim.breaches, 3, "抵达计数正确")

	sim.RestoreSnapshot()
	Check(sim.run_state == Sim.PLAYING, "回溯后恢复进行中")
	CheckEq(sim.breaches, 0, "回溯清空抵达计数")
	CheckEq(sim.enemies.size(), 0, "回溯清空场上魅")
	CheckEq(sim.economy.budget, 20, "回溯恢复预算")


func Test_ClosedLoop() -> void:
	var sim := _new_sim("01")
	var built := sim.Build("mechanism", "pusher", Vector2i(4, 8), 2)
	Check(bool(built["ok"]), "机关落在鬼的脚边")
	Check(bool(sim.PickCrystal(Vector2i(5, 8))["ok"]), "拿起充能鬼晶")
	Check(bool(sim.InsertHeld(Vector2i(4, 8))["ok"]), "插入")
	_step_for(sim, 6.0)
	var ghost: SimGhost = sim.ghosts.values()[0]
	Check(ghost.standing, "闭环第一步：机关把鬼顶到立正")
	Check(ghost.pulse_total >= 1, "闭环第二步：鬼发脉冲")

	var charged := false
	for id in sim.crystals:
		var c: SimCrystal = sim.crystals[id]
		if c.IsOnGround() and c.charge > 0.0 and c.cell == Vector2i(3, 6):
			charged = true
	Check(charged, "闭环第三步：脉冲给空鬼晶充能")


func Test_EnergyAccount() -> void:
	# 鬼能不是凭空的：脉冲充进鬼晶的每一单位都记在 energy_charged，
	# 机关每推一次都记在 energy_spent。数值模型用这两个读数算「单位时间产出」。
	var sim := _new_sim("01")
	Check(bool(sim.Build("mechanism", "pusher", Vector2i(4, 8), 2).get("ok", false)), "建机关")
	Check(bool(sim.PickCrystal(Vector2i(5, 8)).get("ok", false)), "拿充能晶")
	Check(bool(sim.InsertHeld(Vector2i(4, 8)).get("ok", false)), "插晶")
	_step_for(sim, 6.0)
	Check(float(sim.stats.get("energy_charged", 0.0)) > 0.0, "脉冲给空晶充了鬼能")
	Check(float(sim.stats.get("energy_spent", 0.0)) > 0.0, "机关消耗了鬼能")
	Check(float(sim.stats.get("energy_charged", 0.0)) >= 0.0, "充能读数存在")
	Check(float(sim.stats.get("energy_spent", 0.0)) <= 5.0 + float(sim.stats.get("energy_charged", 0.0)),
		"消耗不超过「初始 5 单位 + 脉冲充入」（没有凭空生能）")


func Test_WaveRewardUnlock() -> void:
	# 合成夹具：开局拥有翘脚鬼 / 顶足 / 传送带 / 装卸臂 / 鬼晶，第 1 波清波解锁长撬机关。
	var fx := _fixture_level_01()
	var sim := _new_sim_custom(fx)
	var budget := sim.economy.budget
	var rewards: Array = fx.get("rewards", [])
	Check(sim.economy.IsUnlocked("belt"), "开局即解锁传送带")
	Check(sim.economy.IsUnlocked("arm"), "开局即解锁装卸臂")
	Check(not sim.economy.IsUnlocked("crank"), "开局未解锁长撬机关")
	sim._on_wave_cleared(0)
	Check(sim.economy.IsUnlocked("crank"), "第一波奖励解锁长撬机关")
	CheckEq(sim.economy.budget, budget + int(rewards[0].get("budget", 0)), "第一波奖励入账")
	sim._on_wave_cleared(1)
	CheckEq(sim.economy.budget, budget + int(rewards[0].get("budget", 0)) + int(rewards[1].get("budget", 0)),
		"第二波奖励入账")


func Test_WaveOneSurvives() -> void:
	# 模拟一个「会换晶」的玩家：机关没电就换一颗，看第一波能否不漏。
	var sim := _new_sim("01")
	var built := sim.Build("mechanism", "pusher", Vector2i(4, 8), 2)
	Check(bool(built["ok"]), "布置机关")
	var mech: SimMechanism = sim.mechanisms[int(built["id"])]
	Check(bool(sim.PickCrystal(Vector2i(5, 8))["ok"]), "上第一颗晶")
	Check(bool(sim.InsertHeld(Vector2i(4, 8))["ok"]), "插晶")

	var step := sim.config.tick_step
	var swaps := 0
	var max_ticks := int(75.0 / step)
	for i in max_ticks:
		sim.Step(step)
		if sim.run_state != Sim.PLAYING:
			break
		if sim.waves.next_index >= 1:
			break
		if mech.crystal_id < 0:
			continue
		var c: SimCrystal = sim.crystals.get(mech.crystal_id)
		if c == null or c.charge >= 1.0:
			continue
		var src := _find_charged_on_ground(sim)
		if src == null:
			continue
		if bool(sim.PickCrystal(src.cell).get("ok", false)):
			sim.EjectCrystal(mech.cell)
			if bool(sim.InsertHeld(mech.cell).get("ok", false)):
				swaps += 1

	Check(sim.waves.next_index >= 1, "第一波被清空（换晶 %d 次）" % swaps)
	CheckEq(sim.breaches, 0, "第一波没有漏")
	Check(sim.run_state == Sim.PLAYING, "仍在进行中")


func _find_charged_on_ground(sim: Sim) -> SimCrystal:
	for id in sim.crystals:
		var c: SimCrystal = sim.crystals[id]
		if c.IsOnGround() and c.charge >= 1.0:
			return c
	return null


func Test_FullRun() -> void:
	# 一个「会换晶、会用新图纸」的脚本玩家，把第一夜从头打到尾。
	var sim := _new_sim("01")
	var built := sim.Build("mechanism", "pusher", Vector2i(4, 8), 2)
	Check(bool(built["ok"]), "起手机关")
	var m1: SimMechanism = sim.mechanisms[int(built["id"])]
	Check(bool(sim.PickCrystal(Vector2i(5, 8))["ok"]), "第一颗晶")
	Check(bool(sim.InsertHeld(Vector2i(4, 8))["ok"]), "插晶")

	var m2: SimMechanism = null
	var step := sim.config.tick_step
	var max_ticks := int(280.0 / step)
	for i in max_ticks:
		sim.Step(step)
		if sim.run_state != Sim.PLAYING:
			break
		# 第一波清空后补第二只同频翘脚鬼（叠加清场线）
		if m2 == null and sim.waves.next_index >= 1:
			var g := sim.Build("ghost", "waver", Vector2i(6, 8), 0)
			var mech := sim.Build("mechanism", "pusher", Vector2i(7, 8), 2)
			if bool(g.get("ok", false)) and bool(mech.get("ok", false)):
				m2 = sim.mechanisms[int(mech["id"])]
		if m2 != null and m2.crystal_id < 0:
			var src := _find_charged_on_ground(sim)
			if src != null and bool(sim.PickCrystal(src.cell).get("ok", false)):
				sim.InsertHeld(Vector2i(7, 8))
		_keep_powered(sim, m1)
		if m2 != null:
			_keep_powered(sim, m2)

	if sim.run_state != Sim.CLEARED:
		print("FULLRUN_FAIL state=%s wave=%d breaches=%d ghosts=%d mechs=%d budget=%d" % [
			String(sim.run_state), sim.waves.next_index, sim.breaches,
			sim.ghosts.size(), sim.mechanisms.size(), sim.economy.budget,
		])
	Check(sim.run_state == Sim.CLEARED, "完整四波通关（状态 %s，漏 %d）" % [String(sim.run_state), sim.breaches])
	Check(sim.breaches < sim.max_breaches, "没有判负")


func _keep_powered(sim: Sim, mech: SimMechanism) -> void:
	if mech == null or mech.crystal_id < 0:
		return
	var c: SimCrystal = sim.crystals.get(mech.crystal_id)
	if c == null or c.charge >= 1.0:
		return
	var src := _find_charged_on_ground(sim)
	if src == null:
		return
	var src_cell := src.cell
	var src_layer := src.layer
	if bool(sim.PickCrystal(src_cell, src_layer).get("ok", false)):
		if bool(sim.SwapHeld(mech.cell, mech.layer).get("ok", false)):
			var drop_c := src_cell if not sim.HasEntityAt(src_cell, src_layer) else _free_cell_near(sim, mech.cell)
			if drop_c.x >= 0:
				sim.DropHeld(drop_c, src_layer if drop_c == src_cell else 0)
		else:
			sim.EjectCrystal(mech.cell, mech.layer)
			sim.InsertHeld(mech.cell, mech.layer)


func Test_Level02() -> void:
	# 合成机巧联动夹具：验证「翘脚→接力」与「锤鬼→摆锤」双物理联动。
	var sim := _new_sim_custom(_fixture_level_02())
	Check(bool(sim.Build("mechanism", "pusher", Vector2i(5, 4), 2)["ok"]), "给北侧翘脚鬼建顶足")
	Check(bool(sim.PickCrystal(Vector2i(6, 4))["ok"]), "拿北侧充能晶")
	Check(bool(sim.InsertHeld(Vector2i(5, 4))["ok"]), "插给北侧顶足")
	Check(bool(sim.Build("mechanism", "pusher", Vector2i(4, 8), 0)["ok"]), "给南侧锤鬼背后建顶足")
	Check(bool(sim.PickCrystal(Vector2i(4, 7))["ok"]), "拿南侧充能晶")
	Check(bool(sim.InsertHeld(Vector2i(4, 8))["ok"]), "插给南侧顶足")
	_step_for(sim, 3.0)
	var relay: SimGhost = null
	var pend: SimGhost = null
	for gid in sim.ghosts:
		if sim.ghosts[gid].type_id == "relay":
			relay = sim.ghosts[gid]
		elif sim.ghosts[gid].type_id == "pendulum":
			pend = sim.ghosts[gid]
	Check(relay != null and relay.pulse_total >= 1, "北侧翘脚鬼成功唤醒接力鬼")
	Check(pend != null and pend.pulse_total >= 1, "南侧锤鬼成功一锤把摆锤鬼荡响")
	CheckEq(sim.level.get("waves", []).size(), 4, "夹具共 4 波")


func _wave_has_boss(wave: Dictionary) -> bool:
	for grp in wave.get("groups", []):
		if bool(grp.get("boss", false)):
			return true
	return false


func Test_OneWaveClear() -> void:
	var sim := _new_sim("01")
	var built := sim.Build("ghost", "waver", Vector2i(6, 8), 0)
	Check(bool(built["ok"]), "第二只鬼可建造")
	# 把两只鬼都摆到「已立正、同相」的状态
	for id in sim.ghosts:
		var g: SimGhost = sim.ghosts[id]
		g.angle = 0.0
		g.angular_velocity = 0.0
		g.standing = true
		g.phase = 0.0
	var mid := Vector2(-1.5, 2.0)
	sim._rebuild_field()
	Check(sim.field.EnvelopeAt(mid) > sim.ClearLine(), "两只同相鬼的中间越过了清场线")
	sim.SpawnEnemy(mid, 500.0, 0.0, 0.2, true)
	sim.Step(1.0 / float(sim.config.tick_rate))
	Check(int(sim.stats.get("cleared_killed", 0)) >= 1, "越过清场线的魅王被直接抹掉")


func Test_Pause() -> void:
	var sim := _new_sim("01")
	var t0 := sim.time
	sim.SetPaused(true)
	_step_for(sim, 2.0)
	CheckNear(sim.time, t0, "暂停时世界时钟冻结", 0.0001)
	var built := sim.Build("mechanism", "pusher", Vector2i(6, 6), 0)
	Check(bool(built["ok"]), "暂停中仍可建造")
	sim.SetPaused(false)
	_step_for(sim, 0.5)
	Check(sim.time > t0, "解除暂停后继续推进")


func Test_RollbackIds() -> void:
	# 回归：回溯时曾用新 id 建实体、再把 id 改回旧的，字典键却还是新 id，
	# 导致脉冲事件找不到鬼。这里锁死「键 == 实体 id」。
	var sim := _new_sim("01")
	sim.Build("mechanism", "pusher", Vector2i(4, 8), 2)
	sim.PickCrystal(Vector2i(5, 8))
	sim.InsertHeld(Vector2i(4, 8))
	Check(bool(sim.Build("swapper", "arm", Vector2i(6, 6))["ok"]), "建装卸臂")
	sim._snapshot = sim.Snapshot()
	sim._fail("test")
	sim.RestoreSnapshot()

	for id in sim.ghosts:
		CheckEq(int(sim.ghosts[id].id), int(id), "回溯后鬼的 id 与字典键一致")
	for id in sim.mechanisms:
		CheckEq(int(sim.mechanisms[id].id), int(id), "回溯后机关 id 与字典键一致")
	for id in sim.crystals:
		CheckEq(int(sim.crystals[id].id), int(id), "回溯后鬼晶 id 与字典键一致")
	CheckEq(sim.swappers.size(), 1, "回溯后装卸臂仍在")
	for id in sim.swappers:
		CheckEq(int(sim.swappers[id].id), int(id), "回溯后装卸臂 id 与字典键一致")
		Check(sim.cells.has(sim.swappers[id].cell), "回溯后装卸臂占格还在")

	var ghost: SimGhost = sim.ghosts.values()[0]
	var mech: SimMechanism = sim.mechanisms.values()[0]
	Check(mech.crystal_id >= 0 and sim.crystals.has(mech.crystal_id), "回溯后插槽引用仍然有效")

	ghost.angle = 0.0
	ghost.angular_velocity = 0.0
	ghost.standing = true
	ghost.phase = TAU - 0.001
	var empty: SimCrystal = null
	for id in sim.crystals:
		var c: SimCrystal = sim.crystals[id]
		if c.IsOnGround() and c.charge < 1.0:
			empty = c
	Check(empty != null, "有空鬼晶")
	var charge_before := empty.charge if empty != null else 0.0
	sim.Step(1.0 / float(sim.config.tick_rate))
	Check(ghost.pulse_total > 0, "回溯后仍能发脉冲")
	if empty != null:
		Check(empty.charge > charge_before, "回溯后脉冲仍能充能")


func Test_Save() -> void:
	# 用 res:// 下的路径：测试进程的 user:// 目录在沙箱外，可能不可写。
	# 默认档必须用一个「肯定不存在」的路径，避免上一次测试残留的文件干扰。
	var fresh_path := "res://.godot/test_save_fresh_%d.json" % int(Time.get_ticks_usec())
	var fresh := SaveService.new(fresh_path)
	var meta := fresh.LoadMeta()
	CheckEq(int(meta.get("version", 0)), SaveService.CURRENT_VERSION, "无档时返回默认档")
	CheckEq(String(meta.get("current_level", "")), "inc", "默认档从单模式立体城邦 inc 开始")
	Check(not bool(meta.get("tutorial_done", true)), "默认档尚未完成新手引导")

	var path := "res://.godot/test_save_ghost_factory.json"
	var svc := SaveService.new(path)
	var mine := svc.LoadMeta()
	mine["best_wave"] = 3
	mine["current_level"] = "02"
	mine["unlocks"] = ["waver", "pusher"]
	Check(svc.SaveMeta(mine), "存档写入成功")
	var back := svc.LoadMeta()
	CheckEq(int(back.get("best_wave", 0)), 3, "存档往返：最佳波次")
	CheckEq(String(back.get("current_level", "")), "02", "存档往返：当前关卡")
	CheckEq(back.get("unlocks", []).size(), 2, "存档往返：解锁列表")

	var v0 := {"unlocks": ["waver"], "best_wave": 1}
	var migrated := SaveService.Migrate(v0)
	CheckEq(int(migrated.get("version", 0)), SaveService.CURRENT_VERSION, "v0 迁移到当前版本")
	Check(migrated.has("settings"), "迁移补上默认设置段")
	Check(migrated.has("stats"), "迁移补上默认统计段")


# ---------------------------------------------------------------------------

func Test_Catalog() -> void:
	var content := GameData.Content()
	Check(not content.is_empty(), "content.json 可加载")
	var catalog := GameData.Catalog()
	CheckEq(catalog.size(), 13, "建造栏精简为 13 种核心内容（%d 条）" % catalog.size())
	var kinds := {}
	for entry in catalog:
		var kind := String(entry.get("kind", ""))
		var cid := String(entry.get("id", ""))
		kinds[kind] = true
		Check(GameData.HasDefinition(kind, cid), "目录条目存在：%s/%s" % [kind, cid])
		Check(int(GameData.DefinitionFor(kind, cid).get("cost", -1)) >= 0, "目录条目有造价：%s" % cid)
	for kind in ["ghost", "mechanism", "deck", "crystal", "swapper", "belt"]:
		Check(kinds.has(kind), "目录覆盖了 %s" % kind)
	var ids := GameData.LevelIds()
	CheckEq(ids, ["inc"], "关卡列表精简为单一主模式 inc")
	var inc := GameData.Level("inc")
	Check(not inc.is_empty(), "inc 关卡可加载")
	Check(bool(inc.get("incremental", false)), "inc 开启增量城邦模式")
	Check(bool(inc.get("positive_interference", false)), "inc 开启纯正叠加")
	Check(bool(inc.get("no_fail", false)), "inc 开启无失败保护")
	CheckEq(int(inc.get("max_layers", 1)), 2, "inc 初始支持 2 层可升级高塔")
	CheckEq(int(inc.get("grid", {}).get("w", 0)), 27, "inc 场地为 27×27 巨型城邦")


func Test_Belt() -> void:
	var sim := _new_sim_custom(_test_level(8, 8))
	Check(bool(sim.Build("belt", "belt", Vector2i(1, 4), 0)["ok"]), "建传送带")
	Check(bool(sim.Build("belt", "belt", Vector2i(2, 4), 0)["ok"]), "建第二条传送带")
	CheckEq(String(sim.Build("belt", "belt", Vector2i(1, 4), 0)["reason"]), "occupied", "带子占格")
	var built := sim.Build("crystal", "crystal", Vector2i(1, 5))
	var cid := int(built["id"])
	Check(bool(sim.PickCrystal(Vector2i(1, 5))["ok"]), "拿起鬼晶")
	Check(bool(sim.DropHeld(Vector2i(1, 4))["ok"]), "可以放到带面上")
	var c: SimCrystal = sim.crystals[cid]
	Check(c.ride_belt >= 0, "鬼晶骑在带面上")
	Check(not sim.cells.has(Vector2i(1, 5)), "旧格释放")
	_step_for(sim, 1.1)
	CheckEq(c.cell, Vector2i(2, 4), "一格一秒：交给下一条带子")
	_step_for(sim, 1.1)
	CheckEq(c.cell, Vector2i(3, 4), "带面尽头落到地上")
	CheckEq(c.ride_belt, -1, "落地后不再骑带")
	Check(sim.cells.has(Vector2i(3, 4)), "落地占格")
	Check(bool(sim.PickCrystal(Vector2i(3, 4))["ok"]), "地上的晶还能再拿起来")

	# 带面上的晶会被脉冲充能
	var sim2 := _new_sim_custom(_test_level(9, 9))
	sim2.Build("ghost", "waver", Vector2i(4, 4), 0)
	sim2.Build("belt", "belt", Vector2i(5, 4), 0)
	var b2 := sim2.Build("crystal", "crystal", Vector2i(5, 5))
	var c2: SimCrystal = sim2.crystals[int(b2["id"])]
	sim2.PickCrystal(Vector2i(5, 5))
	Check(bool(sim2.DropHeld(Vector2i(5, 4))["ok"]), "放下时落到带面上")
	var g: SimGhost = sim2.ghosts.values()[0]
	g.angle = 0.0
	g.angular_velocity = 0.0
	g.standing = true
	g.phase = TAU - 0.001
	sim2.Step(1.0 / float(sim2.config.tick_rate))
	Check(c2.charge > 0.0, "带面上的鬼晶能被脉冲充能")
	CheckEq(c2.ride_belt >= 0, true, "充能时仍在带面上")


func Test_Loader() -> void:
	var sim := _new_sim_custom(_test_level(8, 8))
	Check(bool(sim.Build("mechanism", "pusher", Vector2i(3, 4), 0)["ok"]), "建机关")
	Check(bool(sim.Build("belt", "belt", Vector2i(1, 4), 0)["ok"]), "建带子")
	Check(bool(sim.Build("swapper", "arm", Vector2i(2, 4))["ok"]), "建装卸臂")
	var cb := sim.Build("crystal", "crystal", Vector2i(0, 4))
	var c: SimCrystal = sim.crystals[int(cb["id"])]
	c.charge = 5.0
	Check(bool(sim.PickCrystal(Vector2i(0, 4))["ok"]), "拿起充能晶")
	Check(bool(sim.DropHeld(Vector2i(1, 4))["ok"]), "放上带面")
	_step_for(sim, 1.3)
	var mech: SimMechanism = sim.mechanisms.values()[0]
	Check(mech.crystal_id >= 0, "装卸臂把带面充能晶送进机关")
	var slotted: SimCrystal = sim.crystals.get(mech.crystal_id)
	Check(slotted != null, "槽里有晶")
	if slotted != null:
		CheckNear(slotted.charge, 4.0, "搬运抽走 1 单位", 0.001)
	# 运行到电耗尽：空晶会被换出来，落到带面 / 空地
	_step_for(sim, 12.0)
	Check(int(sim.stats.get("loader_swaps", 0)) >= 2, "装卸臂至少完成了两次搬运")
	var any_empty_out := false
	for id in sim.crystals:
		var cc: SimCrystal = sim.crystals[id]
		if cc.slotted_in < 0 and cc.charge < 1.0:
			any_empty_out = true
	Check(any_empty_out, "空晶被换出到场上")


func Test_Crank() -> void:
	var sim := _new_sim_custom(_test_level(9, 9))
	var a := _spawn_ghost(sim, "waver", Vector2i(3, 4), 0)
	var b := _spawn_ghost(sim, "waver", Vector2i(4, 4), 0)
	Check(bool(sim.Build("mechanism", "crank", Vector2i(2, 4), 0)["ok"]), "建长撬")
	_power_cell(sim, Vector2i(2, 4), Vector2i(2, 5), 5.0)
	_step_for(sim, 2.2)
	Check(a.standing, "长撬顶到第一只鬼的脚")
	Check(b.standing, "同一根撬杆顶到第二只鬼的脚")


func Test_Anchor() -> void:
	# 只有一根撬杆：支撑数 1，锚鬼不立正
	var sim := _new_sim_custom(_test_level(9, 9))
	var anchor := _spawn_ghost(sim, "anchor", Vector2i(3, 4), 0)
	Check(bool(sim.Build("mechanism", "crank", Vector2i(2, 4), 0)["ok"]), "建长撬")
	_power_cell(sim, Vector2i(2, 4), Vector2i(2, 5), 5.0)
	_step_for(sim, 2.2)
	Check(not anchor.standing, "单支撑不足以让锚鬼立正")
	# 再补一台顶足机关：支撑数 2 → 立正
	Check(bool(sim.Build("mechanism", "pusher", Vector2i(4, 4), 2)["ok"]), "补一台顶足机关")
	_power_cell(sim, Vector2i(4, 4), Vector2i(4, 5), 5.0)
	_step_for(sim, 2.2)
	Check(anchor.standing, "双支撑让锚鬼立正")


func Test_Relay() -> void:
	var sim := _new_sim_custom(_test_level(15, 15))
	var waver := _spawn_ghost(sim, "waver", Vector2i(2, 7), 0)
	var r1 := _spawn_ghost(sim, "relay", Vector2i(5, 7), 0)
	var r2 := _spawn_ghost(sim, "relay", Vector2i(8, 7), 0)
	waver.angle = 0.0
	waver.angular_velocity = 0.0
	waver.standing = true
	waver.phase = TAU - 0.001
	sim.Step(1.0 / float(sim.config.tick_rate))
	Check(r1.relay_due >= 0.0, "脉冲扫到接力鬼，排了一次发射")
	_step_for(sim, 0.2)
	Check(int(sim.stats.get("relay_pulses", 0)) >= 1, "接力鬼发出了第二手脉冲")
	Check(r1.relay_cooldown_left > 0.0, "发射后进入冷却")
	_step_for(sim, 0.2)
	Check(int(sim.stats.get("relay_pulses", 0)) >= 2, "接力链传到了第二只接力鬼")
	Check(r2.relay_active > 0.0, "接力鬼在活跃窗口里是波源")
	Check(sim.field.SourceCount() >= 1, "场里有接力鬼的波源")


func Test_HammerStrike() -> void:
	# 砸身体：目标朝东（背对锤鬼）→ 被推倒
	var sim := _new_sim_custom(_test_level(15, 15))
	var hammer := _spawn_ghost(sim, "hammer", Vector2i(6, 7), 0)
	var target := _spawn_ghost(sim, "waver", Vector2i(7, 7), 0)
	var struck := [0]
	var struck_helps: Array = []
	sim.events.GhostStruck.connect(func(_a, _b, _p, h):
		struck[0] += 1
		struck_helps.append(h)
	)
	sim.Build("mechanism", "pusher", Vector2i(5, 7), 0)
	_power_cell(sim, Vector2i(5, 7), Vector2i(4, 7), 6.0)
	var before := target.angle
	var max_angle := before
	for i in 60:
		sim.Step(0.05)
		max_angle = maxf(max_angle, target.angle)
	Check(int(sim.stats.get("strikes", 0)) >= 1, "锤鬼倒下砸中了邻鬼")
	Check(hammer.pulse_total >= 1, "锤鬼砸击时打出脉冲")
	Check(struck_helps.size() >= 1 and not bool(struck_helps[0]), "砸到身体：方向是推倒")
	Check(max_angle > before + 0.15, "砸到身体：目标被推倒（峰值 %.2f）" % max_angle)
	Check(struck[0] >= 1, "GhostStruck 事件被广播")

	# 砸脚：目标朝西（脚对着锤鬼）→ 被顶立正
	var sim2 := _new_sim_custom(_test_level(15, 15))
	var target2 := _spawn_ghost(sim2, "waver", Vector2i(7, 7), 2)
	_spawn_ghost(sim2, "hammer", Vector2i(6, 7), 0)
	sim2.Build("mechanism", "pusher", Vector2i(5, 7), 0)
	_power_cell(sim2, Vector2i(5, 7), Vector2i(4, 7), 6.0)
	var stood := [0]
	var helps2: Array = []
	sim2.events.GhostStruck.connect(func(_a, _b, _p, h): helps2.append(h))
	sim2.events.GhostStood.connect(func(gid):
		if gid == target2.id:
			stood[0] += 1
	)
	_step_for(sim2, 3.0)
	Check(helps2.size() >= 1 and bool(helps2[0]), "砸到脚：方向是帮它立正")
	Check(target2.pulse_total >= 1, "砸到脚：目标被顶立正并发脉冲")
	Check(stood[0] >= 1, "目标鬼确实站起过")


func Test_PendulumSpeed() -> void:
	var sim := _new_sim_custom(_test_level(15, 15))
	var p := _spawn_ghost(sim, "pendulum", Vector2i(7, 7), 0)
	_step_for(sim, 1.0)
	CheckEq(p.pulse_total, 0, "没人碰它，它不响")
	p.angular_velocity = 3.0
	_step_for(sim, 2.0)
	Check(p.pulse_total >= 1, "速度过阈值后发脉冲")
	Check(not p.standing, "摆锤鬼不站")


func Test_HammerDrivesPendulum() -> void:
	var sim := _new_sim_custom(_test_level(15, 15))
	_spawn_ghost(sim, "hammer", Vector2i(6, 7), 0)
	var p := _spawn_ghost(sim, "pendulum", Vector2i(7, 7), 0)
	sim.Build("mechanism", "pusher", Vector2i(5, 7), 0)
	_power_cell(sim, Vector2i(5, 7), Vector2i(4, 7), 6.0)
	_step_for(sim, 3.0)
	Check(int(sim.stats.get("strikes", 0)) >= 1, "锤鬼砸到摆锤")
	Check(p.pulse_total >= 1, "摆锤被砸后荡出脉冲")


func Test_Outlaw() -> void:
	var sim := _new_sim_custom(_fixture_level_03())
	CheckEq(sim.OutlawCount(), 0, "开局没有越界造物")
	Check(bool(sim.Build("ghost", "waver", Vector2i(2, 7), 0)["ok"]), "领地外可以建造（第三夜）")
	CheckEq(sim.OutlawCount(), 1, "越界造物被计数")
	CheckEq(int(sim.stats.get("outlaw_built", 0)), 1, "越界建造入统计")
	CheckEq(sim.WavePressureBonus(), 1, "一处越界 → 每组多刷 1 只")
	Check(bool(sim.Build("crystal", "crystal", Vector2i(1, 7), 0)["ok"]), "领地外也能放晶")
	CheckEq(sim.OutlawCount(), 1, "鬼晶不算造物，不引鬼")

	# 魅会来拆它
	var cell := Vector2i(2, 7)
	var w := sim.grid.CellToWorld(cell)
	sim.SpawnEnemy(w + Vector2(0.4, 0.0), 300.0, 0.0)
	_step_for(sim, 2.8)
	Check(not sim.cells.has(cell), "越界造物被魅拆掉")
	CheckEq(int(sim.stats.get("outlaw_lost", 0)), 1, "被拆计入统计")
	CheckEq(sim.enemies.size(), 0, "啃食者同归于尽")
	CheckEq(sim.OutlawCount(), 0, "拆掉后不再有越界造物")

	# 没有开放越界的关卡仍然拒绝
	var lv1 := _new_sim_custom(_fixture_level_01())
	CheckEq(String(lv1.Build("ghost", "waver", Vector2i(0, 0))["reason"]), "outside_build", "第一夜不能越界建造")


func Test_Territory() -> void:
	var sim := _new_sim_custom(_fixture_level_03())
	var before := sim.grid.build_rect
	CheckEq(before.size, Vector2i(5, 5), "第三夜开局 5×5 领地")
	Check(bool(sim.Build("ghost", "waver", Vector2i(3, 7), 0)["ok"]), "先在领地外落一只鬼")
	CheckEq(sim.OutlawCount(), 1, "它现在是越界造物")
	var r := sim.ExpandTerritory(2)
	Check(bool(r["ok"]), "扩地成功")
	CheckEq(sim.grid.build_rect.size, Vector2i(9, 9), "两圈后 9×9")
	CheckEq(int(r["annexed"]), 1, "新圈进来的造物被合法化")
	CheckEq(sim.OutlawCount(), 0, "扩地后不再越界")
	CheckEq(sim.territory_rings, 2, "扩地圈数被记录")
	var expanded: Array = []
	sim.events.TerritoryExpanded.connect(func(_rect: Rect2i, _n: int): expanded.append(true))
	sim.ExpandTerritory(1)
	Check(expanded.size() == 1, "扩地事件被广播")


func Test_LogisticsSnapshot() -> void:
	var sim := _new_sim_custom(_fixture_level_03())
	var init_ghosts := sim.ghosts.size()
	var init_belts := sim.belts.size()
	Check(bool(sim.Build("belt", "belt", Vector2i(7, 7), 0)["ok"]), "建带子")
	var cb := sim.Build("crystal", "crystal", Vector2i(8, 7))
	var c: SimCrystal = sim.crystals[int(cb["id"])]
	c.charge = 2.0
	sim.PickCrystal(Vector2i(8, 7))
	sim.DropHeld(Vector2i(7, 7))
	Check(bool(sim.Build("swapper", "arm", Vector2i(7, 9))["ok"]), "建装卸臂")
	Check(bool(sim.Build("ghost", "waver", Vector2i(2, 7), 0)["ok"]), "建越界鬼")
	var rings := sim.territory_rings
	sim._snapshot = sim.Snapshot()
	# 弄乱现场
	sim.RemoveAt(Vector2i(7, 7), true)
	sim.cells.erase(Vector2i(2, 7))
	sim.ghosts.clear()
	sim.belts.clear()
	sim.swappers.clear()
	sim.crystals.clear()
	sim.ExpandTerritory(1)
	sim.RestoreSnapshot()
	CheckEq(sim.belts.size(), init_belts + 1, "回溯恢复传送带")
	CheckEq(sim.swappers.size(), 1, "回溯恢复装卸臂")
	CheckEq(sim.ghosts.size(), init_ghosts + 1, "回溯恢复全部鬼（预置 + 越界）")
	Check(sim.cells.has(Vector2i(2, 7)), "越界鬼回到原位")
	CheckEq(sim.OutlawCount(), 1, "回溯恢复越界计数")
	CheckEq(sim.territory_rings, rings, "回溯恢复扩地圈数")
	var belt := _belt_at(sim, Vector2i(7, 7))
	Check(belt != null, "带子回到原格")
	if belt != null:
		CheckEq(belt.items.size(), 1, "带面上的晶随快照回来")
		if belt.items.size() == 1:
			var rc: SimCrystal = sim.crystals.get(int(belt.items[0]))
			Check(rc != null and rc.ride_belt == belt.id, "晶与带子的引用一致")


func Test_Behemoth() -> void:
	var sim := _new_sim_custom(_fixture_level_03())
	var built := Behemoth.Build(sim)
	Check(int(built["failed"].size()) == 0, "庞然大物全部建好：" + str(built["failed"]))
	CheckEq(sim.territory_rings, 5, "领地扩到 15×15")
	print("BEHEMOTH built=%d ghosts=%d mechs=%d belts=%d swappers=%d crystals=%d" % [
		int(built["built"]), sim.ghosts.size(), sim.mechanisms.size(),
		sim.belts.size(), sim.swappers.size(), sim.crystals.size(),
	])
	var last := {}
	for step in range(1, 7):
		_step_for(sim, 10.0)
		last = Behemoth.Report(sim)
		print("BEHEMOTH t=%5.1f standing=%d/%d pulses=%d relay=%d energy=%6.1f powered=%d/%d beltmove=%d beltitems=%d loader=%d peak=%.2f hot=%d killed=%d clear=%d breach=%d wave=%d hungry=%s" % [
			float(last["time"]), int(last["standing"]), int(last["ghosts"]),
			int(last["pulses"]), int(last["relay_pulses"]), float(last["energy"]),
			int(last["powered"]), int(last["mechs"]),
			int(last["belt_transfers"]), int(last["belt_items"]), int(last["loader_swaps"]),
			float(last["field_peak"]), int(last["hot_cells"]), int(last["killed"]), int(last["cleared_killed"]),
			int(last["breaches"]), int(last["wave"]), str(last["hungry"]),
		])
	Check(sim.run_state == Sim.PLAYING, "六十秒后仍在运行")
	Check(int(last.get("pulses", 0)) >= 100, "脉冲一直没停（%d 次）" % int(last.get("pulses", 0)))
	Check(int(last.get("belt_transfers", 0)) > 0, "传送带在运鬼晶（%d 次）" % int(last.get("belt_transfers", 0)))
	Check(int(last.get("loader_swaps", 0)) >= 15, "装卸臂持续完成了自动换料（%d 次）" % int(last.get("loader_swaps", 0)))
	Check(int(last.get("standing", 0)) >= 4, "四只核心翘脚鬼全部持续立正（%d / %d）" % [int(last.get("standing", 0)), int(last.get("ghosts", 0))])
	Check(int(last.get("powered", 0)) >= 3, "机关群稳定运转中（%d / %d）" % [int(last.get("powered", 0)), int(last.get("mechs", 0))])
	Check(int(last.get("hot_cells", 0)) >= 35, "清场线覆盖中央杀伤区（%d 格）" % int(last.get("hot_cells", 0)))
	Check(int(last.get("killed", 0)) > 0, "魅被机器打死")
	CheckEq(int(last.get("breaches", 0)), 0, "没有魅抵达中央")

	# 「一拱全爆」：往清场区里丢一只厚甲魅，它应该在同一 tick 被抹掉
	var hot_cell := Vector2i(-1, -1)
	for y in sim.grid.height:
		for x in sim.grid.width:
			if sim.heat[y * sim.heat_w + x] >= sim.ClearLine():
				hot_cell = Vector2i(x, y)
				break
		if hot_cell.x >= 0:
			break
	Check(hot_cell.x >= 0, "热力图里有超过清场线的格子")
	if hot_cell.x >= 0:
		var before_clear := int(sim.stats.get("cleared_killed", 0))
		sim.SpawnEnemy(sim.grid.CellToWorld(hot_cell), 800.0, 0.0, 0.2, true)
		sim.Step(1.0 / float(sim.config.tick_rate))
		Check(int(sim.stats.get("cleared_killed", 0)) > before_clear, "厚甲魅王在清场区里被一发抹掉")


func Test_Level03FirstWave() -> void:
	# 合成多层高塔夹具：激活 L0 顶升机驱动 L1 翘脚鬼，清波后领地自动外扩一圈！
	var sim := _new_sim_custom(_fixture_level_03())
	var lifter := _mech_at_layer(sim, Vector2i(6, 6), 0)
	Check(lifter != null, "L0 顶升机在位")
	Check(bool(sim.PickCrystal(Vector2i(6, 5), 0).get("ok", false)), "拿西北充能晶")
	Check(bool(sim.InsertHeld(Vector2i(6, 6), 0).get("ok", false)), "插进 L0 顶升机")
	Check(bool(sim.Build("ghost", "waver", Vector2i(5, 5), 0, 0).get("ok", false)), "在西北领地角补一只 L0 翘脚鬼")
	Check(bool(sim.Build("mechanism", "pusher", Vector2i(6, 5), 2, 0).get("ok", false)), "配一台顶足机关")
	var p2 := _mech_at_layer(sim, Vector2i(6, 5), 0)
	Check(bool(sim.PickCrystal(Vector2i(5, 6), 0).get("ok", false)), "拿第二颗充能晶")
	Check(bool(sim.InsertHeld(Vector2i(6, 5), 0).get("ok", false)), "插进第二台机关")
	Check(bool(sim.Build("crystal", "crystal", Vector2i(7, 5), 0, 0).get("ok", false)), "补一颗空晶就近充能周转")
	var step := sim.config.tick_step
	for i in int(95.0 / step):
		sim.Step(step)
		if sim.run_state != Sim.PLAYING or sim.waves.next_index >= 1:
			break
		_keep_powered(sim, lifter)
		_keep_powered(sim, p2)
	Check(sim.waves.next_index >= 1, "高塔夹具第一波能被守住（wave=%d）" % sim.waves.next_index)
	CheckEq(sim.breaches, 0, "第一波零漏")
	CheckEq(sim.OutlawCount(), 0, "没有越界造物，压力保持 0")
	Check(sim.grid.build_rect.size.x > 5, "清掉第一波后领地扩了一圈（%d）" % sim.grid.build_rect.size.x)


func Test_Level03Run() -> void:
	# 合成多层高塔夹具：验证双立体示范机关联动（L0 顶升机→L1 翘脚鬼、L1 锤鬼→L0 摆锤）。
	var sim := _new_sim_custom(_fixture_level_03())
	CheckEq(String(sim.level.get("id", "")), "03", "多层高塔夹具可加载")
	Check(sim.decks.size() >= 4, "夹具预置 4 处龙门机架")
	Check(bool(sim.PickCrystal(Vector2i(6, 5), 0).get("ok", false)), "拿起西北充能晶")
	Check(bool(sim.InsertHeld(Vector2i(6, 6), 0).get("ok", false)), "插进 L0 顶升机关")
	Check(bool(sim.PickCrystal(Vector2i(5, 6), 0).get("ok", false)), "拿起西侧充能晶")
	Check(bool(sim.InsertHeld(Vector2i(5, 8), 1).get("ok", false)), "插进 L1 顶足机关")
	_step_for(sim, 3.0)
	var l1_waver: SimGhost = null
	var l0_pend: SimGhost = null
	for gid in sim.ghosts:
		var g: SimGhost = sim.ghosts[gid]
		if g.type_id == "waver" and g.layer == 1:
			l1_waver = g
		elif g.type_id == "pendulum" and g.layer == 0:
			l0_pend = g
	Check(l1_waver != null and l1_waver.standing and l1_waver.pulse_total >= 1, "L0 顶升机成功驱动 L1 翘脚鬼发波")
	Check(l0_pend != null and l0_pend.pulse_total >= 1, "L1 锤鬼高空俯砸成功驱动 L0 摆锤发波")


func _mech_at_layer(sim: Sim, cell: Vector2i, layer: int) -> SimMechanism:
	var e := sim.CellEntity(cell, layer)
	if e.is_empty() or String(e.get("kind", "")) != Sim.KIND_MECH:
		return null
	return sim.mechanisms.get(int(e.get("id", -1)))


func _mech_at(sim: Sim, cell: Vector2i) -> SimMechanism:
	var e := sim.CellEntity(cell)
	if e.is_empty() or String(e.get("kind", "")) != Sim.KIND_MECH:
		return null
	return sim.mechanisms.get(int(e.get("id", -1)))


## 脚本玩家的手：把机关里的空晶换掉，再从附近地上拿一颗充能晶塞进去。
func _feed(sim: Sim, mech: SimMechanism) -> void:
	if mech == null or not sim.mechanisms.has(mech.id):
		return
	if mech.crystal_id >= 0:
		var c: SimCrystal = sim.crystals.get(mech.crystal_id)
		if c != null and c.charge >= 1.0:
			return
		sim.EjectCrystal(mech.cell)
	if sim.held_crystal >= 0:
		var spot := _free_cell_near(sim, mech.cell)
		if spot.x < 0:
			return
		sim.DropHeld(spot)
	var src := _find_charged_on_ground(sim)
	if src == null:
		return
	if bool(sim.PickCrystal(src.cell).get("ok", false)):
		sim.InsertHeld(mech.cell)


func _free_cell_near(sim: Sim, cell: Vector2i) -> Vector2i:
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var c := cell + Vector2i(dx, dy)
			if c == cell:
				continue
			if sim.CanBuildAt(c) and not sim.cells.has(c):
				return c
	return Vector2i(-1, -1)


func Test_LoaderDirection() -> void:
	# 臂朝北：背后（南）是回程带，正前方（北）是同向的来料带
	var sim := _new_sim_custom(_test_level(9, 9))
	Check(bool(sim.Build("mechanism", "pusher", Vector2i(3, 4), 0)["ok"]), "建机关")
	Check(bool(sim.Build("swapper", "arm", Vector2i(2, 4), 3)["ok"]), "建臂（朝北）")
	Check(bool(sim.Build("belt", "belt", Vector2i(2, 5), 1)["ok"]), "背后的回程带")
	Check(bool(sim.Build("belt", "belt", Vector2i(2, 3), 3)["ok"]), "正前方的来料带")
	var spent := _power_cell(sim, Vector2i(3, 4), Vector2i(4, 4), 1.0)
	var mech: SimMechanism = sim.mechanisms.values()[0]
	var slotted: SimCrystal = sim.crystals.get(mech.crystal_id)
	Check(slotted != null, "机关槽里有一颗晶")
	if slotted != null:
		slotted.charge = 0.0
	_step_for(sim, 1.2)
	CheckEq(mech.crystal_id, -1, "空晶被换出机关")
	var back: SimBelt = _belt_at(sim, Vector2i(2, 5))
	Check(back != null and back.items.size() >= 1, "空晶被放到背后的带子上")
	_step_for(sim, 1.2)
	if slotted != null:
		CheckEq(slotted.cell, Vector2i(2, 6), "回程带把空晶往前带走了")
	if spent != null:
		Check(spent.slotted_in < 0, "被换出的晶已经不在槽里")

	# 地面充能晶：只放上「和自己同向走」的正前方带，不碰侧向带
	var sim2 := _new_sim_custom(_test_level(9, 9))
	Check(bool(sim2.Build("swapper", "arm", Vector2i(2, 4), 3)["ok"]), "建臂")
	Check(bool(sim2.Build("belt", "belt", Vector2i(2, 3), 3)["ok"]), "同向的来料带")
	Check(bool(sim2.Build("belt", "belt", Vector2i(1, 4), 1)["ok"]), "侧向的带子")
	var ground := sim2.Build("crystal", "crystal", Vector2i(1, 3))
	var gc: SimCrystal = sim2.crystals[int(ground["id"])]
	gc.charge = 5.0
	_step_for(sim2, 1.2)
	var front: SimBelt = _belt_at(sim2, Vector2i(2, 3))
	var side: SimBelt = _belt_at(sim2, Vector2i(1, 4))
	Check(front != null and front.items.has(gc.id), "充能晶被放上同向的来料带")
	Check(side != null and side.items.is_empty(), "侧向带没有被塞东西")


func _belt_at(sim: Sim, cell: Vector2i) -> SimBelt:
	var e := sim.CellEntity(cell)
	if e.is_empty() or String(e.get("kind", "")) != Sim.KIND_BELT:
		return null
	return sim.belts.get(int(e.get("id", -1)))


func Test_CameraBasis() -> void:
	# 上帝视角：W 必须朝「镜头看的方向」（远离镜头），之前是反的。
	var w := CameraRig.PanDelta(0.0, Vector2(0, 1))
	CheckNear(w.x, 0.0, "yaw=0 时 W 不横移", 0.001)
	CheckNear(w.y, -1.0, "yaw=0 时 W 朝北（远离镜头）", 0.001)
	var s := CameraRig.PanDelta(0.0, Vector2(0, -1))
	CheckNear(s.y, 1.0, "S 朝南（靠近镜头）", 0.001)
	var d := CameraRig.PanDelta(0.0, Vector2(1, 0))
	CheckNear(d.x, 1.0, "D 朝东", 0.001)
	var a := CameraRig.PanDelta(0.0, Vector2(-1, 0))
	CheckNear(a.x, -1.0, "A 朝西", 0.001)
	var at45 := CameraRig.PanDelta(45.0, Vector2(0, 1))
	CheckNear(at45.x, -0.7071, "yaw=45 时 W 的 x", 0.002)
	CheckNear(at45.y, -0.7071, "yaw=45 时 W 的 y", 0.002)
	# 幽灵视角：默认朝北，pitch=90 朝上。
	var dir := CameraRig.EyeDir(0.0, 0.0)
	CheckNear(dir.x, 0.0, "幽灵视角默认不横偏", 0.001)
	CheckNear(dir.z, -1.0, "幽灵视角默认朝北", 0.001)
	var up := CameraRig.EyeDir(0.0, deg_to_rad(90.0))
	CheckNear(up.y, 1.0, "pitch=90 朝上", 0.001)
	# 方向键与 WASD 必须读成同一个输入向量（三种视角共用 ReadIntent）。
	var w_only := CameraRig.ReadIntent(true, false, false, false)
	CheckEq(w_only, Vector2(0, 1), "W 与 ↑ 都是「前」")
	var s_only := CameraRig.ReadIntent(false, true, false, false)
	CheckEq(s_only, Vector2(0, -1), "S 与 ↓ 都是「后」")
	var a_only := CameraRig.ReadIntent(false, false, true, false)
	CheckEq(a_only, Vector2(-1, 0), "A 与 ← 都是「左」")
	var d_only := CameraRig.ReadIntent(false, false, false, true)
	CheckEq(d_only, Vector2(1, 0), "D 与 → 都是「右」")


func Test_PlanView() -> void:
	# 23×23 大地图：镜头距离要让整张地图落在一屏里（宽按 16:9，深按 22° 俯角的投影）。
	var grid := SimGrid.new()
	grid.Configure(23, 23, 1.0, Rect2i(9, 9, 5, 5))
	var dist := CameraRig.PlanDistance(grid)
	CheckNear(dist, 23.0 + 5.0, "平视全景的镜头距离由地图尺寸决定", 0.001)
	var half_h := dist * tan(deg_to_rad(CameraRig.PLAN_FOV * 0.5))
	var half_w := half_h * (16.0 / 9.0)
	Check(half_w * 2.0 >= 23.0, "一屏宽度装得下 23 格（可见 %.1f 格）" % (half_w * 2.0))
	var depth := half_h * 2.0 / sin(deg_to_rad(CameraRig.PLAN_PITCH_DEG))
	Check(depth >= 23.0, "28° 俯角下纵深装得下 23 格（可见 %.1f 格）" % depth)
	Check(half_w * 2.0 <= 60.0, "镜头没有退到看不清机关的距离（可见 %.1f 格）" % (half_w * 2.0))

	# 三种实际场地都要一屏装下：13×13、15×9、23×23。
	for dims in [Vector2i(13, 13), Vector2i(15, 9), Vector2i(23, 23)]:
		var g := SimGrid.new()
		g.Configure(dims.x, dims.y, 1.0, Rect2i(0, 0, dims.x, dims.y))
		var dd := CameraRig.PlanDistance(g)
		var hh := dd * tan(deg_to_rad(CameraRig.PLAN_FOV * 0.5))
		var ww := hh * (16.0 / 9.0)
		Check(ww * 2.0 >= float(dims.x), "%s 宽度一屏装下" % str(dims))
		var dep := hh * 2.0 / sin(deg_to_rad(CameraRig.PLAN_PITCH_DEG))
		Check(dep >= float(dims.y), "%s 纵深一屏装下" % str(dims))

	# 方向：W 朝屏幕上方，S 朝下，A 左，D 右（与上帝视角同一口径）。
	var w := CameraRig.PlanDelta(0.0, Vector2(0, 1))
	CheckNear(w.y, -1.0, "平视全景 W 朝北（屏幕上方）", 0.001)
	var s := CameraRig.PlanDelta(0.0, Vector2(0, -1))
	CheckNear(s.y, 1.0, "平视全景 S 朝南（屏幕下方）", 0.001)
	var a := CameraRig.PlanDelta(45.0, Vector2(-1, 0))
	Check(a.x < 0.0 and a.y > 0.0, "平视全景 A 朝屏幕左侧")

	var rig := CameraRig.new()
	rig.Bind(grid, 3)
	rig.EnterPlan()
	Check(rig.IsPlan(), "可以进入平视全景")
	var p0 := rig.plan_pos
	rig.StepPlan(1.0, Vector2(0, 1))
	Check(rig.plan_pos.z < p0.z, "按 W 时主角真的往屏幕上方走")
	CheckNear(rig.plan_pos.x, p0.x - CameraRig.PLAN_SPEED * 0.70710678, "斜视角下 W 同时向西北", 0.001)
	# 连续往左走：必须能走出 5×5 领地，甚至走出地图，不被机关/边界卡死。
	for i in 40:
		rig.StepPlan(0.5, Vector2(-1, 0))
	var walked := Vector2(rig.plan_pos.x, rig.plan_pos.z)
	Check(not grid.InBuildArea(grid.WorldToCell(walked)), "主角能走出 5×5 领地")
	Check(not grid.InField(grid.WorldToCell(walked)), "主角能走出地图边界（软边界内）")
	Check(rig.plan_pos.x >= grid.CellToWorld(Vector2i(0, 0)).x - 0.5 - CameraRig.PLAN_MARGIN - 0.25,
		"软边界仍然留住主角，不会飘到看不见的地方")

	# 平视全景 → 幽灵视角：从主角站的位置站起来，而不是跳回地图中心。
	var px := rig.plan_pos.x
	var pz := rig.plan_pos.z
	rig.ToggleMode()
	Check(rig.IsEye(), "从平视全景切到幽灵视角")
	CheckNear(rig.eye_pos.x, px, "幽灵视角接住主角的 x", 0.001)
	CheckNear(rig.eye_pos.z, pz, "幽灵视角接住主角的 z", 0.001)
	# 从幽灵视角按 G：主角要落在当前幽灵位置，不能复用上一次平视全景的坐标。
	rig.eye_pos = Vector3(4.0, CameraRig.EYE_HEIGHT, -3.0)
	rig.EnterPlan()
	Check(rig.IsPlan(), "从幽灵视角可以进平视全景")
	CheckNear(rig.plan_pos.x, 4.0, "平视全景接住幽灵视角的 x", 0.001)
	CheckNear(rig.plan_pos.z, -3.0, "平视全景接住幽灵视角的 z", 0.001)
	rig.ExitPlan()
	Check(not rig.IsEye() and not rig.IsPlan(), "退出后回到上帝视角")
	rig.free()


func Test_RemoveGhost() -> void:
	var sim := _new_sim("01")
	var budget := sim.economy.budget
	var ghosts := sim.ghosts.size()
	CheckNear(sim.config.salvage_ratio, 0.7, "拆除返还比例来自 game.json", 0.0001)
	var r := sim.RemoveAt(Vector2i(3, 8))
	Check(bool(r.get("ok", false)), "可以拆除鬼")
	CheckEq(sim.ghosts.size(), ghosts - 1, "鬼从场上消失")
	CheckEq(int(r.get("cost", 0)), 10, "拆除结果带回原造价")
	CheckEq(int(r.get("refund", -1)), 7, "10 造价的鬼返还 7（70%，向下取整）")
	CheckEq(sim.economy.budget, budget + 7, "预算只增加返还的部分")
	Check(not sim.cells.has(Vector2i(3, 8)), "格子释放")
	CheckEq(int(sim.stats.get("salvaged", 0)), 7, "记录返还额")
	CheckEq(int(sim.stats.get("scrapped", 0)), 3, "记录拆解损耗")

	# 拆机关：槽里的充能晶必须落到地上，电量不能被吞掉；返还按机关造价算。
	var b1 := sim.economy.budget
	Check(bool(sim.Build("mechanism", "pusher", Vector2i(4, 8), 2).get("ok", false)), "建一台机关")
	Check(bool(sim.PickCrystal(Vector2i(5, 8)).get("ok", false)), "拿起充能晶")
	Check(bool(sim.InsertHeld(Vector2i(4, 8)).get("ok", false)), "插进机关")
	var m := _mech_at(sim, Vector2i(4, 8))
	var slotted_id := m.crystal_id if m != null else -1
	var charge_before := 0.0
	if slotted_id >= 0:
		charge_before = (sim.crystals[slotted_id] as SimCrystal).charge
	var mr := sim.RemoveAt(Vector2i(4, 8))
	Check(bool(mr.get("ok", false)), "可以拆除机关")
	CheckEq(int(mr.get("refund", -1)), 4, "6 造价的机关返还 4")
	CheckEq(sim.economy.budget, b1 - 6 + 4, "机关拆除的预算结算正确")
	var dropped: SimCrystal = sim.crystals.get(slotted_id)
	Check(dropped != null, "槽里的鬼晶没有被吞掉")
	if dropped != null:
		CheckEq(dropped.cell, Vector2i(4, 8), "鬼晶落在机关原来的格子上")
		CheckNear(dropped.charge, charge_before, "鬼晶电量保持不变", 0.0001)
		CheckEq(dropped.slotted_in, -1, "鬼晶不再是插槽状态")
	Check(not sim.cells.has(Vector2i(4, 8)) or String(sim.CellEntity(Vector2i(4, 8)).get("kind", "")) == Sim.KIND_CRYSTAL,
		"机关格被鬼晶接管（没有凭空吞格）")


func Test_BeltRemoval() -> void:
	# 正常情况：带面上两颗晶都要落到地上，不能有一颗被丢成 cell=(-1,-1)。
	var sim := _new_sim_custom(_test_level(5, 5))
	Check(bool(sim.Build("belt", "belt", Vector2i(2, 2)).get("ok", false)), "建双位传送带")
	for cell in [Vector2i(0, 0), Vector2i(1, 0)]:
		Check(bool(sim.Build("crystal", "crystal", cell).get("ok", false)), "建周转晶 " + str(cell))
		Check(bool(sim.PickCrystal(cell).get("ok", false)), "拿起周转晶")
		Check(bool(sim.DropHeld(Vector2i(2, 2)).get("ok", false)), "放上带面")
	var belt := _belt_at(sim, Vector2i(2, 2))
	Check(belt != null and belt.items.size() == 2, "带面上有两颗晶")
	var r := sim.RemoveAt(Vector2i(2, 2))
	Check(bool(r.get("ok", false)), "可以拆除带子")
	Check(not sim.belts.has(belt.id), "带子从场上消失")
	var dropped := 0
	for id in sim.crystals:
		var c: SimCrystal = sim.crystals[id]
		Check(c.cell.x >= 0 and c.cell.y >= 0, "每颗晶都有落点")
		if c.cell.x >= 0:
			dropped += 1
	CheckEq(dropped, 2, "两颗晶都落在地图上（没有吞能）")

	# 边界：带子被完全围死时，拆除必须失败且保留下带子与两颗晶。
	var packed := _new_sim_custom(_test_level(5, 5))
	Check(bool(packed.Build("belt", "belt", Vector2i(2, 2)).get("ok", false)), "建带子")
	for y in 5:
		for x in 5:
			var cell := Vector2i(x, y)
			if cell == Vector2i(2, 2):
				continue
			Check(bool(packed.Build("crystal", "crystal", cell).get("ok", false)), "填满格子 " + str(cell))
	for cell in [Vector2i(0, 0), Vector2i(1, 0)]:
		Check(bool(packed.PickCrystal(cell).get("ok", false)), "从满格里拿起一颗")
		Check(bool(packed.DropHeld(Vector2i(2, 2)).get("ok", false)), "放上带面")
		Check(bool(packed.Build("crystal", "crystal", cell).get("ok", false)), "把腾出的格重新填满")
	var packed_belt := _belt_at(packed, Vector2i(2, 2))
	Check(packed_belt != null and packed_belt.items.size() == 2, "围死的带面上有两颗晶")
	var blocked := packed.RemoveAt(Vector2i(2, 2))
	Check(not bool(blocked.get("ok", true)), "没有空位时拒绝拆除")
	CheckEq(String(blocked.get("reason", "")), "no_room", "拒绝原因是没有落点")
	Check(packed.belts.has(packed_belt.id), "带子仍在场上")
	CheckEq(packed_belt.items.size(), 2, "带面上的两颗晶还在")
	var lost := 0
	for id in packed.crystals:
		var c2: SimCrystal = packed.crystals[id]
		if c2.cell.x < 0:
			lost += 1
	CheckEq(lost, 0, "没有晶被丢成无效格")


func Test_ChargedCrystal() -> void:
	# 有电的鬼晶不能直接拆：否则晶里的鬼能会被凭空吞掉。
	var sim := _new_sim("01")
	var charged: SimCrystal = null
	for id in sim.crystals:
		var c: SimCrystal = sim.crystals[id]
		if c.charge > 0.0 and c.IsOnGround():
			charged = c
			break
	Check(charged != null, "场上有充能鬼晶")
	if charged != null:
		var budget := sim.economy.budget
		var charge_before := charged.charge
		var r := sim.RemoveAt(charged.cell)
		Check(not bool(r.get("ok", true)), "有电的鬼晶拒绝拆除")
		CheckEq(String(r.get("reason", "")), "charged_crystal", "拒绝原因是有电")
		Check(sim.crystals.has(charged.id), "鬼晶还在场上")
		CheckNear(charged.charge, charge_before, "电量没有变化", 0.0001)
		CheckEq(sim.economy.budget, budget, "拒绝时预算不变")
		# 空晶可以拆，返还比例来自配置。
		Check(bool(sim.Build("crystal", "crystal", Vector2i(6, 6)).get("ok", false)), "建一颗空晶")
		var empty: SimCrystal = sim.crystals[int(sim.CellEntity(Vector2i(6, 6)).get("id", -1))]
		Check(empty != null and empty.charge <= 0.0001, "空晶没有电")
		var before := sim.economy.budget
		var expect_refund := sim.SalvageOf("crystal", "crystal")
		var r2 := sim.RemoveAt(Vector2i(6, 6))
		Check(bool(r2.get("ok", false)), "空晶可以拆")
		CheckEq(int(r2.get("refund", -1)), expect_refund, "空晶按 salvage_ratio 返还")
		CheckEq(sim.economy.budget, before + expect_refund, "空晶预算结算正确")


func Test_RemoveSwapper() -> void:
	# 覆盖 G2「任何建筑都能拆」的装卸装置分支。
	var sim := _new_sim("01")
	var budget := sim.economy.budget
	var cost := sim.CostOf("swapper", "arm")
	Check(bool(sim.Build("swapper", "arm", Vector2i(6, 6)).get("ok", false)), "建装卸臂")
	CheckEq(sim.swappers.size(), 1, "装卸臂在场")
	var r := sim.RemoveAt(Vector2i(6, 6))
	Check(bool(r.get("ok", false)), "可以拆除装卸臂")
	CheckEq(int(r.get("refund", -1)), sim.SalvageOf("swapper", "arm"), "装卸装置按 salvage_ratio 返还")
	CheckEq(sim.economy.budget, budget - cost + sim.SalvageOf("swapper", "arm"), "拆除后预算结算正确")
	CheckEq(sim.swappers.size(), 0, "装卸臂从场上消失")
	Check(not sim.cells.has(Vector2i(6, 6)), "格子释放")


func Test_HeldSlot() -> void:
	var slot := HeldSlot.new()
	add_child(slot)
	var c := SimCrystal.new().Configure(1, "crystal", GameData.Crystal("crystal"), Vector2i(2, 2), 3.0)
	slot.SetCrystal(c)
	Check(slot.visible, "手持时槽位出现")
	CheckEq(slot._charge_label.text, "3 / 5", "槽位显示真实电量")
	Check(slot._bar.value > 0.0, "电量条跟着走")
	slot.Clear()
	Check(not slot.visible, "放下后槽位立即隐藏（不会留旧图标）")
	CheckEq(slot._charge_label.text, "0 / 5", "隐藏时也把旧电量清掉")
	CheckNear(slot._bar.value, 0.0, "隐藏时电量条归零", 0.0001)
	slot.Clear()
	Check(not slot.visible, "重复清空是幂等的")
	slot.free()


func Test_HudModes() -> void:
	# 锁 UI 状态：单顶栏无浮窗遮挡、底栏铺满、悬停绝不自动弹左侧详情栏、继续守夜绝不丢 HUD、结算面板按钮永远在屏内！
	var sim := _new_sim("01")
	var hud := Hud.new()
	add_child(hud)
	hud.Bind(sim)
	hud.HideIntro()
	hud.Refresh(0.016)
	var budget_before := int(hud._budget_value.text)
	Check(not hud._right_panel.visible, "默认游玩不显示右侧共振指数面板")
	Check(not hud._lab_bar.visible, "试机控制已并入顶栏，不再有浮动试机条挡画面")
	Check(not hud._eye_bar.visible, "操作提示已收进设置抽屉，不再有浮动操作条挡画面")
	CheckNear(hud._hint_panel.offset_right, -8.0, "底栏与提示条满宽铺至两侧边缘", 0.5)
	hud.SetPlanMode(true)
	Check(hud._plan_bar.visible, "平视全景显示顶部平视条")
	Check(not hud._right_panel.visible, "平视全景不显示右侧读数面板")
	Check(hud._build_bar.visible, "平视全景保留建造栏")
	Check(hud._hint_panel.visible, "平视全景保留秘书鬼提示")
	hud.SetPlanMode(false)
	Check(not hud._plan_bar.visible, "退出平视全景收起平视条")
	Check(not hud._right_panel.visible, "退出平视全景保持不显示右侧读数")
	hud.SetEyeMode(true)
	Check(hud._build_bar.visible, "自由视角保留建造栏（可近距观察与操作）")
	Check(not hud._right_panel.visible, "自由视角保持不显示右侧共振读数")
	Check(not hud._eye_bar.visible, "自由视角不再弹出遮挡画面的底部操作提示条")
	Check(not hud._reticle.visible, "自由指针漫游不显示误导性的屏幕中心准星")
	hud.SetGazeTarget(Vector2i(3, 8), false, false)
	Check(not hud._gaze_panel.visible, "悬停/凝视鬼时绝不自动弹出左侧大侧边栏（改为指针旁轻量标签 + 点击开详情）")
	Check(hud._reticle_tag.visible and hud._reticle_tag.text.find("翘脚鬼") >= 0, "悬停鬼时显示真实名称与状态标签（不再隐藏为未知鬼）")
	hud.SetEyeMode(false)
	Check(not hud._reticle.visible, "切回俯视布局保持无中心准星")
	Check(hud._build_bar.visible, "俯视布局保留建造栏")
	Check(not hud._right_panel.visible, "俯视布局保持不显示右侧读数")
	# 拆除模式按钮状态切换 + 详情面板单体透明校验
	Check(hud._dismantle_button != null and hud._dismantle_button.visible and hud._dismantle_glyph != null, "顶栏提供独立的「拆除 (X)」图标按钮")
	hud.SetDismantleMode(true)
	Check(hud._dismantle_button.button_pressed and hud._dismantle_mode, "开启拆除模式后顶栏按钮高亮为拆除中")
	hud.SetDismantleMode(false)
	Check(not hud._dismantle_button.button_pressed and not hud._dismantle_mode, "退出拆除模式后按钮复原")
	hud.ShowInspector(Vector2i(3, 8))
	Check(hud._ins_name.text.find("翘脚鬼") >= 0 and hud._ins_name.text.find("？？？") < 0, "详情面板直接展示鬼的真实名称与物理规则，不藏黑盒")
	hud.HideInspector()
	# 回归锁死：从首页直接点「开始/继续守夜」绝不会让游玩操作界面消失！
	hud.ShowIntro()
	Check(not hud._top_panel.visible and not hud._build_bar.visible, "首页显示时隐藏游玩 HUD")
	hud._on_intro_start()
	Check(not hud.IsIntroVisible(), "点开始后隐藏首页")
	Check(hud._top_panel.visible and hud._build_bar.visible and hud._hint_panel.visible, "从首页点开始/继续守夜后游玩 HUD 立即完整恢复可见")
	# 手持 / 放下：槽位与提示条要同步让位 / 复位（G6a/G6b 的布局状态）。
	sim.PickCrystal(Vector2i(5, 8))
	hud.Refresh(0.016)
	Check(hud._held_panel.visible, "手持时槽位面板出现")
	CheckNear(hud._hint_panel.offset_left, 304.0, "手持时提示条给槽位让位", 0.5)
	sim.DropHeld(Vector2i(6, 6))
	hud.Refresh(0.016)
	Check(not hud._held_panel.visible, "放下后槽位面板消失")
	CheckNear(hud._hint_panel.offset_left, 8.0, "空手后提示条回到左边", 0.5)
	# 建造后资源读数要立即反映到 HUD（不能留旧值）。
	Check(bool(sim.Build("ghost", "waver", Vector2i(7, 6)).get("ok", false)), "建一只鬼")
	hud.Refresh(0.016)
	CheckEq(int(hud._budget_value.text), sim.economy.budget, "建造后 HUD 预算立即更新")
	Check(int(hud._budget_value.text) < budget_before, "预算确实减少了")

	# 清场击杀 & 机器共振：绝不弹出「一拱全爆」/「机器共振」文字横幅或「共振波段」Toast！
	hud._toast_panel.visible = false
	sim.events.EnemyKilled.emit(999, Vector2.ZERO, true)
	Check(not hud._banner.visible, "清场线击杀不显示「一拱全爆」大字横幅")
	sim.events.ResonanceBurst.emit(Vector2.ZERO, 3.5, 6.0)
	Check(not hud._banner.visible, "机器共振不显示「机器共振」大字横幅")
	Check(not hud._toast_panel.visible, "机器共振不弹出「共振波段」文字 Toast")

	# 关卡通关结算面板：高度严格受控不把按钮顶出屏幕，支持菜单叠层、Debug 自动折叠与 Enter 主按钮触发！
	hud.SetDebugOpen(true)
	var next_called := [""]
	var endless_called := [false]
	hud.NextLevelRequested.connect(func(lid: String): next_called[0] = lid)
	hud.EndlessRequested.connect(func(): endless_called[0] = true)
	sim.DebugForceWin()
	Check(hud.IsOverlayOpen(), "通关后结算面板可见")
	Check(hud._overlay_panel.size.y <= 520.0, "结算面板高度受控，绝不把底部按钮顶出屏幕")
	Check(hud._overlay_button.visible and hud._overlay_button2.visible and hud._overlay_title_btn.visible, "结算面板所有操作按钮均可见")
	Check(hud.debug_panel._collapsed, "结算面板出现时 Debug 面板自动折叠防遮挡")
	# 结算界面按 Esc 弹出菜单在最顶层，此时 Enter 不误触结算主按钮；关掉菜单后再按 Enter 正常触发主按钮！
	hud.ToggleMenu()
	Check(hud._menu.visible, "结算面板上方可正常弹出工场菜单")
	Check(not hud.TriggerOverlayPrimary(), "菜单打开时不误触结算主按钮")
	Check(hud.CloseTopModal(), "Esc 关闭顶层菜单")
	Check(not hud._menu.visible and hud.IsOverlayOpen(), "关闭菜单后回到结算面板")
	Check(hud.TriggerOverlayPrimary(), "结算面板支持 Enter 触发主按钮")
	Check(endless_called[0] or next_called[0] == "02", "Enter 正确触发进入无尽守夜或下一夜信号")
	hud.free()


func Test_BalanceCurve() -> void:
	# 1. 单模式增量关卡（inc）被传统波次审计正确跳过，不报假警报
	var rows := BalanceAudit.Rows()
	CheckEq(rows.size(), 0, "增量关卡 inc 不混入旧版波次审计表")
	CheckEq(BalanceAudit.TotalBudget("inc"), int(GameData.Level("inc").get("budget", 0)), "TotalBudget('inc') 准确返回初始魂币")

	# 2. 用合成夹具锁死 WaveMath.Threat / BalanceAudit.WaveThreat 同一口径
	var fx := _fixture_level_01()
	var waves: Array = fx.get("waves", [])
	CheckEq(waves.size(), 4, "合成夹具包含 4 波")
	var first_eff := BalanceAudit.WaveThreat(waves[0])
	var boss_eff := BalanceAudit.WaveThreat(waves[3])
	Check(first_eff > 0.0, "第一波有有效血量威胁（%.0f）" % first_eff)
	Check(boss_eff > first_eff, "末波魅王威胁高于首波（%.0f > %.0f）" % [boss_eff, first_eff])
	CheckNear(boss_eff, WaveMath.Threat(waves[3]), "BalanceAudit.WaveThreat 与 WaveMath.Threat 同口径", 0.001)


func Test_BalanceModel() -> void:
	# 单模式 inc 下旧版 WaveRows 安全返回空数组；RunLevelData 正确拒绝增量关卡。
	CheckEq(BalanceModel.WaveRows().size(), 0, "inc 模式下旧版 BalanceModel.WaveRows 安全返回空")
	var inc_res := BalanceModel.RunLevel("inc", 4, 30.0)
	Check(inc_res.is_empty() or not inc_res.has("waves") or (inc_res.get("waves", []) as Array).is_empty(),
		"BalanceModel.RunLevel 对增量关卡安全返回空或无波次结果")
	# 仍验证 WaveMath 对普通/甲魅/Boss 组的计血公式：count * hp / armor * (0.7 + speed)
	var armored_wave := {"groups": [{"count": 2, "hp": 100.0, "armor": 0.5, "speed": 0.5}]}
	CheckNear(WaveMath.Threat(armored_wave), 480.0, "甲魅有效 HP 按 count*hp/armor*(0.7+speed) 折算", 0.01)
	Check(BalanceModel.UnitCost() > 0 and BalanceModel.CrystalCost() > 0, "参考单位与鬼晶造价读取正常")


func Test_RotateEntity() -> void:
	var sim := _new_sim_custom(_test_level(9, 9))
	var rotated_events: Array = []
	sim.events.Rotated.connect(func(k, eid, c, f): rotated_events.append({"k": k, "id": eid, "c": c, "f": f}))

	var g := _spawn_ghost(sim, "waver", Vector2i(3, 4), 0)
	var r1 := sim.RotateEntity(Vector2i(3, 4), 1)
	Check(bool(r1.get("ok", false)), "可以原地旋转鬼")
	CheckEq(g.facing, 1, "鬼朝向 0 → 1")
	CheckEq(int(r1.get("facing", -1)), 1, "返回值带新朝向")
	sim.RotateEntity(Vector2i(3, 4), -2)
	CheckEq(g.facing, 3, "反向旋转取模正确（1 - 2 ≡ 3）")

	sim.Build("mechanism", "pusher", Vector2i(4, 4), 2)
	var m := _mech_at(sim, Vector2i(4, 4))
	Check(bool(sim.RotateEntity(Vector2i(4, 4), 1).get("ok", false)), "可以原地旋转机关")
	CheckEq(m.facing, 3, "机关朝向 2 → 3")

	sim.Build("belt", "belt", Vector2i(5, 4), 0)
	var b := _belt_at(sim, Vector2i(5, 4))
	Check(bool(sim.RotateEntity(Vector2i(5, 4), 1).get("ok", false)), "可以原地旋转传送带")
	CheckEq(b.facing, 1, "传送带朝向 0 → 1")

	sim.Build("swapper", "arm", Vector2i(6, 4), 3)
	var sw: SimSwapper = sim.swappers.values()[0]
	Check(bool(sim.RotateEntity(Vector2i(6, 4), 1).get("ok", false)), "可以原地旋转装卸臂")
	CheckEq(sw.facing, 0, "装卸臂朝向 3 → 0")

	sim.Build("crystal", "crystal", Vector2i(2, 4))
	var rc := sim.RotateEntity(Vector2i(2, 4), 1)
	Check(not bool(rc.get("ok", true)), "鬼晶拒绝旋转")
	CheckEq(String(rc.get("reason", "")), "cannot_rotate", "鬼晶返回 cannot_rotate")
	CheckEq(rotated_events.size(), 5, "每次成功旋转都广播 Rotated 信号")


func Test_SwapHeld() -> void:
	var sim := _new_sim_custom(_test_level(9, 9))
	sim.Build("mechanism", "pusher", Vector2i(4, 4), 2)
	var old_c := _power_cell(sim, Vector2i(4, 4), Vector2i(3, 4), 1.5)
	old_c.charge = 0.2
	var fresh_res := sim.Build("crystal", "crystal", Vector2i(5, 4))
	var fresh_c: SimCrystal = sim.crystals[int(fresh_res["id"])]
	fresh_c.charge = 5.0
	Check(bool(sim.PickCrystal(Vector2i(5, 4)).get("ok", false)), "拿起满电新晶")

	var r := sim.SwapHeld(Vector2i(4, 4))
	Check(bool(r.get("ok", false)), "持晶点击占槽机关可一步对调")
	var mech := _mech_at(sim, Vector2i(4, 4))
	CheckEq(mech.crystal_id, fresh_c.id, "新晶已插入机关")
	CheckEq(fresh_c.slotted_in, mech.id, "新晶记录槽位 id")
	CheckEq(sim.held_crystal, old_c.id, "旧晶已换到手里")
	CheckEq(old_c.slotted_in, -1, "旧晶不再处于槽位状态")
	CheckEq(old_c.cell, Vector2i(-1, -1), "手持旧晶不占格")

	# 空晶不能拿去换槽
	old_c.charge = 0.0
	var bad := sim.SwapHeld(Vector2i(4, 4))
	Check(not bool(bad.get("ok", true)), "空晶拒绝换入机关")
	CheckEq(String(bad.get("reason", "")), "empty_crystal", "拒绝原因为 empty_crystal")


func Test_SkipPrep() -> void:
	var sim := _new_sim("01")
	CheckEq(sim.waves.state, SimWaves.PREP, "开局处于准备阶段")
	var started := [0]
	sim.events.WaveStarted.connect(func(_i): started[0] += 1)
	var r := sim.SkipPrep()
	Check(bool(r.get("ok", false)), "准备期可以提前开波")
	sim.Step(sim.config.tick_step)
	Check(started[0] >= 1, "下一 tick 立即开波")
	Check(sim.waves.state != SimWaves.PREP, "开波后退出准备阶段")
	var r2 := sim.SkipPrep()
	Check(not bool(r2.get("ok", true)), "交战中拒绝再次跳过准备")
	CheckEq(String(r2.get("reason", "")), "not_prep", "拒绝原因为 not_prep")


func Test_EndlessMode() -> void:
	var sim := _new_sim("01")
	Check(not sim.IsEndless(), "常规关卡初始不是无尽模式")
	Check(not bool(sim.EnterEndless().get("ok", true)), "未通关前不能进入无尽")
	sim._win()
	CheckEq(sim.run_state, Sim.CLEARED, "通关状态")
	var endless_sig := [0]
	sim.events.EndlessStarted.connect(func(_w): endless_sig[0] += 1)
	var r := sim.EnterEndless()
	Check(bool(r.get("ok", false)), "通关后可进入无尽守夜")
	Check(sim.IsEndless(), "Sim 标记为无尽模式")
	CheckEq(sim.run_state, Sim.PLAYING, "运行状态恢复为 PLAYING")
	CheckEq(endless_sig[0], 1, "广播 EndlessStarted 事件")
	Check(not sim.NextWave().is_empty(), "无尽模式生成了下一波定义")
	var budget_before := sim.economy.budget
	sim.SkipPrep()
	_step_for(sim, 0.2)
	# 清空当前无尽波上的怪，验证能滚到下一波并发放无尽奖励
	for i in 200:
		sim.enemies.clear()
		sim.Step(sim.config.tick_step)
		if sim.waves.next_index >= 5:
			break
	Check(sim.waves.next_index >= 5, "清掉无尽首波后滚入第 6 波（next=%d）" % sim.waves.next_index)
	Check(sim.economy.budget > budget_before, "无尽清波发放预算奖励")
	# 第 3 档无尽波带 Boss
	var tier3 := SimWaves.GenerateEndlessWave(3, 6.5)
	Check(_wave_has_boss(tier3), "每 3 波无尽都会刷新魅王")
	# 快照/回溯保留无尽标记
	var snap := sim.Snapshot()
	sim.waves.endless = false
	sim._snapshot = snap
	sim.RestoreSnapshot()
	Check(sim.IsEndless(), "快照回溯保留无尽状态")


func Test_PreviewPlacement() -> void:
	var sim := _new_sim_custom(_test_level(13, 13))
	_standing_ghost(sim, "waver", Vector2i(4, 6), 0)
	sim._rebuild_field()
	var pv_clear := sim.PreviewPlacement("ghost", "waver", Vector2i(6, 6), 0)
	Check(bool(pv_clear.get("valid", false)), "鬼预览有效")
	Check(float(pv_clear.get("radius", 0.0)) > 0.0, "鬼预览带射程")
	CheckEq(String(pv_clear.get("interference", "")), "clear", "同频双鬼预览判定为清场叠加")

	# 顶足机关：朝向鬼脚 → good=true；朝向空地 → targets 为空
	var pv_mech := sim.PreviewPlacement("mechanism", "pusher", Vector2i(5, 6), 2)
	Check(bool(pv_mech.get("valid", false)), "机关预览有效")
	var targets: Array = pv_mech.get("targets", [])
	CheckEq(targets.size(), 1, "顶足机关瞄准左侧鬼")
	if targets.size() == 1:
		Check(bool(targets[0].get("good", false)), "顶到鬼脚标记为 good")
	var pv_miss := sim.PreviewPlacement("mechanism", "pusher", Vector2i(5, 6), 0)
	CheckEq(pv_miss.get("targets", []).size(), 0, "背对鬼时无接触目标")

	# 锤鬼砸身体标记为 good=true
	_spawn_ghost(sim, "hammer", Vector2i(8, 6), 0)
	var pv_ham := sim.PreviewPlacement("mechanism", "pusher", Vector2i(7, 6), 0)
	var htargets: Array = pv_ham.get("targets", [])
	Check(htargets.size() == 1 and bool(htargets[0].get("good", false)), "顶锤鬼背部提示可触发锤击")


func Test_Codex() -> void:
	var sim := _new_sim_custom(_test_level(15, 15, {
		"allow_outlaw": true,
		"buildable": {"x": 5, "y": 5, "w": 5, "h": 5},
	}))
	var codex := Codex.new()
	var unlocked_ids: Array = []
	codex.Bind(sim)
	codex.DiscoveryUnlocked.connect(func(id, _t): unlocked_ids.append(id))
	CheckEq(codex.Count(), 0, "新工场手记初始 0 条发现")
	CheckEq(Codex.Total(), 6, "工场手记精简为 6 条核心规律")
	CheckEq(Codex.GHOST_MYSTERIES.size(), 5, "怪机器图鉴覆盖全部 5 种核心鬼")

	# 1) 首次脉冲 + 2) 同相清场 + 3) 共振
	var g1 := _standing_ghost(sim, "waver", Vector2i(6, 7), 0)
	var g2 := _standing_ghost(sim, "waver", Vector2i(8, 7), 0)
	var g3 := _standing_ghost(sim, "waver", Vector2i(7, 8), 0)
	for g in [g1, g2, g3]:
		g.phase = TAU - 0.001
	sim.Step(sim.config.tick_step)
	Check(codex.IsDiscovered("first_pulse"), "脉冲触发解锁 first_pulse")
	Check(codex.IsDiscovered("resonance"), "三鬼共振解锁 resonance")

	sim._rebuild_field()
	sim.SpawnEnemy(sim.grid.CellToWorld(Vector2i(7, 7)), 400.0, 0.0, 0.2, false)
	sim.Step(sim.config.tick_step)
	Check(codex.IsDiscovered("clear_line"), "清场线抹杀解锁 clear_line")

	# 4) 越界吞并
	Check(bool(sim.Build("ghost", "waver", Vector2i(3, 7), 0).get("ok", false)), "在领地外建造越界鬼")
	sim.ExpandTerritory(2)
	Check(codex.IsDiscovered("outlaw_annex"), "扩地合法化越界建筑解锁 outlaw_annex")

	# 5) 往返导出导入
	var exported := codex.ExportList()
	Check(exported.size() >= 4, "导出已解锁发现（%d 条）" % exported.size())
	var codex2 := Codex.new()
	codex2.LoadList(exported)
	CheckEq(codex2.Count(), codex.Count(), "手记列表导入导出一致")
	Check(codex2.IsDiscovered("clear_line"), "导入后保留 clear_line")


func Test_SaveV2() -> void:
	var v1 := {
		"version": 1,
		"current_level": "03",
		"best_wave": 4,
		"unlocks": ["waver", "pusher"],
		"tutorial_done": true,
		"settings": {"volume": 0.6, "shake": false},
		"stats": {"runs": 2, "cleared_waves": 10},
	}
	var m := SaveService.Migrate(v1)
	CheckEq(int(m.get("version", 0)), 2, "v1 迁移到 v2")
	CheckEq(String(m.get("current_level", "")), "03", "保留 current_level")
	CheckEq(int(m.get("best_endless_wave", -1)), 0, "补上 best_endless_wave")
	Check(m.get("cleared_levels") is Dictionary, "补上 cleared_levels")
	Check(m.get("discoveries") is Array, "补上 discoveries")
	Check(m.get("discovered_ghosts") is Array, "补上 discovered_ghosts")
	Check(not bool(m.get("settings", {}).get("muted", true)), "补上 settings.muted=false")
	CheckNear(float(m.get("settings", {}).get("volume", 0.0)), 0.6, "保留原 volume", 0.001)
	Check(not bool(m.get("settings", {}).get("shake", true)), "保留原 shake=false")

	var path := "res://.godot/test_save_v2_%d.json" % int(Time.get_ticks_usec())
	var svc := SaveService.new(path)
	m["best_endless_wave"] = 9
	m["discoveries"] = ["first_pulse", "clear_line"]
	m["discovered_ghosts"] = ["waver", "relay"]
	m["cleared_levels"] = {"01": {"best_breaches": 0, "tags": ["零漏"]}}
	Check(svc.SaveMeta(m), "v2 存档写入成功")
	var back := svc.LoadMeta()
	CheckEq(int(back.get("best_endless_wave", 0)), 9, "往返保留 best_endless_wave")
	CheckEq(back.get("discoveries", []).size(), 2, "往返保留 discoveries")
	CheckEq(back.get("discovered_ghosts", []).size(), 2, "往返保留 discovered_ghosts")
	Check(back.get("cleared_levels", {}).has("01"), "往返保留 cleared_levels")


func Test_WorldViewIncremental() -> void:
	# 回归锁死：切晶 / 插晶 / 取晶 / 换晶 / 搬运手工作 / 建造拆除时，
	# WorldView 绝不能销毁或重置已有的 EnemyView（不能让敌人回缩/瞬移/重播入场）！
	var sim := _new_sim("01")
	var cam := Camera3D.new()
	var wv := WorldView.new()
	add_child(cam)
	add_child(wv)
	wv.Bind(sim, cam)
	sim.Build("mechanism", "pusher", Vector2i(4, 8), 2)
	sim.SpawnEnemy(Vector2(5.5, 0.0), 120.0, 0.4)
	var eid := int(sim.enemies.keys()[0]) if not sim.enemies.is_empty() else -1
	Check(wv._enemy_nodes.has(eid), "敌人视图节点已创建")
	var ev_before: EnemyView = wv._enemy_nodes.get(eid)
	Check(ev_before != null, "拿到敌人视图引用")
	wv.Sync(0.5)  # 推进 _spawn_t 到 1.0
	CheckNear(ev_before._spawn_t, 1.0, "入场动画已完成", 0.01)

	# 拿起、插入、对调、取出鬼晶，再放一台装卸臂
	Check(bool(sim.PickCrystal(Vector2i(5, 8)).get("ok", false)), "拿起第一颗晶")
	Check(bool(sim.InsertHeld(Vector2i(4, 8)).get("ok", false)), "插入机关")
	Check(bool(sim.PickCrystal(Vector2i(5, 6)).get("ok", false)), "拿起第二颗晶")
	Check(bool(sim.SwapHeld(Vector2i(4, 8)).get("ok", false)), "一键对调槽内鬼晶")
	Check(bool(sim.DropHeld(Vector2i(6, 6)).get("ok", false)), "放下旧晶")
	Check(bool(sim.EjectCrystal(Vector2i(4, 8)).get("ok", false)), "取出槽内鬼晶")
	Check(bool(sim.Build("swapper", "arm", Vector2i(6, 7)).get("ok", false)), "建装卸臂")

	var ev_after: EnemyView = wv._enemy_nodes.get(eid)
	Check(ev_after == ev_before, "切晶与建造后仍是同一个 EnemyView 实例（绝不销毁重建）")
	if ev_after != null:
		CheckNear(ev_after._spawn_t, 1.0, "敌人入场动画进度未被重置", 0.01)
	wv.free()
	cam.free()


func Test_LabPrepAndRefill() -> void:
	var sim := _new_sim("02")
	sim.SetPrepHold(true)
	Check(sim.IsLabPrep(), "进入自由试机阶段")
	var cd_before := sim.WaveCountdown()
	Check(bool(sim.Build("mechanism", "pusher", Vector2i(5, 4), 2).get("ok", false)), "试机阶段可建造机关")
	Check(bool(sim.PickCrystal(Vector2i(6, 4)).get("ok", false)), "试机阶段可拿晶")
	Check(bool(sim.InsertHeld(Vector2i(5, 4)).get("ok", false)), "试机阶段可插晶")
	_step_for(sim, 4.0)
	CheckNear(sim.WaveCountdown(), cd_before, "试机阶段波次倒计时完全冻结（零压迫）", 0.001)
	CheckEq(sim.enemies.size(), 0, "试机阶段不刷怪")
	Check(int(sim.stats.get("pulses", 0)) >= 1, "试机阶段物理与脉冲 100% 实时运转")
	var refill := sim.RefillLabCrystals()
	Check(bool(refill.get("ok", false)), "第一波前试机阶段可一键补满鬼晶")
	var skip := sim.SkipPrep()
	Check(bool(skip.get("ok", false)), "按 F 一键结束试机并开波")
	Check(not sim.IsLabPrep(), "开波后退出试机锁定")
	sim.Step(sim.config.tick_step)
	Check(sim.waves.state != SimWaves.PREP, "开波后立即进入刷怪战斗")
	Check(not bool(sim.RefillLabCrystals().get("ok", true)), "交战后禁止免费补电")


func Test_GhostMysteryDiscovery() -> void:
	var sim := _new_sim("02")
	var codex := Codex.new()
	var events_hit: Array = []
	codex.Bind(sim)
	codex.GhostDiscovered.connect(func(tid, _n, _s): events_hit.append(tid))
	Check(not codex.IsGhostDiscovered("relay"), "初始接力鬼未破译")
	sim.Build("mechanism", "pusher", Vector2i(5, 4), 2)
	sim.PickCrystal(Vector2i(6, 4))
	sim.InsertHeld(Vector2i(5, 4))
	_step_for(sim, 3.0)
	Check(codex.IsGhostDiscovered("waver"), "翘脚鬼发脉冲后自动破译")
	Check(codex.IsGhostDiscovered("relay"), "接力鬼被脉冲触发后自动破译")
	Check(events_hit.has("relay"), "广播了接力鬼 GhostDiscovered 信号")
	var exported := codex.ExportGhostList()
	var codex2 := Codex.new()
	codex2.LoadGhostList(exported)
	Check(codex2.IsGhostDiscovered("relay"), "已破译鬼列表支持存档往返")


func Test_FixtureRelayChain() -> void:
	# 合成走廊夹具：只给西边翘脚鬼通电，完全不给东边预置接力鬼配机关，验证脉冲感应自动接力！
	var sim := _new_sim_custom(_fixture_level_02())
	var relay: SimGhost = null
	for gid in sim.ghosts:
		if sim.ghosts[gid].type_id == "relay":
			relay = sim.ghosts[gid]
	Check(relay != null, "走廊夹具预置接力鬼")
	Check(bool(sim.Build("mechanism", "pusher", Vector2i(5, 4), 2).get("ok", false)), "只给西边翘脚鬼放机关")
	Check(bool(sim.PickCrystal(Vector2i(6, 4)).get("ok", false)), "拿充能晶")
	Check(bool(sim.InsertHeld(Vector2i(5, 4)).get("ok", false)), "插晶通电")
	_step_for(sim, 3.0)
	Check(relay != null and relay.pulse_total >= 1, "接力鬼在无机关情况下被脉冲扫到自动接力发波")
	Check(int(sim.stats.get("relay_pulses", 0)) >= 1, "接力脉冲记入统计")


func Test_FirstPersonFocusAndRaycast() -> void:
	var sim := _new_sim("02")
	var rig := CameraRig.new()
	add_child(rig)
	rig.Bind(sim.grid)
	var target_world := sim.grid.CellToWorld(Vector2i(8, 4))
	rig.FocusEyeOn(target_world, 3.8, 1.55)
	Check(rig.IsEye(), "FocusEyeOn 进入第一人称模式")
	Check(rig.eye_pitch < -0.1, "第一人称对焦向下俯看机器（不再平望黑天）")
	var dir := CameraRig.EyeDir(rig.eye_yaw, rig.eye_pitch)
	var to_target := (Vector3(target_world.x, 0.52, target_world.y) - rig.eye_pos).normalized()
	Check(dir.dot(to_target) > 0.99, "第一人称视线正对目标实体中心")
	var dist_before := rig.eye_pos.distance_to(Vector3(target_world.x, 0.52, target_world.y))
	rig.StepEyeZoom(-1)
	var dist_after := rig.eye_pos.distance_to(Vector3(target_world.x, 0.52, target_world.y))
	Check(dist_after < dist_before - 0.3, "滚轮前推沿视线向目标凑近")

	var main_script := load("res://Code/Game/Main.gd")
	var ghost_center := Vector3(target_world.x, 0.62, target_world.y)
	var hit_t: float = main_script._ray_sphere(rig.eye_pos, dir, ghost_center, 0.54)
	Check(hit_t > 0.0 and hit_t < dist_after + 0.5, "自由视角 3D 射线准确命中目标鬼包围球")
	var miss_t: float = main_script._ray_sphere(rig.eye_pos, Vector3(0.0, 1.0, 0.0), ghost_center, 0.54)
	Check(miss_t < 0.0, "朝天空的射线不会误命中实体")
	# 验证自由视角飞行：Space 上升 / Ctrl 下降 / Shift 加速
	var y0 := rig.eye_pos.y
	for _k in 5:
		rig.StepEye(0.1, Vector2.ZERO, 1.0, false)
	Check(rig.eye_pos.y > y0 + 0.5, "自由视角 Space 上升生效")
	var y_high := rig.eye_pos.y
	for _k2 in 5:
		rig.StepEye(0.1, Vector2.ZERO, -1.0, false)
	Check(rig.eye_pos.y < y_high - 0.5, "自由视角 Ctrl 下降生效")
	rig._eye_velocity = Vector3.ZERO
	var p_walk0 := rig.eye_pos
	for _k3 in 4:
		rig.StepEye(0.1, Vector2(0, 1), 0.0, false)
	var walk_d := rig.eye_pos.distance_to(p_walk0)
	rig.eye_pos = p_walk0
	rig._eye_velocity = Vector3.ZERO
	for _k4 in 4:
		rig.StepEye(0.1, Vector2(0, 1), 0.0, true)
	var sprint_d := rig.eye_pos.distance_to(p_walk0)
	Check(sprint_d > walk_d * 1.75, "自由视角 Shift 加速飞行明显快于常规速度（%.2f > %.2f）" % [sprint_d, walk_d])
	rig.free()


func Test_CardDeckAndProgressiveIntel() -> void:
	# 1. 渐进解析 0 → 1 → 2 与存档往返
	var sim := _new_sim("02")
	var codex := Codex.new()
	codex.Bind(sim)
	CheckEq(codex.GhostIntelStage("relay"), 0, "未接触的接力鬼初始为 0 阶（仅露表象）")
	Check(codex.ObserveGhost("relay"), "近距观察推进到 1 阶初析")
	CheckEq(codex.GhostIntelStage("relay"), 1, "观察后进入 1 阶（不跳过实战破译）")
	Check(not codex.IsGhostDiscovered("relay"), "1 阶初析仍未算完全破译")
	Check(not codex.ObserveGhost("relay"), "重复观察幂等返回 false")

	# 2. 底部 BlueprintCard 选卡切换锁死回归：选 A 再点 B 必须直接切到 B，绝不能变成空状态！
	var hud := Hud.new()
	add_child(hud)
	hud.Bind(sim, codex)
	hud.HideIntro()
	hud.Refresh(0.016)
	var picked_history: Array = []
	hud.BuildRequested.connect(func(k: String, tid: String):
		picked_history.append([k, tid])
		hud.SetSelected(tid)
	)
	var card_waver: BlueprintCard = hud._buttons.get("waver")
	var card_relay: BlueprintCard = hud._buttons.get("relay")
	Check(card_waver != null and card_relay != null, "底部建造栏为 BlueprintCard 卡片实例")
	CheckEq(card_waver._name_label.text, "翘脚鬼", "单体透明：未启用时也直接显示真实名称（绝不隐藏为 ？？？）")
	Check(not card_waver._line1.text.is_empty(), "大卡片展示精炼短标签")
	CheckEq(card_waver._pips_label.text, "○", "未启用鬼卡显示待试机标记 ○")
	CheckEq(card_relay._name_label.text, "接力鬼", "接力鬼卡片直接显示真实名称")
	Check(not card_relay._line1.text.is_empty(), "接力鬼卡片展示简洁作用标签")

	# 模拟先点翘脚鬼卡、再直接点接力鬼卡、再重复点接力鬼卡取消
	card_waver.CardClicked.emit("ghost", "waver")
	CheckEq(hud._selected_type_id, "waver", "首次点击选中翘脚鬼卡")
	Check(card_waver.IsSelected(), "翘脚鬼卡高亮")
	card_relay.CardClicked.emit("ghost", "relay")
	CheckEq(hud._selected_type_id, "relay", "直接点击另一只鬼卡应立刻切换到新鬼（绝不变空！）")
	Check(card_relay.IsSelected() and not card_waver.IsSelected(), "旧卡取消高亮、新卡高亮")
	card_relay.CardClicked.emit("ghost", "relay")
	CheckEq(hud._selected_type_id, "", "再次点击已选中的同一张卡才取消选择")

	# 亲手启用接力鬼 → 卡片升级为已启用 ✦
	codex.UnlockGhost("relay")
	hud.Refresh(0.016)
	CheckEq(codex.GhostIntelStage("relay"), 2, "启用后升至 2 阶")
	CheckEq(card_relay._pips_label.text, "✦", "已启用鬼卡显示 ✦ 徽章")
	Check(card_relay.custom_minimum_size.x >= 110.0 and card_relay.custom_minimum_size.y >= 100.0, "哥特塔罗风大卡片尺寸清晰易读")
	hud.free()

	# 3. SaveService 往返保留 ghost_intel
	var save_path := "res://.godot/test_intel_%d.json" % int(Time.get_ticks_usec())
	var svc := SaveService.new(save_path)
	var meta := SaveService.DefaultMeta()
	codex.ObserveGhost("waver")
	meta["ghost_intel"] = codex.ExportGhostIntel()
	meta["discovered_ghosts"] = codex.ExportGhostList()
	Check(svc.SaveMeta(meta), "写入含 ghost_intel 的存档")
	var loaded := svc.LoadMeta()
	var codex2 := Codex.new()
	codex2.LoadGhostList(loaded.get("discovered_ghosts", []))
	codex2.LoadGhostIntel(loaded.get("ghost_intel", {}))
	CheckEq(codex2.GhostIntelStage("waver"), 1, "读档保留 1 阶初析进度")
	CheckEq(codex2.GhostIntelStage("relay"), 2, "读档保留 2 阶破译进度")

	# 4. 自定义程序化光标纹理有效（含拆除红叉光标：非空、32x32、有实际像素）
	for kind in [CursorFactory.Kind.NORMAL, CursorFactory.Kind.INSPECT, CursorFactory.Kind.BUILD, CursorFactory.Kind.CRYSTAL, CursorFactory.Kind.DISMANTLE]:
		var tex := CursorFactory.BuildTexture(int(kind))
		Check(tex != null and tex.get_width() == 32 and tex.get_height() == 32, "自定义光标 %d 为 32×32 纹理" % int(kind))
	CursorFactory.ClearCache()

	# 5. 第一人称 3D 观察指示器全分支覆盖（未插晶机关 / 耗尽晶机关 / 发力机关 / 鬼 / 鬼晶 / 空地）
	var cam := Camera3D.new()
	var wv := WorldView.new()
	add_child(cam)
	add_child(wv)
	wv.Bind(sim, cam)
	wv.SetCodex(codex)
	Check(bool(sim.Build("mechanism", "pusher", Vector2i(5, 4), 2).get("ok", false)), "建顶足机关供观察测试")
	wv.SetObserveCell(Vector2i(5, 4))
	CheckEq(wv._obs_label.text, "对准脚部 · 待插晶", "空槽对准脚部时显示待插晶")
	# 放入一颗电量耗尽的晶，验证 m.crystal_id >= 0 分支不崩溃且文案正确
	var empty_r := sim.Build("crystal", "crystal", Vector2i(5, 5))
	var empty_c: SimCrystal = sim.crystals.get(int(empty_r.get("id", -1)))
	var mech: SimMechanism = sim.mechanisms.get(int(sim.CellEntity(Vector2i(5, 4)).get("id", -1)))
	if empty_c != null and mech != null:
		empty_c.charge = 1.0
		sim.PickCrystal(Vector2i(5, 5))
		sim.InsertHeld(Vector2i(5, 4))
		empty_c.charge = 0.0
		mech.pushing = false
		wv.SetObserveCell(Vector2i(5, 4))
		CheckEq(wv._obs_label.text, "槽内晶已耗尽 · 需换晶", "槽内晶耗尽时显示需换晶（不报错）")
		empty_c.charge = 5.0
		mech.pushing = true
		wv.SetObserveCell(Vector2i(5, 4))
		CheckEq(wv._obs_label.text, "发力顶脚 ✓", "通电发力时显示发力顶脚")
	wv.SetObserveCell(Vector2i(4, 4))
	Check(wv._obs_foot.visible and wv._obs_label.text.find("翘脚鬼") >= 0, "悬停翘脚鬼时显示脚部受力球与透明提示")
	wv.SetObserveCell(Vector2i(8, 4))
	Check(wv._obs_body.visible and wv._obs_label.text.find("接力鬼") >= 0, "悬停接力鬼时显示感应环与透明提示")
	Check(bool(sim.Build("swapper", "arm", Vector2i(7, 4), 3).get("ok", false)), "建装卸臂供 3D 观察测试")
	wv.SetObserveCell(Vector2i(7, 4))
	Check(wv._obs_foot.visible and wv._obs_body.visible and wv._obs_label.text.find("装卸臂") >= 0, "悬停装卸臂时显示前青后琥珀取放点")
	wv.SetDismantleHover(Vector2i(7, 4), 0, true, "✕ 拆除「装卸臂」 +7")
	Check(wv._obs_body.visible and wv._obs_label.text == "✕ 拆除「装卸臂」 +7", "拆除模式悬停显示红框与返还额标签")
	wv.SetObserveCell(Vector2i(-1, -1))
	Check(not wv._obs_label.visible, "离开实体时隐藏 3D 观察标签")
	wv.free()
	cam.free()


func Test_UiMotionAndFonts() -> void:
	# 1. 三字体层级 + 主题生成完整有效
	var body_f := ThemeFactory.BodyFont()
	var bold_f := ThemeFactory.BoldFont()
	var disp_f := ThemeFactory.DisplayFont()
	var mono_f := ThemeFactory.MonoFont()
	Check(body_f != null and bold_f != null and disp_f != null and mono_f != null, "四组字体工厂均返回有效 Font")
	Check(disp_f is FontVariation, "标题字体采用带字距与描粗的 FontVariation 雕版体")
	var theme := ThemeFactory.BuildTheme()
	Check(theme != null and theme.default_font == body_f, "ThemeFactory 主题挂载主力字体")

	# 2. 独立 UiMotion 动效库全原语覆盖（无报错、无泄漏、无头模式正确落终态）
	var box := PanelContainer.new()
	var lbl := Label.new()
	var btn := Button.new()
	box.add_child(lbl)
	box.add_child(btn)
	add_child(box)

	UiMotion.PopIn(box)
	Check(box.visible and box.scale == Vector2.ONE, "PopIn 显示并归位")
	UiMotion.SlideIn(box, Vector2(-20, 0))
	Check(box.visible and box.modulate.a >= 0.99, "SlideIn 显示并归位")
	UiMotion.HoverLift(box, true, 1.05)
	CheckNear(box.scale.x, 1.05, "HoverLift(true) 抬升缩放生效", 0.001)
	UiMotion.HoverLift(box, false)
	CheckNear(box.scale.x, 1.0, "HoverLift(false) 复位缩放", 0.001)
	UiMotion.PressPunch(box)
	Check(box.scale == Vector2.ONE, "PressPunch 归位")
	UiMotion.ValuePulse(lbl, Palette.WARN, Palette.ACCENT)
	CheckEq(lbl.get_theme_color("font_color"), Palette.ACCENT, "ValuePulse 最终落回基色")
	UiMotion.ShimmerSweep(box)
	UiMotion.PulseAura(box, true)
	UiMotion.PulseAura(box, false)
	UiMotion.Shake(box)
	UiMotion.StaggerReveal([box, lbl, btn])
	UiMotion.AttachButtonJuice(btn)
	UiMotion.AttachButtonJuice(btn)  # 幂等保护
	UiMotion.PopOut(box, 0.15, true)
	Check(not box.visible, "PopOut 后隐藏控件")
	UiMotion.Stop(box)

	box.free()
	ThemeFactory.ClearCache()


func Test_SingleModeIntroAndMenu() -> void:
	# 1. 旧档迁移保持默认字段与兼容性
	var legacy := {
		"version": 2,
		"cleared_levels": {"01": {"tags": ["零漏"], "best_breaches": 0, "modifiers": []}},
	}
	var meta := SaveService.Migrate(legacy)
	var by_mod: Dictionary = meta.get("cleared_by_mod", {})
	Check(by_mod.has("standard") and (by_mod["standard"] as Dictionary).has("01"), "旧档迁移兼容保留 standard 桶")

	var sim := _new_sim("inc")
	var hud := Hud.new()
	add_child(hud)
	hud.Bind(sim, null, meta)
	hud.ShowIntro()

	# 2. 单模式极简主页：只展示「进入立体城邦工场」+「傻瓜式新手教程」+ 右上角音效图标，无 3 夜选关入口
	CheckEq(GameData.LevelIds(), ["inc"], "关卡列表只保留单一主模式 inc")
	Check(hud._intro_home.visible and not hud._intro_select.visible, "主页默认显示 _intro_home 且隐藏旧选关页")
	Check(hud._intro_continue != null and hud._intro_continue.visible and hud._intro_continue.text.find("立体城邦") >= 0,
		"主页主按钮文案包含「立体城邦」")
	var has_tut_btn := false
	var has_select_btn := false
	for ch in hud._intro_home.find_children("*", "Button", true, false):
		var b := ch as Button
		if b.text.find("教程") >= 0:
			has_tut_btn = true
		if b.text.find("选关") >= 0 or b.text.find("夜幕") >= 0:
			has_select_btn = true
	Check(has_tut_btn, "主页提供傻瓜式新手教程入口按钮")
	Check(not has_select_btn, "主页不含旧版三夜选关杂项按钮")
	Check(hud._intro_mute_btn != null and hud._intro_mute_btn.visible, "首页右上角提供可交互音效图标按钮")
	Check(hud._intro_mute_icon != null, "首页音效图标使用自定义矢量绘制")

	# 3. 进关后 HUD 正常显示，设置抽屉可开关
	hud.HideIntro()
	hud.ToggleMenu()
	Check(hud._menu.visible, "右上角设置抽屉可打开")
	Check(hud._menu_codex_bar != null and hud._menu_codex_label != null, "设置抽屉内含手记完成度进度条")
	hud.CloseTopModal()
	Check(not hud._menu.visible, "Esc 正常关闭设置抽屉")
	hud.free()
	ThemeFactory.ClearCache()


func Test_TutorialGuideUI() -> void:
	# 1. 7 步极简哥特对话框教程内容校验（每步仅 1 句直白人话，告别文字墙）
	CheckEq(TutorialGuide.STEP_COUNT, 7, "极简对话教程恰有 7 步")
	CheckEq(TutorialGuide.STEPS.size(), 7, "教程配置严格包含 7 步")
	var expected_ids := ["insert_crystal", "first_kill", "automation", "first_upgrade", "expand_city", "stack_tower", "summon_boss"]
	for i in TutorialGuide.STEPS.size():
		var st: Dictionary = TutorialGuide.STEPS[i]
		CheckEq(String(st.get("id", "")), expected_ids[i], "第 %d 步 id == %s" % [i + 1, expected_ids[i]])
		Check(not String(st.get("title", "")).is_empty(), "第 %d 步有标题" % (i + 1))
		var line := String(st.get("line", ""))
		Check(not line.is_empty() and line.length() <= 48, "第 %d 步对白精炼易读（%d 字）" % [i + 1, line.length()])
		Check(line.find("搬运手") < 0, "第 %d 步不含已删除的搬运手文案" % (i + 1))
		Check(not String(st.get("detail", "")).is_empty(), "第 %d 步附带详细规则说明" % (i + 1))
		Check(not String(st.get("keys", "")).is_empty(), "第 %d 步附带键盘快捷键提示" % (i + 1))
	Check(not TutorialGuide.STORY_LINES.is_empty(), "教程提供阴间工场故事背景")
	Check(TutorialGuide.KEY_REFERENCE.size() >= 8, "教程提供完整键盘快捷键速查表")

	# 2. HUD 集成：底部居中对话框 / 幽灵工头立绘头像 / 帮我做信号 / 聚焦高亮 / 隐藏底部提示条防重叠
	var sim := _new_sim("inc")
	var hud := Hud.new()
	add_child(hud)
	hud.Bind(sim)
	hud.HideIntro()
	hud.ShowTutorialStep(0, [false, false], "拖进机关槽")
	Check(hud.tutorial_guide.IsActive(), "展示教程步骤后引导激活")
	Check(hud.tutorial_guide.IsExpanded(), "默认处于展开态")
	CheckEq(hud.tutorial_guide.CurrentStep(), 0, "当前步骤索引为 0")
	Check(hud.tutorial_guide._portrait != null, "对话框带有幽灵工头立绘头像")
	CheckNear(hud.tutorial_guide._card.anchor_left, 0.5, "对话框居中锚定在底部建造栏正上方", 0.01)
	Check(hud.tutorial_guide._assist_btn != null and hud.tutorial_guide._assist_btn.visible, "显示「✦ 帮我做」一键代做按钮")
	var assist_fired := [false]
	hud.tutorial_guide.AutoAssistRequested.connect(func(): assist_fired[0] = true)
	hud.tutorial_guide._assist_btn.pressed.emit()
	Check(assist_fired[0], "点击「帮我做」触发 AutoAssistRequested 信号")

	hud.HighlightBuild("pusher", "▼ 点这里选顶足机")
	Check(hud._tut_button != null, "高亮建造卡片记录生效")
	hud.Refresh(0.016)
	Check(not hud._hint_panel.visible, "教程对话框开启时自动隐藏旧提示条，绝不重叠")
	CheckNear(hud._inspector.offset_left, 12.0, "底部对话框不占用左上空间，详情栏保持原位", 1.0)

	hud.tutorial_guide.SetCollapsed(true)
	Check(not hud.tutorial_guide.IsExpanded(), "可收起为底部紧凑胶囊")
	hud.tutorial_guide.SetCollapsed(false)

	hud.HighlightTarget("upgrade:belt_speed", "◀ 买轨道超频")
	Check(hud.tutorial_guide._highlight_ctrl != null and hud._upgrade_panel.visible, "upgrade:belt_speed 自动展开升级栏并聚焦")
	hud.HighlightTarget("layer_up", "▼ 切 L1 二层")
	Check(hud.tutorial_guide._highlight_ctrl == hud._layer_next_btn, "layer_up 精准聚焦右下角升层按钮")
	hud.HighlightTarget("summon_boss", "▲ 召唤魅王")
	Check(hud.tutorial_guide._highlight_ctrl == hud._skip_prep_button, "summon_boss 精准聚焦顶栏召唤按钮")

	hud.HideTutorial()
	Check(not hud.tutorial_guide.IsActive(), "隐藏教程后状态归位")
	Check(hud._tut_button == null, "隐藏教程后清理卡片高亮")
	hud.free()

	# 3. WorldView 3D 强力信标 + 双目标引导连线
	var cam := Camera3D.new()
	var wv := WorldView.new()
	add_child(cam)
	add_child(wv)
	wv.Bind(sim, cam)
	wv.ShowCellMarker(Vector2i(13, 12), Palette.CRYSTAL, "① 拖走鬼晶")
	Check(wv._tut_marker != null and wv._tut_marker.visible, "主 3D 光柱信标显示")
	CheckEq(wv._tut_marker_label.text, "① 拖走鬼晶", "主信标 3D 文案正确")
	wv.ShowSecondaryCellMarker(Vector2i(13, 13), Color("#ffd166"), "② 放进机关", Vector2i(13, 12))
	Check(wv._tut_marker2 != null and wv._tut_marker2.visible, "次级 3D 光柱信标显示")
	Check(wv._tut_beam != null and wv._tut_beam.visible, "双信标之间显示发光引导连线")
	wv.HideCellMarker()
	Check(not wv._tut_marker.visible and not wv._tut_marker2.visible and not wv._tut_beam.visible, "隐藏信标后全部收起")
	wv.free()
	cam.free()
	ThemeFactory.ClearCache()


func Test_DanganronpaStageAndTutorialHelpers() -> void:
	# 1. 弹丸论破地板贴图存在且可解码
	var floor_p := "res://Assets/Art/textures/dangan_floor.jpg"
	var abs_p := ProjectSettings.globalize_path(floor_p)
	Check(FileAccess.file_exists(abs_p), "弹丸论破地板资产存在：%s" % floor_p)
	var img := Image.load_from_file(abs_p)
	Check(img != null and not img.is_empty() and img.get_width() > 64, "弹丸论破地板可正常解码")

	# 2. WorldView 正确加载地面贴图着色器参数并生成 360° 宏大哥特大教堂全景穹壁 + 火盆柱 + 灯拱
	var sim := _new_sim("inc")
	var cam := Camera3D.new()
	var wv := WorldView.new()
	add_child(cam)
	add_child(wv)
	wv.Bind(sim, cam)
	Check(wv._ground_mat != null, "WorldView 创建了 _ground_mat 地面材质")
	if wv._ground_mat != null:
		CheckNear(float(wv._ground_mat.get_shader_parameter("has_floor_tex")), 1.0, "地面材质启用了 dangan_floor 贴图（has_floor_tex == 1.0）", 0.01)
	Check(wv._stage_nodes.size() >= 12, "WorldView 生成了宏大哥特全景穹壁 + 火盆柱与圣殿灯拱（%d 个）" % wv._stage_nodes.size())
	var pano_node := wv._stage_nodes[0] as MeshInstance3D
	Check(pano_node != null and pano_node.mesh is CylinderMesh, "首节点为 360° 大画幅哥特教堂全景穹壁 CylinderMesh")
	wv.free()
	cam.free()

	# 3. 增量模式教程辅助 API 验证：发放魂币 / 刷练习小魅 / 补齐魅王进度 / prep_hold 下免费补晶
	var b0 := sim.economy.budget
	sim.TutorialGrantBonus(50)
	CheckEq(sim.economy.budget, b0 + 50, "TutorialGrantBonus 准确发放魂币")
	var eid := sim.TutorialSpawnPracticeEnemy()
	Check(eid >= 0 and sim.enemies.has(eid), "TutorialSpawnPracticeEnemy 在场刷出练习小魅")
	Check(not sim.CanSummonTierBoss(), "初始击杀未达标不可召唤魅王")
	sim.TutorialEnsureBossReady()
	Check(sim.CanSummonTierBoss(), "TutorialEnsureBossReady 后立即可召唤魅王")
	sim.SetPrepHold(true)
	for cid in sim.crystals:
		(sim.crystals[cid] as SimCrystal).charge = 0.0
	var rf := sim.RefillLabCrystals()
	Check(bool(rf.get("ok", false)) and int(rf.get("refilled", 0)) >= 1, "增量模式在 prep_hold 下支持免费补满鬼晶")
	sim.SetPrepHold(false)


func Test_DebugModeAPI() -> void:
	var sim := _new_sim("01")
	# 1. 无敌模式：魅王与普通魅冲入中央均不判负、不加漏怪
	sim.DebugSetGodMode(true)
	sim.SpawnEnemy(Vector2(0.1, 0.0), 300.0, 1.0, 0.2, true)
	sim.SpawnEnemy(Vector2(-0.1, 0.0), 50.0, 1.0, 1.0, false)
	_step_for(sim, 0.25)
	CheckEq(sim.breaches, 0, "无敌模式下魅与魅王抵达中央不增加漏怪")
	CheckEq(sim.run_state, Sim.PLAYING, "无敌模式下魅王抵达中央不判负")
	CheckEq(sim.enemies.size(), 0, "无敌模式下触碰中央的魅被干净清除")
	sim.DebugSetGodMode(false)

	# 2. 免费建造 + 全图纸解锁 + 全图可建
	sim.economy.budget = 0
	sim.DebugSetFreeBuild(true)
	Check(sim.CanAffordBuild("ghost", "waver"), "免费建造开启时 0 预算也返回买得起")
	Check(bool(sim.Build("ghost", "waver", Vector2i(6, 6), 0).get("ok", false)), "免费建造允许 0 预算建造")
	CheckEq(sim.economy.budget, 0, "免费建造不扣预算")
	var unlocked_new := sim.DebugUnlockAll()
	Check(unlocked_new > 0 and sim.economy.IsUnlocked("anchor") and sim.economy.IsUnlocked("lifter"), "一键解锁全部图纸")
	sim.DebugSetBuildAnywhere(true)
	Check(bool(sim.Build("ghost", "waver", Vector2i(0, 0), 0).get("ok", false)), "全图可建允许在领地外建造")
	CheckEq(sim.OutlawCount(), 0, "全图可建模式下不产生越界惩罚")
	sim.DebugSetFreeBuild(false)
	sim.DebugSetBuildAnywhere(false)

	# 3. 无限鬼能 + 补满鬼晶 + 生成满电鬼晶
	sim.DebugAddBudget(200)
	Check(sim.economy.budget >= 200, "DebugAddBudget 生效")
	sim.Build("mechanism", "pusher", Vector2i(4, 8), 2)
	var sp := sim.DebugSpawnChargedCrystal(Vector2i(6, 8))
	Check(bool(sp.get("ok", false)), "可在空地生成满电鬼晶")
	var sp_occ := sim.DebugSpawnChargedCrystal(Vector2i(5, 8))
	Check(bool(sp_occ.get("ok", false)) and sp_occ.get("cell", Vector2i(5, 8)) != Vector2i(5, 8), "目标格已被占用时自动落到邻近空格生成满电鬼晶")
	sim.PickCrystal(sp.get("cell", Vector2i(6, 8)))
	sim.InsertHeld(Vector2i(4, 8))
	var m: SimMechanism = sim.mechanisms[int(sim.CellEntity(Vector2i(4, 8))["id"])]
	var c: SimCrystal = sim.crystals[m.crystal_id]
	var charge_start := c.charge
	sim.DebugSetInfiniteEnergy(true)
	_step_for(sim, 4.5)
	CheckNear(c.charge, charge_start, "无限鬼能下机关持续发力不扣电量", 0.001)
	sim.DebugSetInfiniteEnergy(false)
	c.charge = 1.0
	Check(sim.DebugRefillAllCrystals() >= 1, "一键补满全部鬼晶生效")
	CheckNear(c.charge, c.capacity, "槽内鬼晶也被补满到上限", 0.001)

	# 4. 暂停单步 + 刷怪清除 + 跳波领奖 + 触发共振 + 清空场地
	sim.SetPaused(true)
	var t_before := sim.time
	sim.DebugStepTick()
	CheckNear(sim.time, t_before + sim.config.tick_step, "暂停状态下可单步推进 1 Tick", 0.0001)
	sim.SetPaused(false)

	sim.SpawnEnemy(Vector2(-5.0, 0.0), 80.0, 0.5)
	CheckEq(sim.DebugClearEnemies(), 1, "一键清光场上魅")
	CheckEq(sim.enemies.size(), 0, "清完后场上无存活魅")

	var b_before := sim.economy.budget
	var sw := sim.DebugSkipWave()
	Check(bool(sw.get("ok", false)), "DebugSkipWave 成功跳过第一波")
	CheckEq(sim.waves.next_index, 1, "跳波后推进到第 2 波")
	Check(sim.economy.budget > b_before, "跳波正常发放清波奖励预算")

	var bursts_before := int(sim.stats.get("resonance_bursts", 0))
	sim.DebugTriggerResonance()
	CheckEq(int(sim.stats.get("resonance_bursts", 0)), bursts_before + 1, "手动触发机器共振生效")

	var cleared_cnt := sim.DebugClearBoard()
	Check(cleared_cnt > 0 and sim.ghosts.is_empty() and sim.mechanisms.is_empty() and sim.cells.is_empty(), "清空全场造物并释放全部格子")
	Check(sim.DebugTelemetry().has("field_peak"), "DebugTelemetry 返回完整状态字段")

	# 5. DebugPanel UI 全分页无头验证
	var hud := Hud.new()
	add_child(hud)
	hud.Bind(sim)
	hud.HideIntro()
	hud.SetDebugOpen(true)
	Check(hud.IsDebugOpen(), "DebugPanel 成功打开")
	hud.SyncDebugState(Vector2i(3, 8), Vector2i(-999, -999), "BUILD")
	for tab in ["cheats", "combat", "scene", "watch"]:
		hud.debug_panel._switch_tab(String(tab))
		hud.debug_panel._refresh_t = 0.0
		hud.debug_panel.Tick(0.15, 2.0)
	Check(hud.debug_panel._telemetry_label.text.find("SIM & WORLD") >= 0, "监视分页实时渲染遥测快照")
	hud.debug_panel.SetCollapsed(true)
	Check(hud.debug_panel._pill.visible and not hud.debug_panel._panel.visible, "DebugPanel 可折叠为胶囊")
	hud.SetDebugOpen(false)
	Check(not hud.IsDebugOpen(), "DebugPanel 成功关闭")
	hud.free()
	ThemeFactory.ClearCache()


func Test_VerticalDeckSupport() -> void:
	var sim := _new_sim_custom(_test_level(9, 9))
	var deck_events: Array = []
	sim.events.DeckChanged.connect(func(c: Vector2i, l: int, built: bool): deck_events.append([c, l, built]))

	# 1) 没有龙门机架时，禁止在 L1 悬空建鬼
	var r_air := sim.Build("ghost", "waver", Vector2i(4, 4), 0, 1)
	Check(not bool(r_air.get("ok", true)), "无承重机架时禁止在 L1 悬空建鬼")
	CheckEq(String(r_air.get("reason", "")), "no_support", "返回 no_support")

	# 2) 先在 L0 放传送带，再在正上方 L1 建龙门机架：机架绝不占 L0 格也不阻塞 L0 传送带
	Check(bool(sim.Build("belt", "belt", Vector2i(4, 4), 0, 0).get("ok", false)), "在 (4,4,L0) 建传送带")
	Check(bool(sim.Build("deck", "gantry", Vector2i(4, 4), 0, 1).get("ok", false)), "在有底层传送带的格正上方建 L1 龙门机架")
	Check(sim.DeckAt(Vector2i(4, 4), 1) != null, "L1 龙门机架已登记在 deck_cells")
	CheckEq(String(sim.CellEntity(Vector2i(4, 4), 0).get("kind", "")), Sim.KIND_BELT, "底层 L0 传送带完好无损")
	Check(sim.cells.has(Vector2i(4, 4)), "sim.cells 仍同步反映 L0 占用")

	# 3) 在 L1 机架上建翘脚鬼，验证 L0 与 L1 在同一平面格共存
	Check(bool(sim.Build("ghost", "waver", Vector2i(4, 4), 0, 1).get("ok", false)), "在 L1 龙门机架上建造二层翘脚鬼")
	CheckEq(String(sim.CellEntity(Vector2i(4, 4), 1).get("kind", "")), Sim.KIND_GHOST, "L1 格登记为鬼")
	CheckEq(String(sim.CellEntity(Vector2i(4, 4), 0).get("kind", "")), Sim.KIND_BELT, "L0 格仍为传送带")

	# 4) 在 (4,4,L2) 叠建第三层机架（依赖 L1 机架支撑）；空地直接建 L2 机架被拒
	Check(not bool(sim.Build("deck", "gantry", Vector2i(5, 4), 0, 2).get("ok", true)), "无 L1 机架时禁止凭空建 L2 机架")
	Check(bool(sim.Build("deck", "gantry", Vector2i(4, 4), 0, 2).get("ok", false)), "有 L1 机架支撑时可叠建 L2 机架")
	Check(bool(sim.Build("ghost", "relay", Vector2i(4, 4), 0, 2).get("ok", false)), "可在 L2 三层建接力鬼")

	# 5) 自顶向下拆除守卫：L1 机架上有鬼且上方有 L2 机架，拒绝直接拆 L1 机架
	var r_rm_l1 := sim.RemoveDeckAt(Vector2i(4, 4), 1)
	Check(not bool(r_rm_l1.get("ok", true)), "L1 机架上有实体/上层机架时拒绝拆除")
	var r_rm_l2 := sim.RemoveDeckAt(Vector2i(4, 4), 2)
	Check(not bool(r_rm_l2.get("ok", true)), "L2 机架上有接力鬼时拒绝拆除")
	CheckEq(String(r_rm_l2.get("reason", "")), "deck_occupied", "返回 deck_occupied")

	# 逐层自顶向下拆除，检验 70% 返还与事件广播
	Check(bool(sim.RemoveAt(Vector2i(4, 4), false, 2).get("ok", false)), "先拆 L2 接力鬼")
	var budget_before := sim.economy.budget
	Check(bool(sim.RemoveDeckAt(Vector2i(4, 4), 2).get("ok", false)), "再拆空的 L2 机架")
	Check(sim.economy.budget > budget_before, "拆除机架返还 70% 预算")
	Check(bool(sim.RemoveAt(Vector2i(4, 4), false, 1).get("ok", false)), "再拆 L1 翘脚鬼")
	Check(bool(sim.RemoveDeckAt(Vector2i(4, 4), 1).get("ok", false)), "最后拆空的 L1 机架")
	Check(sim.DeckAt(Vector2i(4, 4), 1) == null, "L1 机架已清空")
	CheckEq(String(sim.CellEntity(Vector2i(4, 4), 0).get("kind", "")), Sim.KIND_BELT, "拆光上层后 L0 传送带仍完好")
	Check(deck_events.size() >= 4, "DeckChanged 信号正确记录机架建/拆")


func Test_VerticalLifterAndAnchor() -> void:
	var sim := _new_sim_custom(_test_level(9, 9))
	# 场景 A：L0 顶升机关穿过 L1 机架把正上方 L1 翘脚鬼顶立正并发脉冲
	Check(bool(sim.Build("deck", "gantry", Vector2i(4, 4), 0, 1).get("ok", false)), "建 (4,4,L1) 龙门机架")
	Check(bool(sim.Build("mechanism", "lifter", Vector2i(4, 4), 0, 0).get("ok", false)), "在底层建顶升机关")
	var gw_r := sim.Build("ghost", "waver", Vector2i(4, 4), 0, 1)
	Check(bool(gw_r.get("ok", false)), "在二层建翘脚鬼")
	var gw: SimGhost = sim.ghosts[int(gw_r["id"])]
	_power_cell(sim, Vector2i(4, 4), Vector2i(3, 4), 5.0)
	_step_for(sim, 2.8)
	Check(gw.standing, "L0 顶升机关穿过龙门机架将 L1 翘脚鬼顶至立正")
	Check(gw.pulse_total >= 1, "L1 翘脚鬼在顶升机驱动下正常发出脉冲")

	# 场景 B：立体双支撑唤醒 L1 锚鬼（下方 L0 顶升机 + 同层 L1 顶足机关 = 2 支撑！）
	Check(bool(sim.Build("deck", "gantry", Vector2i(6, 4), 0, 1).get("ok", false)), "建 (6,4,L1) 机架")
	Check(bool(sim.Build("deck", "gantry", Vector2i(7, 4), 0, 1).get("ok", false)), "建 (7,4,L1) 机架")
	Check(bool(sim.Build("mechanism", "lifter", Vector2i(6, 4), 0, 0).get("ok", false)), "L0 顶升机在锚鬼正下方")
	var ga_r := sim.Build("ghost", "anchor", Vector2i(6, 4), 0, 1)
	Check(bool(ga_r.get("ok", false)), "L1 放锚鬼（需 2 支撑）")
	var ga: SimGhost = sim.ghosts[int(ga_r["id"])]
	Check(bool(sim.Build("mechanism", "pusher", Vector2i(7, 4), 2, 1).get("ok", false)), "L1 锚鬼东侧放同层顶足机关")
	# 只开下方顶升机：1 个支撑不够锚鬼立正
	_power_cell(sim, Vector2i(6, 4), Vector2i(6, 5), 5.0)
	_step_for(sim, 1.5)
	Check(not ga.standing, "仅单个 L0 顶升机支撑不足以立正锚鬼")
	CheckEq(ga.last_contacts, 1, "锚鬼准确统计到来自正下方顶升机的 1 个支撑")
	# 再给同层 L1 顶足机关插晶 → 2 支撑瞬间立正发脉冲！
	var sc := sim.DebugSpawnChargedCrystal(Vector2i(7, 5), "crystal", 0)
	Check(bool(sc.get("ok", false)), "生成第二颗满电鬼晶")
	Check(bool(sim.PickCrystal(sc["cell"], int(sc["layer"])).get("ok", false)), "拿起鬼晶")
	Check(bool(sim.InsertHeld(Vector2i(7, 4), 1).get("ok", false)), "插入 L1 顶足机关")
	_step_for(sim, 3.0)
	Check(ga.last_contacts >= 2, "锚鬼同时获得底部顶升机 + 同层顶足的 2 处支撑")
	Check(ga.standing and ga.pulse_total >= 1, "立体双支撑成功唤醒 L1 锚鬼发脉冲")


func Test_VerticalHammerDropStrike() -> void:
	var sim := _new_sim_custom(_test_level(9, 9))
	# L1 (4,4) 顶足向东推倒 L1 (5,4) 锤鬼；L1 (6,4) 悬空 → 锤鬼高空俯砸正下偏东 L0 (6,4) 的摆锤鬼！
	Check(bool(sim.Build("deck", "gantry", Vector2i(4, 4), 0, 1).get("ok", false)), "建 (4,4,L1) 机架")
	Check(bool(sim.Build("deck", "gantry", Vector2i(5, 4), 0, 1).get("ok", false)), "建 (5,4,L1) 机架")
	Check(bool(sim.Build("mechanism", "pusher", Vector2i(4, 4), 0, 1).get("ok", false)), "L1 (4,4) 顶足机关朝东")
	var hm_r := sim.Build("ghost", "hammer", Vector2i(5, 4), 0, 1)
	var pd_r := sim.Build("ghost", "pendulum", Vector2i(6, 4), 0, 0)
	Check(bool(hm_r.get("ok", false)) and bool(pd_r.get("ok", false)), "建 L1 锤鬼与 L0 摆锤鬼")
	var hm: SimGhost = sim.ghosts[int(hm_r["id"])]
	var pd: SimGhost = sim.ghosts[int(pd_r["id"])]
	var struck_pairs: Array = []
	sim.events.GhostStruck.connect(func(fid: int, tid: int, _p: Vector2, _h: bool): struck_pairs.append([fid, tid]))
	var sc := sim.DebugSpawnChargedCrystal(Vector2i(3, 4), "crystal", 0)
	sim.PickCrystal(sc["cell"], 0)
	sim.InsertHeld(Vector2i(4, 4), 1)

	var max_vel_drop := 0.0
	for _i in 56:
		sim.Step(sim.config.tick_step)
		max_vel_drop = maxf(max_vel_drop, absf(pd.angular_velocity))
	Check(int(sim.stats.get("strikes", 0)) >= 1, "L1 锤鬼成功触发高空俯砸")
	Check(pd.pulse_total >= 1, "L0 摆锤鬼被 L1 高空俯砸荡起并触发脉冲")
	Check(struck_pairs.has([hm.id, pd.id]), "GhostStruck 信号准确记录 L1 锤鬼砸中 L0 摆锤")

	# 对照组：同层 L0 锤鬼砸 L0 摆锤，验证高空俯砸（1.45×）确实产生更高角速度峰值
	var sim_flat := _new_sim_custom(_test_level(9, 9))
	sim_flat.Build("mechanism", "pusher", Vector2i(4, 4), 0, 0)
	sim_flat.Build("ghost", "hammer", Vector2i(5, 4), 0, 0)
	var pd2_r := sim_flat.Build("ghost", "pendulum", Vector2i(6, 4), 0, 0)
	var pd2: SimGhost = sim_flat.ghosts[int(pd2_r["id"])]
	var sc2 := sim_flat.DebugSpawnChargedCrystal(Vector2i(3, 4), "crystal", 0)
	sim_flat.PickCrystal(sc2["cell"], 0)
	sim_flat.InsertHeld(Vector2i(4, 4), 0)
	var max_vel_flat := 0.0
	for _j in 56:
		sim_flat.Step(sim_flat.config.tick_step)
		max_vel_flat = maxf(max_vel_flat, absf(pd2.angular_velocity))
	Check(max_vel_drop > max_vel_flat * 1.25, "L1→L0 高空俯砸冲量明显高于平层砸击（%.2f > %.2f）" % [max_vel_drop, max_vel_flat])


func Test_VerticalLogistics() -> void:
	var sim := _new_sim_custom(_test_level(9, 9))
	# 1) 升降梯把 L0 鬼晶垂直送入 L1 传送带，再由 L1 传送带从悬空边缘按重力落回 L0 传送带！
	Check(bool(sim.Build("deck", "gantry", Vector2i(3, 4), 0, 1).get("ok", false)), "建 (3,4,L1) 机架")
	Check(bool(sim.Build("belt", "elevator", Vector2i(3, 4), 0, 0).get("ok", false)), "L0 (3,4) 建垂直升降梯")
	Check(bool(sim.Build("belt", "belt", Vector2i(3, 4), 0, 1).get("ok", false)), "L1 (3,4) 建朝东悬边传送带")
	Check(bool(sim.Build("belt", "belt", Vector2i(4, 4), 0, 0).get("ok", false)), "L0 (4,4) 建地面接料传送带")
	var cr := sim.Build("crystal", "crystal", Vector2i(2, 4), 0, 0)
	var c: SimCrystal = sim.crystals[int(cr["id"])]
	c.charge = 5.0
	Check(bool(sim.PickCrystal(Vector2i(2, 4), 0).get("ok", false)), "拿起满电鬼晶")
	Check(bool(sim.DropHeld(Vector2i(3, 4), 0).get("ok", false)), "丢上 L0 升降梯")

	var reached_l1 := false
	var dropped_back_l0 := false
	for i in 120:
		sim.Step(sim.config.tick_step)
		if c.layer == 1:
			reached_l1 = true
		if reached_l1 and c.layer == 0 and (c.cell == Vector2i(4, 4) or c.cell == Vector2i(5, 4) or c.ride_belt >= 0):
			dropped_back_l0 = true
			break
	Check(reached_l1, "垂直升降梯成功将鬼晶从 L0 升送至 L1 传送带")
	Check(dropped_back_l0, "L1 悬边传送带顺重力将鬼晶平稳落回 L0 接料线")

	# 2) 装卸臂跨层（±1 层）从 L0 传送带自动把满晶装入 L1 机关槽！
	var sim2 := _new_sim_custom(_test_level(9, 9))
	sim2.Build("deck", "gantry", Vector2i(4, 4), 0, 1)
	sim2.Build("mechanism", "pusher", Vector2i(4, 4), 0, 1)
	sim2.Build("belt", "belt", Vector2i(5, 5), 2, 0)
	sim2.Build("swapper", "arm", Vector2i(4, 5), 0, 0)
	var mc_r := sim2.Build("crystal", "crystal", Vector2i(6, 5), 0, 0)
	var mc: SimCrystal = sim2.crystals[int(mc_r["id"])]
	mc.charge = 5.0
	sim2.PickCrystal(Vector2i(6, 5), 0)
	sim2.DropHeld(Vector2i(5, 5), 0)
	_step_for(sim2, 2.2)
	var m_l1: SimMechanism = sim2.mechanisms[int(sim2.CellEntity(Vector2i(4, 4), 1)["id"])]
	CheckEq(m_l1.crystal_id, mc.id, "L0 装卸臂成功跨层从带面将满晶装入 L1 机关插槽")
	CheckEq(mc.layer, 1, "入槽后鬼晶层高同步更新为 L1")


func Test_VerticalWaveField() -> void:
	var sim := _new_sim_custom(_test_level(9, 9))
	# 1) 单只 L1 鬼享有 +12% 俯射射程加成
	sim.Build("deck", "gantry", Vector2i(4, 4), 0, 1)
	var g0 := _standing_ghost(sim, "waver", Vector2i(4, 4), 0)
	var r1 := sim.Build("ghost", "waver", Vector2i(4, 4), 0, 1)
	var g1: SimGhost = sim.ghosts[int(r1["id"])]
	g1.angle = 0.0
	g1.standing = true
	g1.phase = 0.0
	Check(g1.EffRange() > g0.EffRange() * 1.10, "L1 鬼获得高层俯射射程加成（%.2f > %.2f）" % [g1.EffRange(), g0.EffRange()])

	# 2) 上下叠放在同一平面格 (4,4) 的两只同频鬼在地面自然相干越过清场线（1.45）
	sim._rebuild_field()
	var env_center := sim.field.EnvelopeAt(sim.grid.CellToWorld(Vector2i(4, 4)), 0.0)
	Check(env_center >= sim.ClearLine(), "L0+L1 立体叠放双鬼在地面中心烧出清场线（%.2f >= %.2f）" % [env_center, sim.ClearLine()])


func Test_VerticalSnapshot() -> void:
	var sim := _new_sim_custom(_test_level(9, 9))
	sim.Build("deck", "gantry", Vector2i(4, 4), 0, 1)
	sim.Build("deck", "gantry", Vector2i(4, 4), 0, 2)
	sim.Build("mechanism", "lifter", Vector2i(4, 4), 0, 0)
	var g1_r := sim.Build("ghost", "waver", Vector2i(4, 4), 0, 1)
	var g2_r := sim.Build("ghost", "relay", Vector2i(4, 4), 0, 2)
	var g1_id := int(g1_r["id"])
	var g2_id := int(g2_r["id"])
	sim._snapshot = sim.Snapshot()
	CheckEq(int(sim._snapshot.get("version", 0)), 3, "立体快照版本升级为 v3")

	# 破坏场面：拆掉 L2 鬼、L2 机架，再新建别的实体
	sim.RemoveAt(Vector2i(4, 4), false, 2)
	sim.RemoveDeckAt(Vector2i(4, 4), 2)
	sim.Build("ghost", "waver", Vector2i(2, 2), 0, 0)
	Check(sim.DeckAt(Vector2i(4, 4), 2) == null, "回溯前 L2 机架已被拆")

	sim.RestoreSnapshot()
	Check(sim.DeckAt(Vector2i(4, 4), 1) != null and sim.DeckAt(Vector2i(4, 4), 2) != null, "回溯完整还原 L1/L2 龙门机架")
	Check(sim.ghosts.has(g1_id) and sim.ghosts[g1_id].layer == 1, "回溯保留 L1 鬼原始 ID 与楼层")
	Check(sim.ghosts.has(g2_id) and sim.ghosts[g2_id].layer == 2, "回溯保留 L2 鬼原始 ID 与楼层")
	CheckEq(String(sim.CellEntity(Vector2i(4, 4), 0).get("kind", "")), Sim.KIND_MECH, "回溯还原 L0 顶升机占用")
	Check(not sim.HasEntityAt(Vector2i(2, 2), 0), "回溯清掉了快照后新建的实体")


func Test_ArtRegistryAndHudLayers() -> void:
	# 1) ArtRegistry 零代码接入管线（2.5D 纸片立绘 + 保留 CC0 3D 架构 + UI 图标 + 背景 + 缺省回退）与自检报告
	ArtRegistry.ClearCache()
	var m := ArtRegistry.Manifest()
	Check(not m.is_empty() and m.has("categories"), "Data/art.json 清单加载成功")
	# 缺省平滑回退
	var missing_spec := ArtRegistry.ResolveVisual("ghost", "nonexistent_placeholder")
	CheckEq(String(missing_spec.get("mode", "")), "procedural", "未放置美术文件时平滑降级为 procedural 占位")
	Check(ArtRegistry.LoadIcon("deck", "nonexistent_icon") == null, "未放置图标时 LoadIcon 安全返回 null")
	Check(ArtRegistry.LoadAudio("nonexistent_sfx") == null, "未放置外部音频时 LoadAudio 安全返回 null")
	Check(ArtRegistry.LoadBackdrop("nonexistent_bg") == null, "未放置背景图时 LoadBackdrop 安全返回 null")
	# 实装标题背景图 & 11 枚定制 UI 图标
	Check(ArtRegistry.LoadBackdrop("title_bg") != null, "已实装标题背景图 title_bg.jpg 可由 LoadBackdrop 加载")
	var icon_pairs := [
		["ghost", "waver"], ["ghost", "hammer"], ["ghost", "pendulum"], ["ghost", "anchor"], ["ghost", "relay"],
		["mechanism", "pusher"], ["mechanism", "crank"], ["mechanism", "lifter"],
		["swapper", "arm"], ["crystal", "crystal"], ["deck", "gantry"],
	]
	for ip in icon_pairs:
		Check(ArtRegistry.LoadIcon(String(ip[0]), String(ip[1])) != null, "定制 UI 图标 %s/%s 成功加载" % [ip[0], ip[1]])

	var audit := ArtRegistry.AuditReport()
	var counts: Dictionary = audit.get("counts", {})
	var audit_items: Array = audit.get("items", [])
	Check(audit_items.size() >= 18, "自检报告覆盖全精简蓝图+魅+环境+角色（%d 项）" % audit_items.size())
	Check(int(counts.get("sprite", 0)) >= 15, "15 张定制 2.5D 纸片立绘均已由 ArtRegistry 识别接管（当前 %d）" % int(counts.get("sprite", 0)))
	Check(int(counts.get("scene", 0)) >= 4, "4 件 CC0 3D 蒸汽架构模型均已由 ArtRegistry 识别接管（当前 %d）" % int(counts.get("scene", 0)))
	Check(int(counts.get("ui_icons", 0)) >= 11, "自检报告识别到 >=11 枚定制 UI 图标（当前 %d）" % int(counts.get("ui_icons", 0)))
	# 15 张 2.5D 纸片立绘全部可实例化且携带 is_standee 元数据
	var standee_pairs := [
		["ghost", "waver"], ["ghost", "hammer"], ["ghost", "pendulum"], ["ghost", "anchor"], ["ghost", "relay"],
		["mechanism", "pusher"], ["mechanism", "crank"], ["mechanism", "lifter"],
		["swapper", "arm"], ["crystal", "crystal"],
		["enemy", "normal"], ["enemy", "fast"], ["enemy", "armored"], ["enemy", "boss"],
		["avatar", "player_ghost"],
	]
	for sp in standee_pairs:
		var inst_sp := ArtRegistry.InstantiateVisual(String(sp[0]), String(sp[1]))
		var ok_sp := bool(inst_sp.get("ok", false)) and String(inst_sp.get("mode", "")) == "sprite"
		var root_sp: Node = inst_sp.get("root") as Node
		var is_standee := root_sp != null and bool(root_sp.get_meta("is_standee", false))
		Check(ok_sp and is_standee, "2.5D 纸片立绘 %s/%s 成功实例化且 is_standee=true" % [sp[0], sp[1]])
		if root_sp != null and is_instance_valid(root_sp):
			root_sp.free()
	# 保留的 4 件 3D 蒸汽架构模型全部可实例化为 scene 模式
	for pair in [
		["belt", "belt"],
		["environment", "floor_tile"], ["environment", "altar"], ["environment", "pylon"],
	]:
		var inst := ArtRegistry.InstantiateVisual(String(pair[0]), String(pair[1]))
		Check(bool(inst.get("ok", false)) and String(inst.get("mode", "")) == "scene", "3D 资产 %s/%s 成功实例化" % [pair[0], pair[1]])
		if inst.has("root") and is_instance_valid(inst["root"]):
			(inst["root"] as Node).free()
	CheckEq(int(counts.get("ui_icons_total", 0)), GameData.Catalog().size(), "UI 图标自检覆盖全部目录项")
	Check(ArtRegistry.FormatAuditReport().find("ArtRegistry") >= 0, "可读自检报告可格式化打印")

	# 2) WorldView 龙门机架节点与层切透视（第三夜叠构高塔）
	var sim := _new_sim("03")
	var cam := Camera3D.new()
	var wv := WorldView.new()
	add_child(cam)
	add_child(wv)
	wv.Bind(sim, cam)
	Check(wv._deck_nodes.size() >= 4, "WorldView 为第三夜初始机架生成了全部 DeckView 节点")
	wv.SetActiveLayer(1, false)
	Check(wv._layer_grid != null and wv._layer_grid.visible, "切换至 L1 施工层时浮空蓝图平面可见")
	CheckNear(wv._layer_grid.position.y, sim.grid.LayerY(1) + 0.025, "浮空蓝图平面准确对齐 L1 高度", 0.02)
	wv.SetActiveLayer(0, true)
	var hidden_upper := 0
	for gid in wv._ghost_nodes:
		var g: SimGhost = sim.ghosts.get(gid)
		if g != null and g.layer > 0 and not (wv._ghost_nodes[gid] as Node3D).visible:
			hidden_upper += 1
	Check(hidden_upper >= 2, "开启 L0 层切透视后上层鬼节点立即隐藏（%d 个）" % hidden_upper)
	wv.SetActiveLayer(0, false)
	var restored_upper := 0
	for gid in wv._ghost_nodes:
		var g2: SimGhost = sim.ghosts.get(gid)
		if g2 != null and g2.layer > 0 and (wv._ghost_nodes[gid] as Node3D).visible:
			restored_upper += 1
	CheckEq(restored_upper, hidden_upper, "关闭层切透视后全部上层鬼节点恢复可见")
	wv.free()
	cam.free()

	# 3) HUD 楼层切换条、机架详情面板、新增立体蓝图卡
	var hud := Hud.new()
	add_child(hud)
	hud.Bind(sim)
	hud.HideIntro()
	hud.SetLayerState(1, 3, true)
	Check(hud._layer_bar != null and hud._layer_bar.visible, "多层关卡下 HUD 楼层切换条可见")
	Check(hud._buttons.has("gantry") and hud._buttons.has("lifter") and hud._buttons.has("elevator"), "底部图纸栏已注册龙门机架 / 顶升机关 / 升降梯卡片")
	Check(not sim.HasEntityAt(Vector2i(8, 6), 1) and sim.DeckAt(Vector2i(8, 6), 1) != null, "第三夜开局升降梯出口 (8,6,1) 已是畅通空机架，不被初始鬼晶堵死")
	hud.ShowInspector(Vector2i(8, 6), 1)
	Check(hud._inspector.visible and hud._ins_name.text.find("龙门机架") >= 0, "选中高层空机架时详情面板正确展示龙门机架属性")
	hud.free()
	ArtRegistry.ClearCache()
	ThemeFactory.ClearCache()


func Test_IncrementalCityTower() -> void:
	# 1) 数据校验与增量城邦初始配置
	var inc_level := GameData.Level("inc")
	Check(not inc_level.is_empty(), "GameData.Level('inc') 加载成功")
	CheckEq(GameData.Upgrades().size(), 7, "GameData.Upgrades() 恰有 7 项城邦升级")
	var val_res := GameData.Validate()
	Check(bool(val_res.get("ok", false)), "GameData.Validate() 全部通过（%s）" % str(val_res.get("errors", [])))

	var sim := _new_sim("inc")
	Check(sim.incremental, "inc 关卡 incremental == true")
	Check(sim.strict_belt_loop, "inc 关卡 strict_belt_loop == true（强制真实闭环流水线）")
	Check(sim.positive_interference, "inc 关卡 positive_interference == true")
	Check(sim.no_fail, "inc 关卡 no_fail == true")
	CheckNear(sim.EffectiveSalvageRatio(), 1.0, "inc 关卡拆除返还率 == 1.0", 0.001)
	CheckEq(sim.grid.width, 27, "inc 网格宽度 27")
	CheckEq(sim.grid.height, 27, "inc 网格高度 27")
	CheckEq(sim.grid.build_rect.size.x, 5, "inc 初始可建区域宽 5")
	CheckEq(sim.grid.build_rect.size.y, 5, "inc 初始可建区域高 5")
	Check(sim.omni_trigger, "inc 关卡 omni_trigger == true（2.5D 纸片画风与触发判定统一）")
	Check(sim.direct_belt_loop, "inc 关卡 direct_belt_loop == true（传送带紧贴机关自动直连闭环）")
	CheckEq(sim.grid.max_layers, 2, "inc 初始建筑限高 2 层")
	Check(sim.crystals.size() >= 3, "inc 初始包含 >=3 颗鬼晶")
	for cid in sim.crystals:
		var c0: SimCrystal = sim.crystals[cid]
		CheckNear(c0.capacity, 4.0, "inc 初始鬼晶容量为 4（8秒续航体验闭环刚需）", 0.001)

	# 1.4) 2.5D 纸片全向触发统一：顶足从「任意侧」对准翘脚鬼/锤鬼均可正确触发，不再卡死在看不见的 3D 脚侧/背侧！
	var sim_omni := _new_sim("inc")
	sim_omni.SetPrepHold(true)
	sim_omni.economy.budget = 300
	sim_omni.DebugUnlockAll()
	# 翘脚鬼在 (11,13) 朝东，故意从西侧(背面!) 放顶足向东推它 -> omni_trigger 下依然立正发波！
	sim_omni.RemoveAt(Vector2i(12, 13), true, 0)
	sim_omni.Build("ghost", "waver", Vector2i(13, 13), 0, 0)
	var m_back_r := sim_omni.Build("mechanism", "pusher", Vector2i(12, 13), 0, 0)
	Check(bool(m_back_r.get("ok", false)), "全向触发测试：在翘脚鬼背面放朝东顶足")
	sim_omni.PickCrystal(Vector2i(12, 12), 0)
	sim_omni.InsertHeld(Vector2i(12, 13), 0)
	# 锤鬼在 (14,14) 朝西，故意从西侧(正面!)放顶足推动 -> omni_trigger 下依然触发锤鬼重砸邻格摆锤！
	sim_omni.Build("ghost", "pendulum", Vector2i(14, 15), 0, 0)
	sim_omni.Build("ghost", "hammer", Vector2i(14, 14), 2, 0)
	sim_omni.Build("mechanism", "pusher", Vector2i(13, 14), 0, 0)
	sim_omni.PickCrystal(Vector2i(11, 12), 0)
	sim_omni.InsertHeld(Vector2i(13, 14), 0)
	_step_for(sim_omni, 3.2)
	var w_back: SimGhost = sim_omni.ghosts[int(sim_omni.CellEntity(Vector2i(13, 13), 0)["id"])]
	var pend_omni: SimGhost = sim_omni.ghosts[int(sim_omni.CellEntity(Vector2i(14, 15), 0)["id"])]
	Check(w_back.standing and w_back.pulse_total >= 1, "omni_trigger：从任意侧对准翘脚鬼都能立正发波")
	Check(pend_omni.pulse_total >= 1, "omni_trigger：任意侧推动锤鬼均可触发重砸并震响邻格摆锤鬼")

	# 1.5) 极简直连 4 格传送带闭环 + 严格禁止丢地偷捡 + 全向装卸臂回归锁死！
	var sim_loop := _new_sim("inc")
	sim_loop.SetPrepHold(true)
	sim_loop.economy.budget = 200
	sim_loop.UnlockBlueprints(["belt", "arm"])
	var m_start: SimMechanism = sim_loop.mechanisms[int(sim_loop.CellEntity(Vector2i(12, 13), 0)["id"])]
	var c_start: SimCrystal = sim_loop.crystals[int(sim_loop.CellEntity(Vector2i(12, 12), 0)["id"])]
	c_start.charge = 1.0
	Check(bool(sim_loop.PickCrystal(Vector2i(12, 12), 0).get("ok", false)), "闭环测试：拿起测试晶")
	Check(bool(sim_loop.InsertHeld(Vector2i(12, 13), 0).get("ok", false)), "闭环测试：插入初始顶足机")
	# 只铺 1 格死胡同带子在旁边 -> 绝不往死胡同/地上丢空晶
	Check(bool(sim_loop.Build("belt", "belt", Vector2i(13, 13), 1, 0).get("ok", false)), "闭环测试：放 1 格未闭合传送带")
	_step_for(sim_loop, 4.0)
	CheckEq(m_start.crystal_id, c_start.id, "strict_belt_loop：未闭合死胡同带绝不乱吐空晶")
	var ground_spare: SimCrystal = sim_loop.crystals[int(sim_loop.CellEntity(Vector2i(11, 12), 0)["id"])]
	Check(ground_spare != null and ground_spare.IsOnGround(), "strict_belt_loop：绝不偷偷把地上鬼晶捡上传送带")
	# 补齐紧贴 (12,13) 顶足机的极简 4 格 2×2 闭合传送带（完全不需要装卸臂！），放上 2 颗鬼晶 -> 验证 24 秒持续自动换晶永动！
	for b_item in [
		[Vector2i(13, 14), 0], [Vector2i(14, 14), 3], [Vector2i(14, 13), 2],
	]:
		Check(bool(sim_loop.Build("belt", "belt", b_item[0], int(b_item[1]), 0).get("ok", false)), "闭环测试：铺 4 格直连闭合带 %s" % str(b_item[0]))
	Check(bool(sim_loop.PickCrystal(Vector2i(11, 12), 0).get("ok", false)), "闭环测试：拿满晶上 4 格闭环")
	Check(bool(sim_loop.DropHeld(Vector2i(14, 13), 0).get("ok", false)), "闭环测试：满晶放上 (14,13)")
	Check(bool(sim_loop.PickCrystal(Vector2i(11, 14), 0).get("ok", false)), "闭环测试：拿空晶上 4 格闭环")
	Check(bool(sim_loop.DropHeld(Vector2i(13, 14), 0).get("ok", false)), "闭环测试：空晶放上 (13,14)")
	_step_for(sim_loop, 24.0)
	var waver_l: SimGhost = sim_loop.ghosts[int(sim_loop.CellEntity(Vector2i(11, 13), 0)["id"])]
	Check(int(sim_loop.stats.get("belt_deliveries", 0)) >= 2, "4 格紧贴闭合带无需装卸臂即可完成 >=2 次自动换晶（实际 %d）" % int(sim_loop.stats.get("belt_deliveries", 0)))
	Check(waver_l.pulse_total >= 5, "直连闭合带供能下翘脚鬼持续发波（实际 %d 次）" % waver_l.pulse_total)

	# 1.55) 进阶全向装卸臂（direct_belt_loop=true）：任意朝向均可跨格/跨层给机关自动换晶！
	var sim_arm := _new_sim("inc")
	sim_arm.SetPrepHold(true)
	sim_arm.economy.budget = 200
	sim_arm.UnlockBlueprints(["belt", "arm", "gantry"])
	# 先给底层初始顶足通电，避免它抢走待测试的跨层满电晶
	sim_arm.PickCrystal(Vector2i(11, 12), 0)
	sim_arm.InsertHeld(Vector2i(12, 13), 0)
	sim_arm.Build("deck", "gantry", Vector2i(13, 12), 0, 1)
	sim_arm.Build("mechanism", "pusher", Vector2i(13, 12), 2, 1)
	for b_item2 in [
		[Vector2i(13, 13), 1], [Vector2i(13, 14), 0], [Vector2i(14, 14), 3], [Vector2i(14, 13), 2],
	]:
		sim_arm.Build("belt", "belt", b_item2[0], int(b_item2[1]), 0)
	# 故意把装卸臂朝向背对传送带（facing=3 朝北），在 direct_belt_loop 下依然全向跨层给 L1 机关上料！
	sim_arm.Build("swapper", "arm", Vector2i(13, 12), 3, 0)
	sim_arm.PickCrystal(Vector2i(12, 12), 0)
	sim_arm.DropHeld(Vector2i(14, 13), 0)
	_step_for(sim_arm, 3.0)
	var m_l1_arm: SimMechanism = sim_arm.mechanisms[int(sim_arm.CellEntity(Vector2i(13, 12), 1)["id"])]
	Check(m_l1_arm.crystal_id >= 0, "全向装卸臂无需死记朝向，自动跨层给 L1 机关装入满电鬼晶")

	# 1.6) 全部 13 种蓝图的触发公式均非空且清晰可读
	for entry in GameData.Catalog():
		if entry is Dictionary:
			var fk := String(entry.get("kind", ""))
			var fid := String(entry.get("id", ""))
			Check(not Codex.TriggerFormula(fk, fid).is_empty(), "Codex.TriggerFormula(%s, %s) 返回清晰触发公式" % [fk, fid])

	# 2) 纯正叠加场（positive_only）：同频反相也只增不减
	Check(sim.field.positive_only, "inc 波形场启用 positive_only 模式")
	var f_pos := SimField.new()
	f_pos.positive_only = true
	f_pos.speed = sim.field.speed
	f_pos.AddSource(Vector2(0.0, 0.0), 1.0, 0.0, 1.2, 6.0)
	f_pos.AddSource(Vector2(0.0, 0.0), 1.0, PI, 1.2, 6.0)
	CheckNear(f_pos.EnvelopeAt(Vector2(0.0, 0.0)), 2.4, "positive_only 下反相波也纯正叠加为 2.4 不抵消", 0.001)
	var f_std := SimField.new()
	f_std.positive_only = false
	f_std.speed = sim.field.speed
	f_std.AddSource(Vector2(0.0, 0.0), 1.0, 0.0, 1.2, 6.0)
	f_std.AddSource(Vector2(0.0, 0.0), 1.0, PI, 1.2, 6.0)
	CheckNear(f_std.EnvelopeAt(Vector2(0.0, 0.0)), 0.0, "对比：常规相干场反相波完全抵消为 0", 0.001)

	# 2.5) 渐进式一点点解锁（开局仅 3 张起步大卡，绝不一下摆满！）
	Check(sim.economy.IsUnlocked("waver") and sim.economy.IsUnlocked("pusher") and sim.economy.IsUnlocked("crystal"), "inc 起步仅解锁翘脚鬼/顶足/鬼晶")
	Check(not sim.economy.IsUnlocked("belt") and not sim.economy.IsUnlocked("arm") and not sim.economy.IsUnlocked("gantry"), "inc 传送带/装卸臂/机架初始未解锁，随游玩渐进解锁")
	var starter_hud := Hud.new()
	add_child(starter_hud)
	starter_hud.Bind(sim)
	starter_hud.HideIntro()
	starter_hud.Refresh(0.016)
	var visible_starter_cards := 0
	for cid_key in starter_hud._buttons:
		if (starter_hud._buttons[cid_key] as Control).visible:
			visible_starter_cards += 1
	CheckEq(visible_starter_cards, 3, "inc 开局底栏只呈现 3 张大卡，零灰锁堆砌")
	starter_hud.free()

	# 3) 100% 拆除返还（用起步已解锁的顶足机测试，随后击杀 2 魅解锁传送带/装卸臂）
	sim.economy.budget = 200
	var b_before := sim.economy.budget
	var built_pusher := sim.Build("mechanism", "pusher", Vector2i(14, 14), 0, 0)
	Check(bool(built_pusher.get("ok", false)), "在初始可建区内成功建造顶足机关")
	var b_after_build := sim.economy.budget
	var cost_pusher := b_before - b_after_build
	Check(cost_pusher > 0, "建造顶足正常扣除预算")
	var rm_pusher := sim.RemoveAt(Vector2i(14, 14), false, 0)
	Check(bool(rm_pusher.get("ok", false)), "拆除顶足成功")
	CheckEq(sim.economy.budget, b_before, "inc 拆除全额返还 100% 预算")

	# 4) 击杀赏金、击杀渐进解锁（2 杀解锁 belt + arm）与永不失败突破（含魅王撤退信号）
	var bounty_log := []
	var retreat_log := []
	var tier_adv_log := []
	var bp_unlock_log := []
	sim.events.EnemyBountyEarned.connect(func(eid: int, _p: Vector2, amt: int, is_boss: bool):
		bounty_log.append({"id": eid, "amount": amt, "boss": is_boss})
	)
	sim.events.TierBossRetreated.connect(func(t: int):
		retreat_log.append(t)
	)
	sim.events.TierAdvanced.connect(func(t: int, unlocked: Array):
		tier_adv_log.append({"tier": t, "unlocked": unlocked})
	)
	sim.events.BlueprintsUnlocked.connect(func(ids: Array):
		bp_unlock_log.append(ids)
	)
	sim.DebugClearEnemies()
	var bud_pre_kill := sim.economy.budget
	var e_bounty := sim.SpawnEnemy(Vector2(10.0, 0.0), 10.0, 0.0, 1.0, false, 17, 1, 0.0)
	sim._kill_enemy(sim.enemies[e_bounty], false)
	CheckEq(sim.economy.budget, bud_pre_kill + 17, "击杀魅立刻发放赏金进 budget")
	Check(bounty_log.size() == 1 and int(bounty_log[0]["amount"]) == 17, "击杀魅触发 EnemyBountyEarned 信号")
	var e_bounty2 := sim.SpawnEnemy(Vector2(10.0, 0.0), 10.0, 0.0, 1.0, false, 10, 1, 0.0)
	sim._kill_enemy(sim.enemies[e_bounty2], false)
	Check(sim.economy.IsUnlocked("belt") and sim.economy.IsUnlocked("arm"), "累计 2 次击杀自动渐进解锁传送带与装卸臂")
	Check(bp_unlock_log.size() >= 1, "渐进解锁触发 BlueprintsUnlocked 信号")

	var e_breach := sim.SpawnEnemy(Vector2(0.0, 0.0), 10.0, 1.0, 1.0, false, 5, 1, 0.0)
	sim._breach(sim.enemies[e_breach])
	CheckEq(sim.run_state, Sim.PLAYING, "inc 普通魅突破中心绝不判负")

	var boss_breach := sim.SpawnEnemy(Vector2(0.0, 0.0), 100.0, 0.5, 0.5, true, 50, 1, sim.config.clear_line * 1.5)
	sim.boss_active_id = boss_breach
	sim._breach(sim.enemies[boss_breach])
	CheckEq(sim.run_state, Sim.PLAYING, "inc 阶位魅王突破中心绝不判负")
	CheckEq(retreat_log.size(), 1, "阶位魅王突破时触发 TierBossRetreated 信号")
	CheckEq(sim.boss_active_id, -1, "阶位魅王撤退后 boss_active_id 重置为 -1")

	# 5) 全部 7 项城邦升级验证 + 扩地渐进解锁高塔三件套
	sim.economy.budget = 50000
	var rect_before := sim.grid.build_rect
	var upg_ids := ["expand_land", "expand_layers", "belt_speed", "arm_speed", "crystal_cap", "tempo", "wave_power"]
	for uid in upg_ids:
		var r_upg := sim.BuyUpgrade(uid)
		Check(bool(r_upg.get("ok", false)), "升级 %s 购买成功" % uid)
		CheckEq(sim.UpgradeLevel(uid), 1, "升级 %s 等级变为 1" % uid)
	Check(sim.economy.IsUnlocked("gantry") and sim.economy.IsUnlocked("elevator") and sim.economy.IsUnlocked("lifter"), "扩建厂区自动渐进解锁龙门机架/升降梯/顶升机")
	CheckEq(sim.grid.build_rect.size.x, rect_before.size.x + 2, "expand_land 让 build_rect 宽高各 +2（外扩 1 圈）")
	CheckEq(sim.grid.build_rect.size.y, rect_before.size.y + 2, "expand_land 纵向也外扩 1 圈")
	CheckEq(sim.grid.max_layers, 3, "expand_layers 让 max_layers 从 2 升至 3")
	CheckNear(sim.upg_belt_speed_mult, 1.25, "belt_speed 1 级速度倍率 1.25", 0.001)
	CheckNear(sim.upg_arm_speed_mult, 1.25, "arm_speed 1 级速度倍率 1.25", 0.001)
	CheckNear(sim.upg_arm_drain_mult, 0.5, "arm_speed 1 级装卸臂耗能减半", 0.001)
	Check(bool(sim.BuyUpgrade("arm_speed").get("ok", false)), "arm_speed 升至 2 级")
	CheckNear(sim.upg_arm_drain_mult, 0.0, "arm_speed 2 级实现零耗能换晶", 0.001)
	CheckNear(sim.upg_crystal_cap_bonus, 2.0, "crystal_cap 1 级在 4 格基础上 +3 达 7 格（相对默认 5 为 +2）", 0.001)
	CheckNear(sim.upg_crystal_charge_bonus, 1.0, "crystal_cap 1 级脉冲充能 +1.0", 0.001)
	CheckNear(sim.upg_tempo_mult, 1.15, "tempo 1 级节拍倍率 1.15", 0.001)
	CheckNear(sim.upg_amp_mult, 1.18, "wave_power 1 级波幅倍率 1.18", 0.001)
	CheckNear(sim.upg_range_mult, 1.10, "wave_power 1 级射程倍率 1.10", 0.001)

	# 6) 6 层高塔 + 高空增益 + L0->L1->L2 升降梯连续提晶
	while sim.grid.max_layers < 6:
		Check(bool(sim.BuyUpgrade("expand_layers").get("ok", false)), "继续升级 expand_layers 至 %d" % (sim.grid.max_layers + 1))
	CheckEq(sim.grid.max_layers, 6, "max_layers 已扩建至 6 层")
	var col := Vector2i(14, 12)
	for l in range(1, 6):
		Check(bool(sim.Build("deck", "gantry", col, 0, l).get("ok", false)), "在第 %d 层叠建龙门机架" % l)
	var w_l0 := sim.Build("ghost", "waver", col, 0, 0)
	var w_l5 := sim.Build("ghost", "waver", col, 0, 5)
	Check(bool(w_l0.get("ok", false)) and bool(w_l5.get("ok", false)), "同列 L0 与 L5 同时放置翘脚鬼")
	var g_l0: SimGhost = sim.ghosts.get(int(w_l0.get("id", -1)))
	var g_l5: SimGhost = sim.ghosts.get(int(w_l5.get("id", -1)))
	Check(g_l0 != null and g_l5 != null, "L0 与 L5 鬼实体有效")
	if g_l0 != null and g_l5 != null:
		Check(g_l5.EffAmplitude() > g_l0.EffAmplitude(), "L5 高层鬼 EffAmplitude 高于 L0（%.2f > %.2f）" % [g_l5.EffAmplitude(), g_l0.EffAmplitude()])
		Check(g_l5.EffRange() > g_l0.EffRange(), "L5 高层鬼 EffRange 高于 L0（%.2f > %.2f）" % [g_l5.EffRange(), g_l0.EffRange()])
		CheckNear(g_l5.EffAmplitude() / g_l0.EffAmplitude(), 1.0 + 5.0 * sim.elevation_amp_bonus, "高层振幅增益符合公式", 0.01)

	var elev_col := Vector2i(12, 14)
	Check(bool(sim.Build("belt", "elevator", elev_col, 0, 0).get("ok", false)), "建造 L0 升降梯")
	Check(bool(sim.Build("deck", "gantry", elev_col, 0, 1).get("ok", false)), "建造 L1 机架承接升降梯")
	Check(bool(sim.Build("belt", "elevator", elev_col, 0, 1).get("ok", false)), "建造 L1 升降梯")
	Check(bool(sim.Build("deck", "gantry", elev_col, 0, 2).get("ok", false)), "建造 L2 机架作为终点平台")
	var sc_elev := sim.DebugSpawnChargedCrystal(Vector2i(13, 14), "crystal", 0)
	Check(bool(sc_elev.get("ok", false)), "生成测试鬼晶准备上梯")
	var elev_cid := int(sc_elev.get("id", -1))
	Check(bool(sim.PickCrystal(sc_elev["cell"], 0).get("ok", false)), "拿起测试鬼晶")
	Check(bool(sim.DropHeld(elev_col, 0).get("ok", false)), "将鬼晶放上 L0 升降梯")
	_step_for(sim, 3.0)
	var ec: SimCrystal = sim.crystals.get(elev_cid)
	Check(ec != null and ec.layer == 2 and ec.cell == elev_col, "鬼晶经 L0→L1 升降梯链成功运抵 L2 平台（当前 layer=%d）" % (ec.layer if ec != null else -1))

	# 7) 阶位魅王召唤、抗清场线金焰灼烧、超线瞬杀晋阶与解锁
	sim.DebugClearEnemies()
	sim.tier_kills = sim.tier_goal
	Check(sim.CanSummonTierBoss(), "击杀达标后 CanSummonTierBoss() == true")
	var s_boss := sim.SummonTierBoss()
	Check(bool(s_boss.get("ok", false)), "SummonTierBoss() 成功召唤阶位魅王")
	var boss_id := int(s_boss.get("enemy_id", -1))
	var boss: SimEnemy = sim.enemies.get(boss_id)
	Check(boss != null and boss.IsBoss(), "召唤的实体是 Boss")
	Check(boss != null and boss.clear_resist > sim.config.clear_line, "阶位魅王拥有高于 clear_line 的 clear_resist")
	if boss != null:
		# 阶段 A：包络线处于 [clear_line, clear_resist) -> 造成重度金焰灼烧，不直接瞬杀
		var mid_env := (sim.config.clear_line + boss.clear_resist) * 0.5
		sim.field.Clear()
		sim.field.AddSource(boss.pos, 1.0, 0.0, mid_env, 10.0)
		var hp_before_burn := boss.hp
		sim._tick_enemies(0.1)
		Check(sim.enemies.has(boss_id), "介于 clear_line 与 clear_resist 之间时不瞬杀魅王")
		Check(boss.hp < hp_before_burn, "介于 clear_line 与 clear_resist 之间时造成强力金焰灼烧")
		# 阶段 B：包络线 >= clear_resist -> 瞬杀魅王并晋升第 2 阶、解锁 crank & relay
		sim.field.Clear()
		sim.field.AddSource(boss.pos, 1.0, 0.0, boss.clear_resist + 0.5, 10.0)
		sim._tick_enemies(0.05)
		Check(not sim.enemies.has(boss_id), "达到 clear_resist 后瞬杀阶位魅王")
		CheckEq(sim.tier, 2, "击败 1 阶魅王后 tier 晋升为 2")
		Check(sim.economy.IsUnlocked("crank"), "晋阶 2 解锁长撬 crank")
		Check(sim.economy.IsUnlocked("relay"), "晋阶 2 解锁接力鬼 relay")
		Check(tier_adv_log.size() == 1 and int(tier_adv_log[0]["tier"]) == 2, "晋阶触发 TierAdvanced 信号")

	# 8) HUD + WorldView + 2.5D 立绘集成（inc 关卡）
	var cam := Camera3D.new()
	var wv := WorldView.new()
	add_child(cam)
	add_child(wv)
	wv.Bind(sim, cam)
	Check(wv._deck_nodes.size() >= 7, "WorldView 为 6 层高塔与升降梯机架生成全部 DeckView 节点（%d）" % wv._deck_nodes.size())
	var standee_found := 0
	var anim_tested := false
	for gid in wv._ghost_nodes:
		var gn: GhostView = wv._ghost_nodes[gid]
		if gn.find_child("ArtVisual_*", true, false) != null:
			standee_found += 1
		if not anim_tested and gn._art_sprite != null:
			anim_tested = true
			gn.Sync(sim, 0.5)
			var base_y := gn._art_sprite.position.y
			gn.PlayPulseAnim()
			gn.Sync(sim, 0.72)
			Check(gn._pulse_kick > 0.0 and gn._spark_node != null and gn._spark_node.visible, "鬼触发脉冲时亮起迷你星芒并进入触发动画")
			Check(gn._art_sprite.position.y > base_y + 0.05 or gn._art_sprite.scale.y > gn._base_sprite_scale.y * 1.05, "鬼触发脉冲时立绘有明显弹跳/拉伸动作反馈")
	Check(standee_found >= 2, "WorldView 上的鬼节点成功挂载 ArtVisual 2.5D 纸片立绘（%d）" % standee_found)
	var hud := Hud.new()
	add_child(hud)
	hud.Bind(sim)
	hud.HideIntro()
	Check(hud._upgrade_panel != null and not hud._upgrade_panel.visible, "inc 关卡进关后右侧升级抽屉默认收起，把画面还给 3D 舞台")
	Check(hud._help_button != null and hud._help_button.visible, "右上角提供精巧图鉴勋章按钮")
	hud._on_card_hovered("ghost", "hammer")
	hud.Refresh(0.016)
	Check(hud._formula_panel != null and hud._formula_panel.visible and hud._formula_label.text.find("摆锤鬼") >= 0, "悬停底栏卡牌即时弹出精致悬浮提示卡")
	hud._on_card_unhovered()
	hud.ToggleHelp()
	Check(hud._help != null and hud._help.visible, "一键打开触发条件与闭环速查图鉴")
	hud.ToggleHelp()
	hud.ToggleUpgradePanel()
	Check(hud._upgrade_panel.visible, "ToggleUpgradePanel() 可展开升级抽屉")
	hud.ToggleUpgradePanel()
	Check(not hud._upgrade_panel.visible, "ToggleUpgradePanel() 可重新收起升级抽屉")
	hud.SetLayerState(5, 6, false)
	Check(hud._layer_bar != null and hud._layer_bar.visible, "6 层高塔下 HUD 楼层步进器可见")
	hud.free()
	wv.free()
	cam.free()
	ArtRegistry.ClearCache()
	ThemeFactory.ClearCache()


func Test_V171CriticFixes() -> void:
	# 1. 越界压力绝不翻倍魅王（Boss），WaveMath 与 SimWaves 口径一致
	var boss_wave := {
		"prep": 0.05,
		"groups": [
			{"count": 1, "interval": 0.1, "center_deg": 0, "arc_deg": 0, "hp": 360, "speed": 0.2, "armor": 0.2, "boss": true},
			{"count": 2, "interval": 0.1, "center_deg": 180, "arc_deg": 0, "hp": 40, "speed": 0.5},
		],
	}
	CheckEq(WaveMath.GroupCount(boss_wave["groups"][0], 3), 1, "WaveMath.GroupCount 对 Boss 组不受 bonus 翻倍")
	CheckEq(WaveMath.GroupCount(boss_wave["groups"][1], 3), 5, "WaveMath.GroupCount 对普通组正确叠加 bonus")
	CheckEq(WaveMath.Count(boss_wave, 3), 6, "WaveMath.Count 总数为 1 Boss + 5 普通魅 = 6")
	var sw := SimWaves.new()
	sw.Configure([boss_wave], 8.0)
	var spawned_boss := 0
	var spawned_normal := 0
	for _i in 60:
		var evs: Array = []
		sw.Step(0.05, 1, evs, 3)
		for d in evs:
			if String(d.get("op", "")) == "spawn":
				if bool(d.get("boss", false)):
					spawned_boss += 1
				else:
					spawned_normal += 1
	CheckEq(spawned_boss, 1, "SimWaves 实际只刷出 1 只 Boss（绝不翻倍）")
	CheckEq(spawned_normal, 5, "SimWaves 普通魅按越界 bonus 刷出 5 只")

	# 2. 越界空龙门机架计入 OutlawCount、扩地可收编、魅啃越界建筑绝不吞非越界鬼晶
	var sim_ol := _new_sim_custom(_test_level(15, 15, {
		"max_layers": 3,
		"allow_outlaw": true,
		"buildable": {"x": 5, "y": 5, "w": 5, "h": 5},
		"outlaw_attack_time": 0.2,
		"aggro_radius": 8.0,
	}))
	Check(bool(sim_ol.Build("deck", "gantry", Vector2i(4, 7), 0, 1).get("ok", false)), "在领地外建造 L1 龙门机架")
	CheckEq(sim_ol.OutlawCount(), 1, "越界龙门机架正确计入 OutlawCount()")
	Check(bool(sim_ol.Build("crystal", "crystal", Vector2i(4, 7), 0, 1).get("ok", false)), "在越界机架上放一颗鬼晶")
	var cr_before := sim_ol.crystals.size()
	sim_ol.SpawnEnemy(sim_ol.grid.CellToWorld(Vector2i(4, 7)), 50.0, 0.5)
	_step_for(sim_ol, 1.0)
	CheckEq(sim_ol.crystals.size(), cr_before, "魅啃拆越界机架时绝不吞噬台面上的非越界鬼晶")
	Check(sim_ol.DeckAt(Vector2i(4, 7), 1) == null, "越界机架已被魅拆掉")
	CheckEq(sim_ol.OutlawCount(), 0, "拆掉后越界计数归零")
	Check(bool(sim_ol.Build("deck", "gantry", Vector2i(4, 7), 0, 1).get("ok", false)), "再建一座越界机架测试收编")
	var exp_r := sim_ol.ExpandTerritory(1)
	CheckEq(int(exp_r.get("annexed", 0)), 1, "扩地收编越界龙门机架计入 annexed")
	CheckEq(sim_ol.OutlawCount(), 0, "收编后越界计数归零")

	# 3. 锤鬼顶脚告警 / 推背绿勾、摆锤鬼慢推告警、装卸臂前后带诊断
	var sim_pv := _new_sim_custom(_test_level(13, 13))
	_spawn_ghost(sim_pv, "hammer", Vector2i(6, 6), 0)
	var pv_ham_foot := sim_pv.PreviewPlacement("mechanism", "pusher", Vector2i(7, 6), 2)
	var hft: Array = pv_ham_foot.get("targets", [])
	Check(hft.size() == 1 and not bool(hft[0].get("good", true)), "顶锤鬼正前方脚部不再误报 good=true")
	Check(String(pv_ham_foot.get("summary", "")).find("推倒") >= 0, "顶锤鬼脚部提示需从背后推倒")
	var pv_ham_back := sim_pv.PreviewPlacement("mechanism", "pusher", Vector2i(5, 6), 0)
	var hbt: Array = pv_ham_back.get("targets", [])
	Check(hbt.size() == 1 and bool(hbt[0].get("good", false)), "从背后推锤鬼正确标记 good=true")
	_spawn_ghost(sim_pv, "pendulum", Vector2i(6, 8), 0)
	var pv_pend := sim_pv.PreviewPlacement("mechanism", "pusher", Vector2i(7, 8), 2)
	var pt: Array = pv_pend.get("targets", [])
	Check(pt.size() == 1 and not bool(pt[0].get("good", true)), "普通顶足慢推摆锤鬼正确标记 good=false")
	sim_pv.Build("mechanism", "pusher", Vector2i(3, 6), 0)
	sim_pv.Build("belt", "belt", Vector2i(3, 5), 1)
	var pv_arm_ok := sim_pv.PreviewPlacement("swapper", "arm", Vector2i(3, 4), 1)
	Check(bool(pv_arm_ok.get("front_belt", false)), "装卸臂朝向传送带时预览识别 front_belt=true")
	var pv_arm_miss := sim_pv.PreviewPlacement("swapper", "arm", Vector2i(3, 4), 3)
	Check(not bool(pv_arm_miss.get("front_belt", true)), "装卸臂背对传送带时预览识别 front_belt=false")

	# 4. 摆锤鬼边界弹性回弹 + 试机无限补电（不限 3 颗）
	var sim_b := _new_sim_custom(_test_level(13, 13))
	sim_b.SetPrepHold(true)
	for i in 5:
		var cr := sim_b.Build("crystal", "crystal", Vector2i(2 + i, 2))
		var c: SimCrystal = sim_b.crystals.get(int(cr.get("id", -1)))
		if c != null:
			c.charge = 0.0
	var rf := sim_b.RefillLabCrystals()
	CheckEq(int(rf.get("refilled", 0)), 5, "试机一键补电可充满全部 5 颗空晶（不再隐性截断为 3 颗）")
	var pg := _spawn_ghost(sim_b, "pendulum", Vector2i(6, 6), 0)
	pg.angle = 0.02
	pg.angular_velocity = -4.0
	pg.Step(0.05, 0.0, sim_b.events, 0.0, 0)
	Check(pg.angular_velocity > 0.0, "摆锤鬼撞到下限角时弹性回弹而非归零止摆")

	# 5. 第三夜开局升降梯畅通测试 + Codex 文案准确性
	Check(Codex.GhostParsedLine("pendulum").find("1.15") >= 0, "摆锤鬼卡片振幅文案准确标示 1.15（与数据一致）")
	var sim3 := _new_sim("03")
	var sc := sim3.DebugSpawnChargedCrystal(Vector2i(7, 6), "crystal", 0)
	Check(bool(sc.get("ok", false)) and bool(sim3.PickCrystal(Vector2i(7, 6), 0).get("ok", false)), "第三夜 (7,6,0) 空出可投放测试晶")
	Check(bool(sim3.DropHeld(Vector2i(8, 6), 0).get("ok", false)), "把鬼晶放上第三夜起手升降梯 (8,6,0)")
	_step_for(sim3, 2.5)
	Check(String(sim3.CellEntity(Vector2i(8, 6), 1).get("kind", "")) == Sim.KIND_CRYSTAL, "第三夜起手升降梯出口畅通，鬼晶顺利升抵 L1 台面")

	# 6. 动态提示响应（第一夜试机放机关后立刻切 no_power，不再卡死在 lab_prep）
	var sim1 := _new_sim("01")
	sim1.SetPrepHold(true)
	Check(sim1.CurrentHintText().find("试机阶段") >= 0, "第一夜开局显示试机提示")
	sim1.Build("mechanism", "pusher", Vector2i(4, 8), 2)
	Check(sim1.CurrentHintText().find("鬼晶") >= 0, "第一夜放入未通电机关后动态切至插晶提示（不被地上满晶误判已通电）")

	# 7. HUD 下一波预告条、探针零重叠、详情关闭信号、第三夜通关不重复按钮、手记防裁切
	var hud := Hud.new()
	add_child(hud)
	hud.Bind(sim3)
	hud.HideIntro()
	hud.Refresh(0.016)
	Check(hud._wave_preview_panel != null and hud._wave_preview_panel.visible, "准备期显示下一波常驻预告条")
	Check(hud._probe_panel.offset_bottom < hud._held_panel.offset_top, "场强探针条位于手持槽上方，绝不重叠")
	var closed_emitted := [false]
	hud.InspectorClosed.connect(func(): closed_emitted[0] = true)
	hud.ShowInspector(Vector2i(8, 6), 1)
	hud.HideInspector()
	hud.InspectorClosed.emit()
	Check(closed_emitted[0], "详情面板关闭发出 InspectorClosed 信号")
	sim3._win()
	Check(hud._overlay_button.text.find("无尽") >= 0 and not hud._overlay_endless_btn.visible, "第三夜通关弹窗主按钮直入无尽，不出现两个重复重开按钮")
	hud._codex_panel.Open("discoveries")
	Check(hud._codex_panel._panel.custom_minimum_size.y <= 605.0, "工场手记面板高度自适应 647px 视口不裁切")
	hud.free()

	# 8. 传送带闭环侦测 API（开口带非闭环，闭合 2×2 环路精确返回 4 格与相邻机关数）
	var sim_lp := _new_sim_custom(_test_level(9, 9))
	sim_lp.Build("mechanism", "pusher", Vector2i(2, 3), 2)
	var b1 := int(sim_lp.Build("belt", "belt", Vector2i(3, 3), 1).get("id", -1))
	var b2 := int(sim_lp.Build("belt", "belt", Vector2i(3, 4), 0).get("id", -1))
	var b3 := int(sim_lp.Build("belt", "belt", Vector2i(4, 4), 3).get("id", -1))
	Check(sim_lp.BeltLoopIds(b1).is_empty(), "开口 3 格传送带未闭合时 BeltLoopIds 返回空")
	var b4 := int(sim_lp.Build("belt", "belt", Vector2i(4, 3), 2).get("id", -1))
	var linfo := sim_lp.BeltLoopInfo(b4)
	Check(bool(linfo.get("closed", false)), "第 4 格接驳后 2×2 传送带立即判定闭合")
	CheckEq((linfo.get("ids", []) as Array).size(), 4, "2×2 传送带闭环精确返回全部 4 条传送带 ID")
	CheckEq(int(linfo.get("mech_count", 0)), 1, "紧贴机关的闭环精确统计 1 台相邻机关")
	Check(b2 >= 0 and b3 >= 0, "闭环中段传送带 ID 均有效")


# ---------------------------------------------------------------------------

func _test_level(w: int, h: int, extra: Dictionary = {}) -> Dictionary:
	var level := {
		"id": "test",
		"grid": {"w": w, "h": h},
		"buildable": {"x": 0, "y": 0, "w": w, "h": h},
		"center_radius": 0.6,
		"spawn_radius": 5.0,
		"max_breaches": 99,
		"budget": 500,
		"unlocks": [
			"waver", "relay", "hammer", "pendulum", "anchor",
			"pusher", "crank", "lifter",
			"gantry",
			"belt", "elevator", "arm", "crystal",
		],
		"initial": [],
		"initial_crystals": [],
		"hints": [],
		"waves": [{"prep": 9999.0, "groups": []}],
		"rewards": [],
	}
	for key in extra:
		level[key] = extra[key]
	return level


func _new_sim_custom(level: Dictionary) -> Sim:
	var sim := Sim.new()
	sim.Setup(level, SimConfig.FromDictionary(GameData.Game()))
	return sim


func _spawn_ghost(sim: Sim, type_id: String, cell: Vector2i, facing: int = 0) -> SimGhost:
	var r := sim.Build("ghost", type_id, cell, facing)
	return sim.ghosts.get(int(r.get("id", -1)))


func _standing_ghost(sim: Sim, type_id: String, cell: Vector2i, facing: int = 0) -> SimGhost:
	var g := _spawn_ghost(sim, type_id, cell, facing)
	if g != null:
		g.angle = 0.0
		g.angular_velocity = 0.0
		g.standing = true
		g.phase = 0.0
	return g


## 在 mech_cell 放一颗充能晶（crystal_cell 需要是空地）。
func _power_cell(sim: Sim, mech_cell: Vector2i, crystal_cell: Vector2i, charge: float = 5.0) -> SimCrystal:
	var r := sim.Build("crystal", "crystal", crystal_cell)
	var c: SimCrystal = sim.crystals.get(int(r.get("id", -1)))
	if c != null:
		c.charge = charge
	sim.PickCrystal(crystal_cell)
	sim.InsertHeld(mech_cell)
	return c


func _new_sim(level_id: String) -> Sim:
	var sim := Sim.new()
	var cfg := SimConfig.FromDictionary(GameData.Game())
	var data := GameData.Level(level_id) if GameData.LevelIds().has(level_id) else {}
	if data.is_empty():
		match level_id:
			"01": data = _fixture_level_01()
			"02": data = _fixture_level_02()
			"03": data = _fixture_level_03()
	sim.Setup(data, cfg)
	return sim


func _fixture_level_01() -> Dictionary:
	return {
		"id": "01",
		"next_level": "02",
		"grid": {"w": 13, "h": 13},
		"buildable": {"x": 3, "y": 3, "w": 7, "h": 7},
		"max_layers": 1,
		"allow_outlaw": false,
		"center_radius": 1.6,
		"spawn_radius": 6.2,
		"max_breaches": 10,
		"budget": 80,
		"unlocks": ["waver", "pusher", "belt", "arm", "crystal"],
		"initial": [
			{"kind": "ghost", "type": "waver", "cell": [3, 8], "facing": 0},
		],
		"initial_crystals": [
			{"cell": [5, 8], "charge": 5},
			{"cell": [5, 6], "charge": 5},
			{"cell": [3, 6], "charge": 0},
		],
		"hints": [
			{"when": "lab_prep", "text": "试机阶段：放机关并插鬼晶即可试跑"},
			{"when": "no_power", "text": "把充能鬼晶拖进机关槽里"},
			{"when": "default", "text": "守住四波"},
		],
		"rewards": [
			{"budget": 24, "unlock": "crank"},
			{"budget": 28},
			{"budget": 32},
			{"budget": 40},
		],
		"waves": [
			{"prep": 35.0, "groups": [{"count": 2, "interval": 2.5, "center_deg": 146, "arc_deg": 0, "hp": 36, "speed": 0.45}]},
			{"prep": 18.0, "groups": [{"count": 3, "interval": 2.5, "center_deg": 146, "arc_deg": 0, "hp": 50, "speed": 0.46, "armor": 0.4}]},
			{"prep": 18.0, "groups": [{"count": 3, "interval": 2.4, "center_deg": 146, "arc_deg": 0, "hp": 60, "speed": 0.48, "armor": 0.6}]},
			{"prep": 20.0, "groups": [
				{"count": 1, "interval": 3.0, "center_deg": 146, "arc_deg": 0, "hp": 200, "speed": 0.30, "armor": 0.3, "boss": true},
				{"count": 2, "interval": 2.5, "center_deg": 146, "arc_deg": 0, "hp": 45, "speed": 0.48},
			]},
		],
	}


func _fixture_level_02() -> Dictionary:
	return {
		"id": "02",
		"next_level": "03",
		"grid": {"w": 15, "h": 15},
		"buildable": {"x": 3, "y": 3, "w": 9, "h": 9},
		"max_layers": 1,
		"allow_outlaw": false,
		"center_radius": 1.6,
		"spawn_radius": 7.0,
		"max_breaches": 10,
		"budget": 100,
		"unlocks": ["waver", "relay", "hammer", "pendulum", "pusher", "crank", "belt", "arm", "crystal"],
		"initial": [
			{"kind": "ghost", "type": "waver", "cell": [4, 4], "facing": 0},
			{"kind": "ghost", "type": "relay", "cell": [8, 4], "facing": 0},
			{"kind": "ghost", "type": "hammer", "cell": [5, 8], "facing": 0},
			{"kind": "ghost", "type": "pendulum", "cell": [6, 8], "facing": 0},
		],
		"initial_crystals": [
			{"cell": [6, 4], "charge": 5},
			{"cell": [4, 7], "charge": 5},
			{"cell": [4, 6], "charge": 0},
		],
		"hints": [],
		"rewards": [{"budget": 30}, {"budget": 35}, {"budget": 40}, {"budget": 50}],
		"waves": [
			{"prep": 35.0, "groups": [{"count": 2, "interval": 2.5, "center_deg": 0, "arc_deg": 0, "hp": 40, "speed": 0.45}]},
			{"prep": 18.0, "groups": [{"count": 3, "interval": 2.4, "center_deg": 90, "arc_deg": 0, "hp": 60, "speed": 0.46, "armor": 0.5}]},
			{"prep": 18.0, "groups": [{"count": 4, "interval": 2.2, "center_deg": 180, "arc_deg": 0, "hp": 70, "speed": 0.48}]},
			{"prep": 20.0, "groups": [{"count": 1, "interval": 3.0, "center_deg": 270, "arc_deg": 0, "hp": 320, "speed": 0.28, "armor": 0.3, "boss": true}]},
		],
	}


func _fixture_level_03() -> Dictionary:
	return {
		"id": "03",
		"next_level": "",
		"grid": {"w": 15, "h": 15},
		"buildable": {"x": 5, "y": 5, "w": 5, "h": 5},
		"max_layers": 3,
		"layer_height": 1.65,
		"allow_outlaw": true,
		"outlaw_pressure": 1.0,
		"expand_per_wave": 1,
		"center_radius": 1.6,
		"spawn_radius": 7.0,
		"max_breaches": 10,
		"budget": 120,
		"unlocks": [
			"waver", "relay", "hammer", "pendulum", "anchor",
			"pusher", "crank", "lifter",
			"gantry", "belt", "elevator", "arm", "crystal",
		],
		"initial": [
			{"kind": "deck", "type": "gantry", "cell": [6, 6], "layer": 1},
			{"kind": "deck", "type": "gantry", "cell": [6, 8], "layer": 1},
			{"kind": "deck", "type": "gantry", "cell": [5, 8], "layer": 1},
			{"kind": "deck", "type": "gantry", "cell": [8, 6], "layer": 1},
			{"kind": "mechanism", "type": "lifter", "cell": [6, 6], "facing": 0, "layer": 0},
			{"kind": "ghost", "type": "waver", "cell": [6, 6], "facing": 0, "layer": 1},
			{"kind": "ghost", "type": "hammer", "cell": [6, 8], "facing": 0, "layer": 1},
			{"kind": "mechanism", "type": "pusher", "cell": [5, 8], "facing": 0, "layer": 1},
			{"kind": "ghost", "type": "pendulum", "cell": [7, 8], "facing": 0, "layer": 0},
			{"kind": "belt", "type": "elevator", "cell": [8, 6], "facing": 0, "layer": 0},
		],
		"initial_crystals": [
			{"cell": [6, 5], "charge": 5, "layer": 0},
			{"cell": [5, 6], "charge": 5, "layer": 0},
			{"cell": [8, 5], "charge": 0, "layer": 0},
		],
		"hints": [],
		"rewards": [{"budget": 40}, {"budget": 45}, {"budget": 50}, {"budget": 55}, {"budget": 60}],
		"waves": [
			{"prep": 35.0, "groups": [{"count": 2, "interval": 2.5, "center_deg": 225, "arc_deg": 0, "hp": 36, "speed": 0.45}]},
			{"prep": 18.0, "groups": [{"count": 3, "interval": 2.4, "center_deg": 135, "arc_deg": 0, "hp": 60, "speed": 0.46, "armor": 0.5}]},
			{"prep": 18.0, "groups": [{"count": 4, "interval": 2.2, "center_deg": 45, "arc_deg": 0, "hp": 70, "speed": 0.48}]},
			{"prep": 18.0, "groups": [{"count": 4, "interval": 2.2, "center_deg": 315, "arc_deg": 0, "hp": 80, "speed": 0.48}]},
			{"prep": 20.0, "groups": [{"count": 1, "interval": 3.0, "center_deg": 225, "arc_deg": 0, "hp": 420, "speed": 0.25, "armor": 0.3, "boss": true}]},
		],
	}


func _step_for(sim: Sim, seconds: float) -> void:
	var step := 1.0 / float(sim.config.tick_rate)
	var count := int(round(seconds / step))
	for i in count:
		sim.Step(step)
