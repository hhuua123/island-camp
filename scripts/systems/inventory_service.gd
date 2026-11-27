extends Node
## InventoryService：物资计数与原子扣料/发放。数量保持非负整数。

func has_all(cost: Dictionary[String, int]) -> bool:
	for item_id: String in cost:
		if State.inventory.get(item_id, 0) < cost[item_id]:
			return false
	return true


func missing_items(cost: Dictionary[String, int]) -> Array[String]:
	var missing: Array[String] = []
	for item_id: String in cost:
		var have: int = State.inventory.get(item_id, 0)
		if have < cost[item_id]:
			missing.append(Data.item_name(item_id) + " 缺" + str(cost[item_id] - have))
	return missing


func spend(cost: Dictionary[String, int]) -> bool:
	# 原子扣料：先整体校验再一次扣除，不产生负数。
	if not has_all(cost):
		return false
	for item_id: String in cost:
		State.inventory[item_id] = State.inventory.get(item_id, 0) - cost[item_id]
	State.inventory_changed.emit()
	return true


func grant(gain: Dictionary[String, int]) -> void:
	for item_id: String in gain:
		State.inventory[item_id] = State.inventory.get(item_id, 0) + gain[item_id]
	State.inventory_changed.emit()
