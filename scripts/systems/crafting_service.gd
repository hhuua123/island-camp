extends Node
## CraftingService：配方解锁与制作事务。制作无等待条，点击时重新校验。

func find_recipe(recipe_id: String) -> Data.RecipeDef:
	for r: Data.RecipeDef in Data.recipes:
		if r.id == recipe_id:
			return r
	return null


func is_unlocked(recipe: Data.RecipeDef) -> bool:
	for flag: String in recipe.requires:
		if flag == "has_axe" and not State.has_axe:
			return false
	return true


func can_craft(recipe: Data.RecipeDef) -> Dictionary:
	# 返回 {ok: bool, reason: String}
	if recipe == null:
		return {"ok": false, "reason": "配方不存在"}
	if recipe.max_times > 0 and recipe.sets_flag == "has_axe" and State.has_axe:
		return {"ok": false, "reason": "已拥有"}
	if not is_unlocked(recipe):
		return {"ok": false, "reason": "需要先制作石斧"}
	if not State.inventory_service.has_all(recipe.cost):
		var missing: Array[String] = State.inventory_service.missing_items(recipe.cost)
		return {"ok": false, "reason": "材料不足：" + " ".join(missing)}
	return {"ok": true, "reason": ""}


func craft(recipe_id: String) -> bool:
	var recipe := find_recipe(recipe_id)
	var check := can_craft(recipe)
	if not check["ok"]:
		State.message.emit(str(check["reason"]), "warn")
		return false
	# 原子事务：扣料 → 发产物/设标记 → 信号与存档
	if not State.inventory_service.spend(recipe.cost):
		return false
	if recipe.sets_flag == "has_axe":
		State.has_axe = true
	for item_id: String in recipe.output:
		State.inventory[item_id] = State.inventory.get(item_id, 0) + recipe.output[item_id]
	State.inventory_changed.emit()
	State.quest_changed.emit()
	State.message.emit("制作完成：" + recipe.name, "success")
	State.sfx.play("craft")
	State.notify_transaction("craft")
	return true
