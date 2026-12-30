extends RefCounted
## 4-chapter story progression, objectives, and 3 playable endings for
## 《吉大午夜怪谈 · 23:47 的清湖回响》 (Phase 6).

const CHAPTERS := {
	1: {"code": "第一章", "title": "第一章 · 湖畔迷雾与失踪频段", "short": "湖畔迷雾"},
	2: {"code": "第二章", "title": "第二章 · B1 书库的矛盾守则", "short": "书库守则"},
	3: {"code": "第三章", "title": "第三章 · 三教 23:47 无限回廊", "short": "无限回廊"},
	4: {"code": "第四章", "title": "第四章 · 唐敖庆地下与清湖回响", "short": "清湖真相"},
}

const ENDINGS := {
	"true_dawn": {
		"badge": "TRUE ENDING · 真结局",
		"title": "《23:47 之后的黎明》",
		"accent": Color("ffcf73"),
		"subtitle": "改写 94.7 MHz，送出 1998 年未寄出的毕业告别",
		"epilogue": "你修正了共振控制台锁死的频偏，将备用磁带里那段被暴雨打断的告别广播重新推向清湖。\n当最后一句话随白雾散入湖面，停摆了二十八年的挂钟轻轻跳向 23:48。\n薄雾退去，金色晨光越过鼎新楼屋脊洒向校园，清湖水波终于恢复了夏秋之交的宁静。\n谢谢你，替 1998 年的值班员送出了那句晚安。",
	},
	"loop_keeper": {
		"badge": "LOOP ENDING · 循环结局",
		"title": "《停留在 23:47 的值班员》",
		"accent": Color("e05858"),
		"subtitle": "保持共振频段，继续聆听清湖深处的回声",
		"epilogue": "你没有按下终止键，而是让 94.7 MHz 的载波在地下仪器室里继续共振。\n头顶的红色 ON AIR 指示灯缓缓亮起，远处清湖水面传来清晰却陌生的播音回响。\n你低头看向腕表——秒针在 23:46:59 停顿了一瞬，随后轻轻弹回 23:47:00。\n今晚的值班，才刚刚开始。",
	},
	"dawn_survivor": {
		"badge": "SURVIVOR ENDING · 生还结局",
		"title": "《雾散晨光》",
		"accent": Color("6ef2ff"),
		"subtitle": "强行拉下总闸，趁雾散前撤离地下室",
		"epilogue": "你果断切断了唐敖庆地下室的总电源，共振仪的青色光环瞬间暗去。\n沿通道冲回校园地面时，刺骨的秋雾正在慢慢消散，东边泛起冷冽的鱼肚白。\n你平安撑过了这个诡异的夜晚，只是每次路过清湖边，便携收音机的 94.7 MHz 频段里，\n偶尔仍会飘出一缕若有若无的旧磁带沙沙声。",
	},
}

const ENDING_ORDER := ["true_dawn", "loop_keeper", "dawn_survivor"]


static func chapter_title(ch: int) -> String:
	var c: int = clampi(ch, 1, 4)
	return String(CHAPTERS[c]["title"])


static func evaluate_chapter(d: Dictionary) -> int:
	var base: int = clampi(int(d.get("chapter", 1)), 1, 4)
	var clues: Array = d.get("clues", [])
	var rooms: Array = d.get("rooms_visited", [])
	var pairs: Array = d.get("contradictions", [])
	var encs: Array = d.get("encounters_cleared", [])
	var loop_ok: bool = bool(d.get("loop_cleared", false))

	var computed := 1
	var done_c1: bool = (clues.has("clue_studio_tape") or rooms.has("radio_studio")) and (clues.size() >= 2 or pairs.has("pair_radio_rule"))
	if done_c1:
		computed = 2
	var done_c2: bool = (clues.has("clue_archive_log") or rooms.has("archive_b1")) and (encs.has("archive_stalker") or pairs.has("pair_archive_rule"))
	if done_c2:
		computed = 3
	if loop_ok or clues.has("clue_loop_cleared"):
		computed = 4
	return maxi(base, computed)


static func can_unlock_true_ending(d: Dictionary) -> bool:
	var pairs: Array = d.get("contradictions", [])
	var clues: Array = d.get("clues", [])
	return pairs.size() >= 2 and bool(d.get("loop_cleared", false)) and clues.has("clue_lab_resonator")


static func current_objective(d: Dictionary) -> String:
	if bool(d.get("dawn_broken", false)):
		return "雾已散去，在晨光中自由漫游校园或按 Tab 查阅完整档案"
	var ch: int = evaluate_chapter(d)
	var clues: Array = d.get("clues", [])
	var pairs: Array = d.get("contradictions", [])
	var loop_ok: bool = bool(d.get("loop_cleared", false))
	match ch:
		1:
			if not clues.has("clue_studio_tape"):
				return "用 UV 手电/收音机查明线索，进入鼎新旧广播站查验 1998 磁带"
			return "按 Tab 在「规则推演」比对守则或再收集一处户外线索"
		2:
			if not clues.has("clue_archive_log"):
				return "前往中心图书馆 B1 密集书库，查验旧值班日志并留意追逐"
			return "按 Tab 推演 B1 书库红灯矛盾（需完成 2/3 矛盾解锁真结局）"
		3:
			if not loop_ok:
				return "进入第三教学楼回廊，在 4 轮辨识中突破 23:47 异常循环"
			return "已突破循环，前往唐敖庆地下室查验共振控制台"
		_:
			if not clues.has("clue_lab_resonator"):
				return "进入唐敖庆地下室，查验声学共振控制台"
			if pairs.size() < 2:
				return "共振台已就绪（推演满 2 条矛盾可解锁真结局，或直接抉择）"
			return "再次按 E 操作唐敖庆地下室共振控制台，迎来终局抉择"
