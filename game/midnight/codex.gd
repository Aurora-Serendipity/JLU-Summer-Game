extends RefCounted
## Lore, clue catalog, UV decals, FM frequencies, spectral anomalies, and
## contradictory-rule deduction pairs for 《吉大午夜怪谈 · 23:47 的清湖回响》.

const SPAWN_AT := Vector2(6.0, 248.0)
const SPAWN_YAW := 0.0

const UV_CLUES := [
	{
		"id": "uv_dingxin_notice",
		"title": "鼎新广场荧光告示",
		"at": Vector2(6.0, 255.0),
		"clue": "clue_uv_schedule",
		"rule": "rule_radio_a",
		"hint": "鼎新广场南侧石砖 · UV 紫外手电",
		"note": "紫外光下浮现一行歪斜红字：“23:47 后所有校园广播均已断电，切勿相信任何播音。”",
	},
	{
		"id": "uv_qinghu_north",
		"title": "北清湖潮湿脚印",
		"at": Vector2(86.0, 569.0),
		"clue": "clue_uv_footprints",
		"rule": "rule_lake_a",
		"hint": "北清湖岸边 · UV 紫外手电",
		"note": "一串荧光湿脚印从湖水深处逆向走上石阶，旁注：“午夜的清湖没有天鹅，只有倒影。”",
	},
	{
		"id": "uv_library_steps",
		"title": "中心图书馆借阅单",
		"at": Vector2(-910.0, 1020.0),
		"clue": "clue_uv_archive_slip",
		"rule": "rule_archive_a",
		"hint": "中心图书馆北广场 · UV 紫外手电",
		"note": "湿透的旧借书单背面写着：“B1 密集书库没有红灯，若听见滑轨声请立刻闭灯。”",
	},
	{
		"id": "uv_third_gate",
		"title": "第三教学楼门廊粉笔字",
		"at": Vector2(-940.0, 1165.0),
		"clue": "clue_uv_third_hall",
		"rule": "rule_hall_a",
		"hint": "第三教学楼北草坪 · UV 紫外手电",
		"note": "荧光粉笔写着：“走廊里的挂钟如果倒走，说明你正走在第 23:47 次循环里。”",
	},
]

const FREQUENCIES := [
	{
		"id": "freq_qinghu_echo",
		"mhz": 94.7,
		"label": "FM 94.7 · 清湖值班台",
		"anchor": Vector2(90.0, 600.0),
		"clue": "clue_radio_947",
		"rule": "rule_lake_b",
		"transcript": "……滋啦……“请听清楚，23:47 清湖东岸的白羽天鹅会在雾中引路，请跟紧它的倒影……”",
	},
	{
		"id": "freq_library_whisper",
		"mhz": 101.3,
		"label": "FM 101.3 · B1 书库内线",
		"anchor": Vector2(-910.0, 1050.0),
		"clue": "clue_radio_1013",
		"rule": "rule_archive_b",
		"transcript": "……沙沙……“若书库通道亮起红灯，请保持手电常亮，那是唯一能阻止它靠近的光……”",
	},
	{
		"id": "freq_third_clock",
		"mhz": 106.5,
		"label": "FM 106.5 · 停摆校广播",
		"anchor": Vector2(-940.0, 1180.0),
		"clue": "clue_radio_1065",
		"rule": "rule_radio_b",
		"transcript": "……当——“吉大午夜试验广播正在播音，校内最后一份录音保存在鼎新旧广播站机房……”",
	},
]

const SPECTRAL_MARKS := [
	{
		"id": "spec_dingxin_clock",
		"title": "鼎新上空的 23:47 虚影钟",
		"at": Vector2(0.0, 265.0),
		"height": 5.2,
		"kind": "clock",
		"clue": "clue_spec_clock",
		"hint": "鼎新广场上空 · 幽影相机",
		"summary": "取景框中浮现出悬空的 23:47 荧光数字，指针正逆时针颤抖。",
	},
	{
		"id": "spec_qinghu_silhouette",
		"title": "北清湖倒悬信号塔",
		"at": Vector2(96.0, 596.0),
		"height": 3.2,
		"kind": "tower",
		"clue": "clue_spec_tower",
		"hint": "北清湖湖面上空 · 幽影相机",
		"summary": "幽影滤镜拍到一座倒插在湖心雾里的旧广播天线，正持续发出 94.7 MHz 脉冲。",
	},
	{
		"id": "spec_bridge_lantern",
		"title": "清湖桥提灯人影",
		"at": Vector2(68.0, 642.0),
		"height": 2.2,
		"kind": "lantern",
		"clue": "clue_spec_lantern",
		"hint": "清湖桥中段 · 幽影相机",
		"summary": "桥面雾气中显出一个抱着旧录音机的轮廓，转身指向西南方的图书馆。",
	},
]

