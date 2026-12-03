# scripts/systems/level_up_system.gd
# Gera e aplica as 3 ofertas de level up do protótipo (GDD v3.0, seção 6.1):
#   A) atributo FOR/DEX/CON (+2)        → fallback: proficiência
#   B) arma faltante (Machado) ou proficiência
#   C) infusão Fogo/Raio em arma identificada (até III) → fallback: proficiência distinta
# Nunca oferece item sem efeito. Ordem final embaralhada.
class_name LevelUpSystem
extends RefCounted

const ATTR_INFO: Dictionary = {
	"FOR": {"name": "Força", "desc": "+2 FOR · mais dano físico e empurrão; fortalece a Maestria de Troca."},
	"DEX": {"name": "Destreza", "desc": "+2 DEX · ataques, movimento, crítico, Esquiva (+3%) e recarga do Dash."},
	"CON": {"name": "Constituição", "desc": "+2 CON · +10 HP máximo, regeneração e Tenacidade (+4%)."},
}


static func generate_offers() -> Array:
	var offers: Array = []
	var used_profs: Array = []

	# A) Atributo
	var attrs: Array = []
	for a in ["FOR", "DEX", "CON"]:
		if RunData.get_attribute(a) < RunData.MAX_ATTRIBUTE:
			attrs.append(a)
	if not attrs.is_empty():
		var attr: String = attrs.pick_random()
		offers.append({
			"kind": "attribute", "attr": attr,
			"title": "%s (%d → %d)" % [ATTR_INFO[attr]["name"], RunData.get_attribute(attr), mini(RunData.get_attribute(attr) + 2, RunData.MAX_ATTRIBUTE)],
			"desc": ATTR_INFO[attr]["desc"], "tag": "ATRIBUTO", "color": Color(0.95, 0.8, 0.45),
		})
	else:
		_append_prof(offers, used_profs)

	# B) Arma faltante ou proficiência
	if not RunData.has_weapon_type(WeaponData.WeaponType.AXE) and RunData.first_empty_slot() >= 0:
		offers.append({
			"kind": "weapon", "path": RunData.WEAPON_AXE,
			"title": "Machado Pesado",
			"desc": "Nova arma: golpes lentos e pesados; o 3º golpe é um giro de 360°.",
			"tag": "ARMA", "color": Color(1.0, 0.7, 0.4),
		})
	else:
		_append_prof(offers, used_profs)

	# C) Infusão
	var inf_offer: Dictionary = _infusion_offer()
	if not inf_offer.is_empty():
		offers.append(inf_offer)
	else:
		_append_prof(offers, used_profs)

	# Garantia final: sempre 3 opções úteis
	while offers.size() < 3:
		if not _append_prof(offers, used_profs):
			break
	var fillers: Array = [
		{"kind": "heal", "title": "Poção Restauradora", "desc": "Recupera 35% do HP máximo.", "tag": "CONSUMÍVEL", "color": Color(0.5, 1.0, 0.6)},
		{"kind": "gold", "title": "Bolsa de Ouro", "desc": "+15 de ouro para a taverna.", "tag": "TESOURO", "color": Color(1.0, 0.85, 0.3)},
		{"kind": "heal", "title": "Pão de Taverna", "desc": "Recupera 35% do HP máximo.", "tag": "CONSUMÍVEL", "color": Color(0.5, 1.0, 0.6)},
	]
	var fi: int = 0
	while offers.size() < 3 and fi < fillers.size():
		offers.append(fillers[fi])
		fi += 1
	offers.shuffle()
	return offers


static func _append_prof(offers: Array, used: Array) -> bool:
	var pool: Array = []
	for id in RunData.PROFICIENCIES.keys():
		if id in used:
			continue
		if RunData.is_proficiency_eligible(id):
			pool.append(id)
	if pool.is_empty():
		return false
	var pick: String = pool.pick_random()
	used.append(pick)
	var def: Dictionary = RunData.PROFICIENCIES[pick]
	var lvl: int = RunData.get_proficiency(pick)
	offers.append({
		"kind": "proficiency", "id": pick,
		"title": "%s %s" % [def["name"], _roman(lvl + 1)],
		"desc": def["desc"], "tag": "PROFICIÊNCIA", "color": Color(0.7, 0.85, 1.0),
	})
	return true


