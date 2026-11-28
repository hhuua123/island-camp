extends Node
## v0.3 种子验证测试：100个固定种子检查出生保底、通路和关键材料。
## 运行：Godot --headless --path . tests/seed_validation.tscn

const SAMPLE_SEEDS := [
	"", "hello", "荒岛", "test01", "abc123", "sea", "forest", "mountain",
	"island", "ocean", "a", "b", "c", "x", "y", "z", "0", "1", "2", "3",
	"seed42", "seed43", "seed44", "seed45", "seed46", "seed47", "seed48",
	"seed49", "seed50", "seed51", "seed52", "seed53", "seed54", "seed55",
	"alpha", "beta", "gamma", "delta", "epsilon", "zeta", "eta", "theta",
	"苹果", "香蕉", "橙子", "西瓜", "葡萄", "草莓", "蓝莓", "芒果",
	"1234567890", "abcdefghij", "ABCDEFGHIJ", "!@#$%^&*()", "  spaces  ",
	"very-long-seed-name-for-testing-purposes-in-the-sandbox-generator",
	"n", "s", "e", "w", "north", "south", "east", "west",
	"1a2b3c", "9x8y7z", "q1w2e3r4", "p0o9i8u7", "zxcvbnm", "asdfghjkl",
	"日本語テスト", "한국어", "emoji_🏝", "underscore_seed",
	"dash-seed", "dot.seed", "num.123", "mix_1a-2b",
	"tree", "stone", "fiber", "berry", "coconut", "clay", "water", "fire",
	"raft", "sail", "anchor", "compass", "map", "treasure", "explore",
	"warm", "cold", "wet", "dry", "big", "small", "round", "sharp",
	"morning", "noon", "evening", "night", "dawn", "dusk", "midnight",
]

var total: int = 0
var failures: int = 0
var gen_ok: int = 0
var gen_fail: int = 0


func _check(case_id: String, cond: bool, detail: String = "") -> void:
	total += 1
	if cond:
		print("PASS  " + case_id)
	else:
		failures += 1
		print("FAIL  " + case_id + ("  | " + detail if not detail.is_empty() else ""))


func _ready() -> void:
	print("SEED engine=", Engine.get_version_info().get("string", "?"))
	var seeds := SAMPLE_SEEDS.duplicate()
	# 补满到100个
	for i: int in range(seeds.size(), 100):
		seeds.append("auto_" + str(i))

	for seed_text: String in seeds:
		_test_seed(seed_text)

	# 复现性测试（空种子自动随机→不做复现断言）
	_test_reproducibility("repro_test_1")
	_test_reproducibility("荒岛")
	_test_reproducibility("12345")
	_test_reproducibility("island")

	# 不同种子差异
	_test_seed_difference()

	print("========================================")
	print("种子验证：%d 项，失败 %d 项（成功 %d / 失败 %d 个种子）" % [total, failures, gen_ok, gen_fail])
	get_tree().quit(1 if failures > 0 else 0)


func _test_seed(seed_text: String) -> void:
	var gen := WorldGenerator.new()
	var ok := gen.generate_from_seed(seed_text)
	if not ok:
		gen_fail += 1
		_check("seed[%s]_generate" % seed_text, false, "生成失败")
		return
	gen_ok += 1

	# 湖泊
	var lake_count: int = gen.lake_cells.size()
	_check("seed[%s]_lake" % seed_text, lake_count >= 30, "湖泊格数 %d" % lake_count)

	# 出生点在陆地上
	_check("seed[%s]_spawn_land" % seed_text, gen.is_land(gen.spawn_cell),
			"出生点 (%d,%d) 地形 %d" % [gen.spawn_cell.x, gen.spawn_cell.y, gen.get_terrain_at(gen.spawn_cell)])

	# 出生附近有湖岸
	var shore_near := false
	for dy: int in range(-15, 16):
		for dx: int in range(-15, 16):
			var cell := gen.spawn_cell + Vector2i(dx, dy)
			if gen.is_freshwater_shore(cell):
				shore_near = true
				break
		if shore_near:
			break
	_check("seed[%s]_shore_near" % seed_text, shore_near, "出生15格内无湖岸")

	# 资源配额
	var counts: Dictionary = {}
	for r: Dictionary in gen.resources:
		var k: String = r["kind"]
		counts[k] = counts.get(k, 0) + 1
	var need_min := {"tree": 40, "stone": 25, "fiber": 30, "berry": 4, "coconut": 4}
	for kind: String in need_min:
		var n: int = counts.get(kind, 0)
		_check("seed[%s]_res_%s" % [seed_text, kind], n >= int(need_min[kind]),
				"%s 数量 %d < 最低 %d" % [kind, n, int(need_min[kind])])


func _test_reproducibility(seed_text: String) -> void:
	var g1 := WorldGenerator.new()
	g1.generate_from_seed(seed_text)
	var g2 := WorldGenerator.new()
	g2.generate_from_seed(seed_text)
	_check("repro[%s]_same_terrain" % seed_text, g1.terrain == g2.terrain,
			"地形不同")
	_check("repro[%s]_same_spawn" % seed_text, g1.spawn_cell == g2.spawn_cell)
	var r1_ids: Array = []
	for r: Dictionary in g1.resources:
		r1_ids.append(r["instance_id"])
	var r2_ids: Array = []
	for r: Dictionary in g2.resources:
		r2_ids.append(r["instance_id"])
	_check("repro[%s]_same_resources" % seed_text, r1_ids == r2_ids,
			"资源不同")


func _test_seed_difference() -> void:
	var g1 := WorldGenerator.new()
	g1.generate_from_seed("seed_a_12345")
	var g2 := WorldGenerator.new()
	g2.generate_from_seed("seed_b_67890")
	var diff_count := 0
	for i: int in range(g1.terrain.size()):
		if g1.terrain[i] != g2.terrain[i]:
			diff_count += 1
	_check("different_seeds_produce_different_terrain",
			diff_count > 100, "地形差异格数 %d（应>100）" % diff_count)