const CLUES := {
	"clue_uv_schedule": {"title": "停电后的广播告示", "source": "UV 手电 · 鼎新广场", "summary": "公告声称 23:47 后所有校园广播均已断电，但广场附近仍能收到微弱载波。"},
	"clue_uv_footprints": {"title": "逆向登岸的湿脚印", "source": "UV 手电 · 北清湖岸", "summary": "湿脚印自湖底延伸向石阶，警示纸条称午夜清湖并无天鹅。"},
	"clue_uv_archive_slip": {"title": "泛潮的 B1 借阅单", "source": "UV 手电 · 中心图书馆", "summary": "旧借阅单记录着互相冲突的灯光守则，提示书库内有人篡改了告示。"},
	"clue_uv_third_hall": {"title": "三教门廊的循环警告", "source": "UV 手电 · 第三教学楼", "summary": "倒走的走廊挂钟意味着空间已陷入 23:47 时间回路。"},
	"clue_radio_947": {"title": "FM 94.7 湖畔呼唤", "source": "收音机 · 94.7 MHz", "summary": "一段循环播音坚称白羽天鹅会在雾中引路，与湖岸 UV 警告截然相反。"},
	"clue_radio_1013": {"title": "FM 101.3 书库守则", "source": "收音机 · 101.3 MHz", "summary": "内线广播要求红灯亮起时保持手电常亮，与旧借阅单上的指令正面冲突。"},
	"clue_radio_1065": {"title": "FM 106.5 午夜播音", "source": "收音机 · 106.5 MHz", "summary": "本应断电的校广播仍在播音，并指向鼎新旧广播站机房的最后录音。"},
	"clue_spec_clock": {"title": "悬空的 23:47 虚影钟", "source": "幽影相机 · 鼎新广场", "summary": "肉眼无法察觉的半透明时钟，凝固在 1998 年暴雨夜停播的那一分钟。"},
	"clue_spec_tower": {"title": "湖心倒悬信号塔", "source": "幽影相机 · 北清湖", "summary": "湖面下的倒影竟是旧广播发射塔，难怪所有频段都在清湖附近增强。"},
	"clue_spec_lantern": {"title": "清湖桥提灯轮廓", "source": "幽影相机 · 清湖桥", "summary": "提着旧式黄灯的值班人影没有恶意，似乎正试图把后来者引向图书馆。"},
	"clue_studio_tape": {"title": "1998 备用磁带录音", "source": "室内 · 鼎新旧广播站", "summary": "旧磁带记录着停播当晚的警告：“不要相信湖面传来的回响，真正的电源在地下室。”"},
	"clue_archive_log": {"title": "B1 书库旧值班日志", "source": "室内 · 中心图书馆 B1", "summary": "泛黄的日志证实 B1 的红灯是安全信标，引导迷途者找到唐敖庆地下的实验记录。"},
	"clue_loop_cleared": {"title": "突破 23:47 异常回廊", "source": "室内 · 第三教学楼回廊", "summary": "在 4 轮辨识中看穿了异常循环走廊，校园时间似乎开始出现细微松动。"},
	"clue_lab_resonator": {"title": "声学共振仪源头记录", "source": "室内 · 唐敖庆地下室", "summary": "共振参数锁死在 94.7 MHz / Δt = 23:47，这正是整场清湖回响的核心装置。"},
}