static func _infusion_offer() -> Dictionary:
	var candidates: Array = []
	for slot in range(RunData.MAX_WEAPON_SLOTS):
		var w: WeaponData = RunData.get_weapon(slot)
		if w == null:
			continue
		var inf: Dictionary = RunData.get_infusion(slot)
		if inf.is_empty():
			for element in ["fire", "lightning"]:
				if RunData.element_slot(element) < 0:
					candidates.append({"slot": slot, "element": element, "level": 1})
		elif int(inf["level"]) < RunData.MAX_INFUSION_LEVEL:
			# Evoluções pesam o dobro: o caminho até Plasma é perceptível
			var up: Dictionary = {"slot": slot, "element": inf["element"], "level": int(inf["level"]) + 1}
			candidates.append(up)
			candidates.append(up)
	if candidates.is_empty():
		return {}
	var c: Dictionary = candidates.pick_random()
	var w2: WeaponData = RunData.get_weapon(int(c["slot"]))
	var element: String = c["element"]
	var lvl: int = int(c["level"])
	var desc: String = ""
	if element == "fire":
		desc = "Golpes incendeiam o alvo: %d de dano a cada 0,5 s por 2 s." % (2 + lvl * 2)
	else:
		desc = "Golpes saltam em raio para %d inimigo(s) próximo(s) com 45%% do dano." % lvl
	if lvl == RunData.MAX_INFUSION_LEVEL:
		desc += " Nível máximo: com Fogo III e Raio III em armas diferentes, desperta PLASMA."
	return {
		"kind": "infusion", "slot": int(c["slot"]), "element": element,
		"title": "Infusão de %s %s — %s" % [RunData.ELEMENT_NAMES[element], _roman(lvl), w2.weapon_name],
		"desc": desc, "tag": "INFUSÃO", "color": RunData.ELEMENT_COLORS[element],
	}


static func apply_offer(offer: Dictionary) -> void:
	match String(offer.get("kind", "")):
		"attribute":
			RunData.add_attribute(offer["attr"], 2)
		"weapon":
			var slot: int = RunData.first_empty_slot()
			if slot >= 0:
				RunData.equip_weapon(load(offer["path"]), slot)
		"proficiency":
			RunData.add_proficiency(offer["id"])
		"infusion":
			RunData.apply_infusion(int(offer["slot"]), offer["element"])
		"heal":
			RunData.hp = minf(RunData.hp + RunData.max_hp * 0.35, RunData.max_hp)
			EventBus.emit_signal("hero_hp_changed", int(ceil(RunData.hp)), RunData.max_hp)
		"gold":
			RunData.add_gold(15)
		"chest_bonus":
			RunData.add_gold(int(offer.get("gold_amount", 25)))
			RunData.rerolls_left += int(offer.get("reroll_amount", 1))


static func generate_chest_offers() -> Array:
	# Ofertas de baú: garante arma faltante (Lança ou Machado) como 1ª opção + 2 melhorias fortes;
	# se todas as 3 armas estiverem equipadas, oferece 3 upgrades de alto valor sem desperdiçar o baú.
	var offers: Array = []
	var used_profs: Array = []
	if RunData.first_empty_slot() >= 0:
		if not RunData.has_weapon_type(WeaponData.WeaponType.SPEAR):
			offers.append({
				"kind": "weapon", "path": RunData.WEAPON_SPEAR,
				"title": "Lança",
				"desc": "Nova arma do baú: longo alcance e combo de 5 estocadas com avanço final.",
				"tag": "BAÚ · ARMA", "color": Color(0.55, 0.9, 1.0),
			})
		elif not RunData.has_weapon_type(WeaponData.WeaponType.AXE):
			offers.append({
				"kind": "weapon", "path": RunData.WEAPON_AXE,
				"title": "Machado Pesado",
				"desc": "Nova arma do baú: golpes pesados e giro 360° no 3º golpe.",
				"tag": "BAÚ · ARMA", "color": Color(1.0, 0.7, 0.4),
			})

	var inf_offer: Dictionary = _infusion_offer()
	if not inf_offer.is_empty():
		offers.append(inf_offer)

	var attrs: Array = []
	for a in ["FOR", "DEX", "CON"]:
		if RunData.get_attribute(a) < RunData.MAX_ATTRIBUTE:
			attrs.append(a)
	if not attrs.is_empty():
		var attr: String = attrs.pick_random()
		offers.append({
			"kind": "attribute", "attr": attr,
			"title": "%s (%d → %d)" % [ATTR_INFO[attr]["name"], RunData.get_attribute(attr), mini(RunData.get_attribute(attr) + 2, RunData.MAX_ATTRIBUTE)],
			"desc": ATTR_INFO[attr]["desc"], "tag": "BAÚ · ATRIBUTO", "color": Color(0.95, 0.8, 0.45),
		})

	while offers.size() < 3:
		if not _append_prof(offers, used_profs):
			break

	if offers.size() < 3:
		offers.append({
			"kind": "chest_bonus", "gold_amount": 25, "reroll_amount": 1,
			"title": "Espólio Real (+25 Ouro · +1 Reroll)",
			"desc": "+25 de ouro para a run e +1 Reroll para usar em escolhas de nível.",
			"tag": "BAÚ · TESOURO", "color": Color(1.0, 0.85, 0.35),
		})
	if offers.size() < 3:
		offers.append({"kind": "heal", "title": "Elixir Antigo", "desc": "Recupera 35% do HP máximo.", "tag": "BAÚ · CURA", "color": Color(0.5, 1.0, 0.6)})
	if offers.size() < 3:
		offers.append({"kind": "chest_bonus", "gold_amount": 35, "reroll_amount": 0, "title": "Cofre de Moedas (+35 Ouro)", "desc": "+35 de ouro extra para levar à taverna.", "tag": "BAÚ · OURO", "color": Color(1.0, 0.85, 0.3)})
	return offers


static func _roman(n: int) -> String:
	var r: Array = ["", "I", "II", "III", "IV", "V"]
	return r[clampi(n, 0, 5)]