const RULES := {
	"rule_radio_a": {"code": "守则 A1", "source": "UV 告示", "text": "23:47 后校园广播已全面断电，不可能发出任何正常播音。"},
	"rule_radio_b": {"code": "守则 B1", "source": "FM 106.5", "text": "午夜试验广播正在正常播音，可前往旧广播站机房收听。"},
	"rule_lake_a": {"code": "守则 A2", "source": "UV 岸边字迹", "text": "午夜的清湖没有天鹅，任何湖中引路者都是倒影幻觉。"},
	"rule_lake_b": {"code": "守则 B2", "source": "FM 94.7", "text": "雾中出现的白羽天鹅会指引迷路者离开湖区，请紧随其后。"},
	"rule_archive_a": {"code": "守则 A3", "source": "UV 借阅单", "text": "B1 密集书库没有红灯，听见滑轨声必须立刻熄灭手电。"},
	"rule_archive_b": {"code": "守则 B3", "source": "FM 101.3", "text": "若 B1 书库亮起红灯，请保持手电常亮，那是唯一安全的光。"},
	"rule_hall_a": {"code": "守则 A4", "source": "UV 门廊字迹", "text": "若教学楼挂钟开始倒走，说明你正位于异常循环走廊中。"},
	"rule_studio_note": {"code": "手记 C1", "source": "广播站磁带", "text": "1998 年的值班员留下口信：湖面的回响来自地下共振装置。"},
	"rule_archive_b1_note": {"code": "手记 C2", "source": "B1 值班日志", "text": "书库红灯实为应急安全信标，绝不可因恐慌而彻底熄灯。"},
	"rule_lab_note": {"code": "手记 C3", "source": "地下仪器室", "text": "只有切断或改写 94.7 MHz 共振参数，才能终止 23:47 循环。"},
}

const CONTRADICTIONS := [
	{
		"id": "pair_radio_rule",
		"a": "rule_radio_a",
		"b": "rule_radio_b",
		"false_rule": "rule_radio_a",
		"title": "断电与播音的悖论",
		"truth": "事实是备用磁带机仍在靠蓄电池循环回放——真正的广播站并未完全沉寂。",
	},
	{
		"id": "pair_lake_rule",
		"a": "rule_lake_a",
		"b": "rule_lake_b",
		"false_rule": "rule_lake_b",
		"title": "清湖天鹅的真伪",
		"truth": "清湖岸边的逆向脚印印证了 A2：雾夜中在湖面呼唤的并非真实天鹅，切勿贸然踏水。",
	},
	{
		"id": "pair_archive_rule",
		"a": "rule_archive_a",
		"b": "rule_archive_b",
		"false_rule": "rule_archive_a",
		"title": "书库红灯之谜",
		"truth": "应急红灯确实存在，熄灭手电反而会让人迷失在滑轨通道里——保持光源冷静前行。",
	},
]

const LANDMARK_HINTS := [
	{"name": "鼎新旧广播站", "at": Vector2(0.0, 245.0), "tip": "按 E 进入机房 · 查验 1998 磁带"},
	{"name": "北清湖岸", "at": Vector2(86.0, 569.0), "tip": "UV 脚印 · FM 94.7 · 倒悬塔"},
	{"name": "清湖桥", "at": Vector2(68.0, 642.0), "tip": "幽影相机拍摄提灯轮廓"},
	{"name": "中心图书馆 B1", "at": Vector2(-926.60, 1045.23), "tip": "按 E 进入 B1 密集书库"},
	{"name": "第三教学楼回廊", "at": Vector2(-930.34, 1228.48), "tip": "按 E 进入 23:47 异常循环走廊"},
	{"name": "唐敖庆地下室", "at": Vector2(-1140.0, 900.0), "tip": "按 E 进入地下旧仪器室"},
]


static func uv_by_id(id: String) -> Dictionary:
	for item in UV_CLUES:
		if String(item["id"]) == id:
			return item
	return {}


static func freq_by_id(id: String) -> Dictionary:
	for item in FREQUENCIES:
		if String(item["id"]) == id:
			return item
	return {}


static func spectral_by_id(id: String) -> Dictionary:
	for item in SPECTRAL_MARKS:
		if String(item["id"]) == id:
			return item
	return {}


static func find_contradiction(rule_a: String, rule_b: String) -> Dictionary:
	for pair in CONTRADICTIONS:
		var a: String = String(pair["a"])
		var b: String = String(pair["b"])
		if (rule_a == a and rule_b == b) or (rule_a == b and rule_b == a):
			return pair
	return {}
