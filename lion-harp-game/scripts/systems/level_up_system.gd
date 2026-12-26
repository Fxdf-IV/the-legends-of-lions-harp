# scripts/systems/level_up_system.gd
# Gera e aplica as 3 ofertas de level up do protótipo (GDD v3.0, seção 6.1):
#   A) atributo do herói (+2/+3 em Ápice) → fallback: proficiência
#   B) arma/magia faltante ou proficiência (ou Reforja em Mestre da Harpa)
#   C) infusão elemental (até III), evolução de Kit nos marcos Lv 5/12 ou proficiência distinta
# Nunca oferece item sem efeito. Ordem final embaralhada.
class_name LevelUpSystem
extends RefCounted

const ATTR_INFO: Dictionary = {
	"FOR": {"name": "Força", "desc": "+2 FOR · mais dano físico e empurrão; fortalece a Maestria de Troca."},
	"DEX": {"name": "Destreza", "desc": "+2 DEX · ataques, movimento, crítico, Esquiva (+3%) e recarga do Dash."},
	"CON": {"name": "Constituição", "desc": "+2 CON · +10 HP máximo, regeneração e Tenacidade (+4%)."},
	"INT": {"name": "Inteligência", "desc": "+2 INT · mais dano arcano/elemental e recarga menor do Blink."},
	"WIS": {"name": "Sabedoria", "desc": "+2 WIS · mais repulsão, área da Onda, carga da Ultimate e alcance de coleta."},
	"CHA": {"name": "Carisma", "desc": "+2 CHA · mais ouro, descontos no Mercador e chance de dobro de Fluxo Arcano."},
}

const FUSION_PAIRS: Array = [
	{"id": "plasma", "name": "Plasma", "a": "fire", "b": "lightning"},
	{"id": "frost_thunder", "name": "Gelo-Trovão", "a": "ice", "b": "lightning"},
	{"id": "acid_venom", "name": "Veneno Ácido", "a": "poison", "b": "fire"},
]


static func _hero_attrs() -> Array:
	if RunData.hero_type == "mage":
		return ["INT", "WIS", "CHA", "CON"]
	if RunData.hero_type == "rogue":
		return ["DEX", "FOR", "WIS", "CON"]
	if RunData.hero_type == "paladin":
		return ["FOR", "CON", "WIS", "DEX"]
	if RunData.hero_type == "cleric":
		return ["WIS", "CHA", "CON", "FOR"]
	return ["FOR", "DEX", "CON"]


static func generate_offers(count: int = 3) -> Array:
	var offers: Array = []
	var used_profs: Array = []
	var milestone: Dictionary = RunData.get_level_milestone_info(RunData.current_level)
	var m_focus: String = String(milestone.get("focus", ""))
	var m_level: int = int(milestone.get("level", 0))
	var target_count: int = maxi(1, count)

	# A) Atributo (impulso +3 rumo ao Ápice nos marcos Lv 10 e Lv 15)
	var attrs: Array = []
	for a in _hero_attrs():
		if RunData.get_attribute(a) < RunData.MAX_ATTRIBUTE:
			attrs.append(a)
	if m_focus == "apex" and not attrs.is_empty():
		var best_attr: String = String(attrs[0])
		var best_val: int = RunData.get_attribute(best_attr)
		for a in attrs:
			var v: int = RunData.get_attribute(String(a))
			if v > best_val:
				best_val = v
				best_attr = String(a)
		var amt: int = mini(3, RunData.MAX_ATTRIBUTE - best_val)
		var next_val: int = best_val + amt
		offers.append({
			"kind": "attribute", "attr": best_attr, "amount": amt,
			"title": "%s (%d → %d)" % [ATTR_INFO[best_attr]["name"], best_val, next_val],
			"desc": "+%d %s (impulso de Ápice) · %s" % [amt, best_attr, String(ATTR_INFO[best_attr]["desc"]).substr(String(ATTR_INFO[best_attr]["desc"]).find("·") + 2)],
			"tag": "ÁPICE +%d" % amt,
			"color": Color(1.0, 0.84, 0.38),
			"milestone_tag": "★ MARCO NV %d · ÁPICE" % m_level,
		})
	elif not attrs.is_empty():
		if attrs.size() >= 2 and randf() < 0.35:
			attrs.shuffle()
			var attr_a: String = String(attrs[0])
			var attr_b: String = String(attrs[1])
			offers.append({
				"kind": "attribute_split", "attr_a": attr_a, "attr_b": attr_b,
				"title": "Treino Híbrido: +1 %s / +1 %s" % [attr_a, attr_b],
				"desc": "%s (%d→%d) e %s (%d→%d)." % [
					ATTR_INFO[attr_a]["name"], RunData.get_attribute(attr_a), mini(RunData.get_attribute(attr_a) + 1, RunData.MAX_ATTRIBUTE),
					ATTR_INFO[attr_b]["name"], RunData.get_attribute(attr_b), mini(RunData.get_attribute(attr_b) + 1, RunData.MAX_ATTRIBUTE),
				],
				"tag": "ATRIBUTO +1/+1", "color": Color(0.95, 0.84, 0.50),
			})
		else:
			var attr: String = attrs.pick_random()
			offers.append({
				"kind": "attribute", "attr": attr, "amount": 2,
				"title": "%s (%d → %d)" % [ATTR_INFO[attr]["name"], RunData.get_attribute(attr), mini(RunData.get_attribute(attr) + 2, RunData.MAX_ATTRIBUTE)],
				"desc": ATTR_INFO[attr]["desc"], "tag": "ATRIBUTO", "color": Color(0.95, 0.8, 0.45),
			})
	else:
		var kit_fallback: Dictionary = _pick_kit_upgrade_offer("", m_level == 10 or m_level == 15) if m_focus == "apex" else {}
		if not kit_fallback.is_empty():
			offers.append(kit_fallback)
		else:
			_append_prof(offers, used_profs)

	# B) Arma/Magia faltante, Reforja em Mestre da Harpa (Lv 12 com slots cheios) ou proficiência
	var weapon_offer: Dictionary = _weapon_offer()
	if not weapon_offer.is_empty():
		if m_focus == "arsenal":
			weapon_offer["milestone_tag"] = "★ MARCO NV %d · ARSENAL" % m_level
		offers.append(weapon_offer)
	elif m_focus == "mastery":
		var reforge_offer: Dictionary = _reforge_offer(RunData.active_slot, "MARCO · REFORJA")
		if not reforge_offer.is_empty():
			reforge_offer["milestone_tag"] = "★ MARCO NV %d · REFORJA" % m_level
			offers.append(reforge_offer)
		else:
			_append_prof(offers, used_profs)
	else:
		_append_prof(offers, used_profs)

	# C) Marco de Kit (Lv 5), Convergência Elemental (Lv 8), Mestre da Harpa (Lv 12) ou Infusão padrão
	var slot_c_done: bool = false
	if m_focus == "kit":
		var kit_off: Dictionary = _pick_kit_upgrade_offer("", false)
		if not kit_off.is_empty():
			kit_off["milestone_tag"] = "★ MARCO NV %d · KIT" % m_level
			offers.append(kit_off)
			slot_c_done = true
	elif m_focus == "mastery":
		var fusion_inf: Dictionary = _infusion_offer(true, true)
		if not fusion_inf.is_empty():
			offers.append(fusion_inf)
			slot_c_done = true
		else:
			var kit_m: Dictionary = _pick_kit_upgrade_offer("", true)
			if not kit_m.is_empty():
				kit_m["milestone_tag"] = "★ MARCO NV %d · KIT" % m_level
				offers.append(kit_m)
				slot_c_done = true

	if not slot_c_done:
		var inf_offer: Dictionary = _infusion_offer(m_focus == "infusion", false)
		if not inf_offer.is_empty():
			if m_focus == "infusion" and String(inf_offer.get("milestone_tag", "")) == "":
				inf_offer["milestone_tag"] = "★ MARCO NV %d · ELEMENTO" % m_level
			offers.append(inf_offer)
		elif m_focus == "apex":
			var kit_ap: Dictionary = _pick_kit_upgrade_offer("", true)
			if not kit_ap.is_empty():
				kit_ap["milestone_tag"] = "★ MARCO NV %d · KIT" % m_level
				offers.append(kit_ap)
			else:
				_append_prof(offers, used_profs)
		else:
			_append_prof(offers, used_profs)

	# Garantia final: sempre `target_count` opções úteis
	while offers.size() < target_count:
		if not _append_prof(offers, used_profs):
			break
	var fillers: Array = [
		{"kind": "heal", "title": "Poção Restauradora", "desc": "Recupera 35% do HP máximo.", "tag": "CONSUMÍVEL", "color": Color(0.5, 1.0, 0.6)},
		{"kind": "gold", "title": "Bolsa de Ouro", "desc": "+15 de ouro para a taverna.", "tag": "TESOURO", "color": Color(1.0, 0.85, 0.3)},
		{"kind": "heal", "title": "Pão de Taverna", "desc": "Recupera 35% do HP máximo.", "tag": "CONSUMÍVEL", "color": Color(0.5, 1.0, 0.6)},
	]
	var fi: int = 0
	while offers.size() < target_count and fi < fillers.size():
		offers.append((fillers[fi] as Dictionary).duplicate())
		fi += 1

	offers.shuffle()
	var enriched: Array = []
	for off in offers.slice(0, target_count):
		enriched.append(_enrich_offer(off, milestone))
	return enriched


static func _weapon_offer() -> Dictionary:
	if RunData.first_empty_slot() < 0:
		return {}
	if RunData.hero_type == "mage":
		var cand_spells: Array = []
		for sd in RunData.EDWIN_SPELLS:
			if not RunData.has_weapon_path(String(sd["path"])):
				cand_spells.append(sd)
		if not cand_spells.is_empty():
			var pick_sp: Dictionary = cand_spells.pick_random()
			return {
				"kind": "weapon", "path": String(pick_sp["path"]),
				"title": String(pick_sp["title"]),
				"desc": "Nova magia arcana: %s" % String(pick_sp["desc"]),
				"tag": "MAGIA", "color": pick_sp["color"],
			}
		return {}
	elif RunData.hero_type == "rogue" and not RunData.has_weapon_type(WeaponData.WeaponType.THROWING):
		return {
			"kind": "weapon", "path": RunData.WEAPON_KNIVES,
			"title": "Facas de Arremesso",
			"desc": "Nova arma à distância: facas velozes e leque triplo no 3º arremesso.",
			"tag": "ARMA", "color": Color(0.80, 0.84, 0.90),
		}
	elif RunData.hero_type == "paladin" and not RunData.has_weapon_type(WeaponData.WeaponType.HAMMER):
		return {
			"kind": "weapon", "path": RunData.WEAPON_HAMMER,
			"title": "Martelo da Aurora",
			"desc": "Nova arma pesada: esmagamento em área com atordoamento no 3º golpe.",
			"tag": "ARMA", "color": Color(1.0, 0.72, 0.30),
		}
	elif RunData.hero_type == "cleric" and not RunData.has_weapon_type(WeaponData.WeaponType.ORB):
		return {
			"kind": "weapon", "path": RunData.WEAPON_GUIDING_BOLT,
			"title": "Raio Guiado",
			"desc": "Nova magia sagrada: projétil luminoso de longo alcance com perfuração.",
			"tag": "ARMA", "color": Color(0.7, 0.96, 1.0),
		}
	elif RunData.hero_type == "azlan" and not RunData.has_weapon_type(WeaponData.WeaponType.AXE):
		return {
			"kind": "weapon", "path": RunData.WEAPON_AXE,
			"title": "Machado Pesado",
			"desc": "Nova arma: golpes lentos e pesados; o 3º golpe é um giro de 360°.",
			"tag": "ARMA", "color": Color(1.0, 0.7, 0.4),
		}
	return {}


static func _reforge_offer(slot: int, tag: String) -> Dictionary:
	var cur_w: WeaponData = RunData.get_weapon(slot)
	var r_lv: int = int(RunData.slot_reforge_levels[slot]) if slot >= 0 and slot < RunData.slot_reforge_levels.size() else 0
	if cur_w == null or r_lv >= 5:
		return {}
	return {
		"kind": "weapon_reforge", "slot": slot,
		"title": "Reforjar %s (+%d)" % [cur_w.weapon_name, r_lv + 1],
		"desc": "+12%% de dano permanente nesta run para o slot %d." % (slot + 1),
		"tag": tag, "color": Color(1.0, 0.78, 0.35),
	}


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


static func _infusion_offer(prefer_upgrade: bool = false, require_max_level: bool = false) -> Dictionary:
	var upgrades: Array = []
	var max_upgrades: Array = []
	var fresh: Array = []
	for slot in range(RunData.MAX_WEAPON_SLOTS):
		var w: WeaponData = RunData.get_weapon(slot)
		if w == null:
			continue
		var inf: Dictionary = RunData.get_infusion(slot)
		if inf.is_empty():
			for element in ["fire", "lightning", "ice", "poison"]:
				if RunData.element_slot(element) < 0:
					fresh.append({"slot": slot, "element": element, "level": 1})
		elif int(inf["level"]) < RunData.MAX_INFUSION_LEVEL:
			var next_lv: int = int(inf["level"]) + 1
			var up: Dictionary = {"slot": slot, "element": inf["element"], "level": next_lv}
			upgrades.append(up)
			if next_lv >= RunData.MAX_INFUSION_LEVEL:
				max_upgrades.append(up)
	var pool: Array = []
	if require_max_level:
		pool = max_upgrades
	elif prefer_upgrade and not upgrades.is_empty():
		pool = max_upgrades if not max_upgrades.is_empty() else upgrades
	else:
		pool.append_array(fresh)
		for up in upgrades:
			# Evoluções pesam o dobro: o caminho até Fusões Elite é perceptível
			pool.append(up)
			pool.append(up)
	if pool.is_empty():
		return {}
	var c: Dictionary = pool.pick_random()
	var w2: WeaponData = RunData.get_weapon(int(c["slot"]))
	var element: String = String(c["element"])
	var lvl: int = int(c["level"])
	var desc: String = ""
	match element:
		"fire":
			desc = "Golpes incendeiam o alvo: %d de dano a cada 0,5 s por 2 s." % (2 + lvl * 2)
			if lvl == RunData.MAX_INFUSION_LEVEL:
				desc += " Máx: Fogo III + Raio III = PLASMA · Fogo III + Veneno III = VENENO ÁCIDO."
		"lightning":
			desc = "Golpes saltam em raio para %d inimigo(s) próximo(s) com 45%% do dano." % lvl
			if lvl == RunData.MAX_INFUSION_LEVEL:
				desc += " Máx: Raio III + Fogo III = PLASMA · Raio III + Gelo III = GELO-TROVÃO."
		"ice":
			desc = "Golpes resfriam inimigos (-%d%% vel. por 2,5 s)." % (15 + lvl * 8)
			if lvl == RunData.MAX_INFUSION_LEVEL:
				desc += " Máx: Gelo III + Raio III = GELO-TROVÃO (paralisa com crítico garantido)."
		"poison":
			desc = "Golpes envenenam e corroem: %d de dano/tick e +%d%% dano sofrido." % [2 + lvl * 2, 6 + lvl * 4]
			if lvl == RunData.MAX_INFUSION_LEVEL:
				desc += " Máx: Veneno III + Fogo III = VENENO ÁCIDO (detona corrosão em área)."
	return {
		"kind": "infusion", "slot": int(c["slot"]), "element": element, "next_level": lvl,
		"title": "Infusão de %s %s — %s" % [RunData.ELEMENT_NAMES[element], _roman(lvl), w2.weapon_name],
		"desc": desc, "tag": "INFUSÃO", "color": RunData.ELEMENT_COLORS[element],
	}


static func apply_offer(offer: Dictionary) -> void:
	match String(offer.get("kind", "")):
		"attribute":
			RunData.add_attribute(offer["attr"], int(offer.get("amount", 2)))
		"attribute_split":
			RunData.add_attribute(offer["attr_a"], 1)
			RunData.add_attribute(offer["attr_b"], 1)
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
		"kit_upgrade":
			var key: String = String(offer.get("key", ""))
			if RunData.kit_levels.has(key):
				RunData.kit_levels[key] = mini(int(RunData.kit_levels[key]) + 1, RunData.MAX_KIT_LEVEL)
		"merchant_heal":
			var cost_h: int = int(offer.get("cost", 0))
			if RunData.gold >= cost_h:
				RunData.gold -= cost_h
				EventBus.emit_signal("gold_changed", RunData.gold)
				RunData.hp = RunData.max_hp
				RunData.ultimate_charge = minf(100.0, RunData.ultimate_charge + 35.0)
				EventBus.emit_signal("hero_hp_changed", int(ceil(RunData.hp)), RunData.max_hp)
				EventBus.emit_signal("ultimate_charge_changed", RunData.ultimate_charge)
		"merchant_might":
			var cost_m: int = int(offer.get("cost", 0))
			if RunData.gold >= cost_m:
				RunData.gold -= cost_m
				EventBus.emit_signal("gold_changed", RunData.gold)
				RunData.merchant_damage_bonus += 0.15
		"merchant_reroll":
			var cost_r: int = int(offer.get("cost", 0))
			if RunData.gold >= cost_r:
				RunData.gold -= cost_r
				EventBus.emit_signal("gold_changed", RunData.gold)
				RunData.rerolls_left += 2
		"merchant_crystal":
			var cost_c: int = int(offer.get("cost", 0))
			if RunData.gold >= cost_c:
				RunData.gold -= cost_c
				EventBus.emit_signal("gold_changed", RunData.gold)
				RunData.has_escape_crystal = true
		"lore_archive":
			var lore_id: String = String(offer.get("lore_id", ""))
			if lore_id != "" and SaveManager.has_method("unlock_lore"):
				SaveManager.unlock_lore(lore_id)
				RunData.lore_found_in_run = lore_id
			SaveManager.data["xp"] = SaveManager.get_value("xp") + 25
			SaveManager.save_game()
			RunData.rerolls_left += 1
		"lore_absorb":
			RunData.hp = minf(RunData.hp + RunData.max_hp * 0.25, RunData.max_hp)
			EventBus.emit_signal("hero_hp_changed", int(ceil(RunData.hp)), RunData.max_hp)
			var primary_attrs: Array = _hero_attrs()
			var a0: String = String(primary_attrs[0]) if primary_attrs.size() > 0 else "FOR"
			var a1: String = String(primary_attrs[1]) if primary_attrs.size() > 1 else "DEX"
			RunData.add_attribute(a0, 1)
			RunData.add_attribute(a1, 1)
			RunData.add_gold(20)
		"weapon_reforge":
			var r_slot: int = clampi(int(offer.get("slot", RunData.active_slot)), 0, RunData.MAX_WEAPON_SLOTS - 1)
			RunData.reforge_weapon_slot(r_slot)
		"swap_infusion":
			var fs: int = int(offer.get("from_slot", 0))
			var ts: int = int(offer.get("to_slot", 1))
			RunData.transfer_infusion(fs, ts)


static func generate_chest_offers() -> Array:
	# Ofertas de baú: garante arma faltante (Lança ou Machado) como 1ª opção + 2 melhorias fortes;
	# se todas as 3 armas estiverem equipadas, oferece 3 upgrades de alto valor sem desperdiçar o baú.
	var offers: Array = []
	var used_profs: Array = []
	if RunData.first_empty_slot() >= 0:
		if RunData.hero_type == "mage":
			var cand_chest: Array = []
			for sd in RunData.EDWIN_SPELLS:
				if not RunData.has_weapon_path(String(sd["path"])):
					cand_chest.append(sd)
			if not cand_chest.is_empty():
				var pick_c: Dictionary = cand_chest.pick_random()
				offers.append({
					"kind": "weapon", "path": String(pick_c["path"]),
					"title": String(pick_c["title"]),
					"desc": "Nova magia do baú: %s" % String(pick_c["desc"]),
					"tag": "BAÚ · MAGIA", "color": pick_c["color"],
				})
		elif RunData.hero_type == "rogue":
			if not RunData.has_weapon_type(WeaponData.WeaponType.CROSSBOW):
				offers.append({
					"kind": "weapon", "path": RunData.WEAPON_CROSSBOW,
					"title": "Besta Leve",
					"desc": "Nova arma do baú: virotes que atravessam o alvo; o 3º disparo perfura até 3.",
					"tag": "BAÚ · ARMA", "color": Color(1.0, 0.58, 0.42),
				})
			elif not RunData.has_weapon_type(WeaponData.WeaponType.THROWING):
				offers.append({
					"kind": "weapon", "path": RunData.WEAPON_KNIVES,
					"title": "Facas de Arremesso",
					"desc": "Nova arma do baú: facas velozes e leque triplo.",
					"tag": "BAÚ · ARMA", "color": Color(0.80, 0.84, 0.90),
				})
		elif RunData.hero_type == "paladin":
			if not RunData.has_weapon_type(WeaponData.WeaponType.SPEAR):
				offers.append({
					"kind": "weapon", "path": RunData.WEAPON_BASTION_SPEAR,
					"title": "Lança do Bastião",
					"desc": "Nova arma do baú: estocadas sagradas de longo alcance em linha reta.",
					"tag": "BAÚ · ARMA", "color": Color(0.62, 0.86, 1.0),
				})
			elif not RunData.has_weapon_type(WeaponData.WeaponType.HAMMER):
				offers.append({
					"kind": "weapon", "path": RunData.WEAPON_HAMMER,
					"title": "Martelo da Aurora",
					"desc": "Nova arma do baú: impacto massivo com atordoamento em área.",
					"tag": "BAÚ · ARMA", "color": Color(1.0, 0.72, 0.30),
				})
		elif RunData.hero_type == "cleric":
			if not RunData.has_weapon_type(WeaponData.WeaponType.MACE):
				offers.append({
					"kind": "weapon", "path": RunData.WEAPON_RADIANT_MACE,
					"title": "Maça do Oráculo",
					"desc": "Nova arma do baú: arco sagrado cujo golpe final cura e ativa o Conduíte.",
					"tag": "BAÚ · ARMA", "color": Color(1.0, 0.86, 0.38),
				})
			elif not RunData.has_weapon_type(WeaponData.WeaponType.ORB):
				offers.append({
					"kind": "weapon", "path": RunData.WEAPON_GUIDING_BOLT,
					"title": "Raio Guiado",
					"desc": "Nova magia do baú: projétil radiante de longo alcance.",
					"tag": "BAÚ · ARMA", "color": Color(0.7, 0.96, 1.0),
				})
		elif not RunData.has_weapon_type(WeaponData.WeaponType.SPEAR):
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
	else:
		# 3 slots cheios: oferece Reforja (+12% dano no slot ativo) e Transferência/Troca de Infusão
		var reforge_off: Dictionary = _reforge_offer(RunData.active_slot, "BAÚ · REFORJA")
		if not reforge_off.is_empty():
			offers.append(reforge_off)
		var inf_slot: int = -1
		var other_slot: int = -1
		for si in range(RunData.MAX_WEAPON_SLOTS):
			if RunData.get_weapon(si) != null and not RunData.get_infusion(si).is_empty():
				inf_slot = si
				break
		if inf_slot >= 0:
			for sj in range(RunData.MAX_WEAPON_SLOTS):
				if sj != inf_slot and RunData.get_weapon(sj) != null:
					other_slot = sj
					break
		if inf_slot >= 0 and other_slot >= 0:
			var w_from: WeaponData = RunData.get_weapon(inf_slot)
			var w_to: WeaponData = RunData.get_weapon(other_slot)
			offers.append({
				"kind": "swap_infusion", "from_slot": inf_slot, "to_slot": other_slot,
				"title": "Transferir Infusão (%d ↔ %d)" % [inf_slot + 1, other_slot + 1],
				"desc": "Troca as infusões entre %s e %s para reorganizar sinergias." % [w_from.weapon_name, w_to.weapon_name],
				"tag": "BAÚ · SÍNTESE", "color": Color(0.55, 0.92, 1.0),
			})

	var inf_offer: Dictionary = _infusion_offer()
	if not inf_offer.is_empty():
		offers.append(inf_offer)

	var attrs: Array = []
	for a in _hero_attrs():
		if RunData.get_attribute(a) < RunData.MAX_ATTRIBUTE:
			attrs.append(a)
	if not attrs.is_empty():
		var attr: String = attrs.pick_random()
		offers.append({
			"kind": "attribute", "attr": attr, "amount": 2,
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
	var enriched: Array = []
	for off in offers:
		enriched.append(_enrich_offer(off))
	return enriched


static func _kit_upgrade_defs() -> Dictionary:
	if RunData.hero_type == "mage":
		return {
			"dash": {
				2: {"title": "Blink Arcano II", "desc": "Alcance do teleporte +20% e recarga reduzida (0,85 s)."},
				3: {"title": "Blink Arcano III (Ruptura)", "desc": "EVOLUÇÃO MÁXIMA: Teleporte libera explosão rúnica na origem causando dano em área."},
			},
			"passive": {
				2: {"title": "Fluxo Arcano II", "desc": "Ativa poder dobrado com apenas 4 acúmulos de Mana (antes 5)."},
				3: {"title": "Fluxo Arcano III (Sobrecarga)", "desc": "EVOLUÇÃO MÁXIMA: Onda com Fluxo reduz recarga em 35% e atordoa inimigos."},
			},
			"active": {
				2: {"title": "Onda de Choque II", "desc": "Recarga 4,2 s, +25% de dano e Vulnerabilidade de 4 s."},
				3: {"title": "Onda de Choque III (Nova Astral)", "desc": "EVOLUÇÃO MÁXIMA: Recarga 3,2 s e controle ampliado em área."},
			},
		}
	elif RunData.hero_type == "rogue":
		return {
			"dash": {
				2: {"title": "Passo de Sombra II", "desc": "Dash 20% mais longo e recarga por carga reduzida (0,85 s)."},
				3: {"title": "Passo de Sombra III (3 Cargas)", "desc": "EVOLUÇÃO MÁXIMA: Concede 3 cargas máximas de Passo de Sombra e recarga 0,7 s."},
			},
			"passive": {
				2: {"title": "Oportunista II", "desc": "Críticos pelas costas ou saindo da furtividade causam +25% de dano extra."},
				3: {"title": "Oportunista III (Execução)", "desc": "EVOLUÇÃO MÁXIMA: +45% de dano Oportunista e +80% carga de X-Strike por crítico."},
			},
			"active": {
				2: {"title": "Bomba de Fumaça II", "desc": "Invisibilidade dura 3,2 s e recarga cai para 5,2 s."},
				3: {"title": "Bomba de Fumaça III (Véu Negro)", "desc": "EVOLUÇÃO MÁXIMA: furtividade por 3,8 s, raio 195 px e recarga de 4,0 s."},
			},
		}
	elif RunData.hero_type == "paladin":
		return {
			"dash": {
				2: {"title": "Investida de Escudo II", "desc": "Recarga reduzida (1,15 s) e +25% dano ao esmagar contra paredes."},
				3: {"title": "Investida de Escudo III (Bastião)", "desc": "EVOLUÇÃO MÁXIMA: Recarga 0,90 s, +50% dano de impacto e atordoamento garantido."},
			},
			"passive": {
				2: {"title": "Aura Retributiva II", "desc": "Pulso sagrado ampliado e +25% carga de Santuário ao sofrer dano."},
				3: {"title": "Aura Retributiva III (Consagração)", "desc": "EVOLUÇÃO MÁXIMA: +55% carga de Santuário Inviolável e pulsos mais amplos."},
			},
			"active": {
				2: {"title": "Julgamento II", "desc": "Recarga 6,0 s, +28% dano, +8 Escudo de Absorção e atordoamento estendido."},
				3: {"title": "Julgamento III (Martelo Celestial)", "desc": "EVOLUÇÃO MÁXIMA: Recarga 4,8 s, grande raio sagrado e +16 Escudo extra."},
			},
		}
	elif RunData.hero_type == "cleric":
		return {
			"dash": {
				2: {"title": "Passo Etéreo II", "desc": "Intangibilidade ampliada e recarga reduzida (0,96 s)."},
				3: {"title": "Passo Etéreo III (Translúcido)", "desc": "EVOLUÇÃO MÁXIMA: Recarga 0,78 s e escala superior com WIS."},
			},
			"passive": {
				2: {"title": "Conduíte Divino II", "desc": "Golpe carregado após cura causa +65% de dano radiante."},
				3: {"title": "Conduíte Divino III (Solstício)", "desc": "EVOLUÇÃO MÁXIMA: +90% de dano radiante carregado pelo Conduíte."},
			},
			"active": {
				2: {"title": "Chama Guia II", "desc": "Recarga 4,8 s, +28% dano, cura ampliada e Vulnerabilidade de 5 s."},
				3: {"title": "Chama Guia III (Farol Divino)", "desc": "EVOLUÇÃO MÁXIMA: Recarga 3,8 s, grande raio solar e sinergia contínua."},
			},
		}
	return {
		"dash": {
			2: {"title": "Passo do Predador II", "desc": "Dash 20% mais longo e recarga 30% menor."},
			3: {"title": "Passo do Predador III (Trilha Flamejante)", "desc": "EVOLUÇÃO MÁXIMA: Dash deixa rastro de fogo que queima inimigos atravessados e recarga 45% menor."},
		},
		"passive": {
			2: {"title": "Maestria de Troca II", "desc": "Crítico da troca causa 2,5×, empurrão maior e +50% carga de ultimate."},
			3: {"title": "Maestria de Troca III (Onda de Impacto)", "desc": "EVOLUÇÃO MÁXIMA: Crítico 3× e trocar de arma libera onda de choque dourada ao redor."},
		},
		"active": {
			2: {"title": "Ponteiro de Ferro II", "desc": "Recarga 4,5 s, +50% de dano e Vulnerabilidade de 4 s."},
			3: {"title": "Ponteiro de Ferro III (Lança Tempestuosa)", "desc": "EVOLUÇÃO MÁXIMA: Recarga 3,5 s, golpe mais largo, 2× dano e Vulnerabilidade de 5 s."},
		},
	}


static func _pick_kit_upgrade_offer(last_upgraded_key: String = "", prefer_tier3: bool = false) -> Dictionary:
	var defs: Dictionary = _kit_upgrade_defs()
	var colors := {"dash": Color(0.95, 0.8, 0.5), "passive": Color(1.0, 0.7, 0.35), "active": Color(1.0, 0.5, 0.35)}
	var tags := {"dash": "KIT · DASH", "passive": "KIT · PASSIVA", "active": "KIT · ATIVA"}
	var tier3_pool: Array = []
	var pool: Array = []
	for k in ["dash", "passive", "active"]:
		var cur: int = int(RunData.kit_levels.get(k, 1))
		if cur < RunData.MAX_KIT_LEVEL and k != last_upgraded_key:
			var nxt: int = cur + 1
			var d: Dictionary = defs[k][nxt]
			var entry: Dictionary = {
				"kind": "kit_upgrade", "key": k, "next_level": nxt,
				"tag": tags[k], "title": d["title"], "desc": d["desc"], "color": colors[k],
			}
			pool.append(entry)
			if nxt == RunData.MAX_KIT_LEVEL:
				tier3_pool.append(entry)
	if prefer_tier3 and not tier3_pool.is_empty():
		return tier3_pool.pick_random()
	if not pool.is_empty():
		return pool.pick_random()
	return {}


static func generate_boss_kit_offers(last_upgraded_key: String = "") -> Array:
	# GDD §7: derrota de chefe evolui habilidades do kit até Nível 3, priorizando diversidade.
	var defs: Dictionary = _kit_upgrade_defs()
	var colors := {"dash": Color(0.95, 0.8, 0.5), "passive": Color(1.0, 0.7, 0.35), "active": Color(1.0, 0.5, 0.35)}
	var tags := {"dash": "KIT · DASH", "passive": "KIT · PASSIVA", "active": "KIT · ATIVA"}
	var candidates: Array = []
	for k in ["dash", "passive", "active"]:
		var cur: int = int(RunData.kit_levels.get(k, 1))
		if cur < RunData.MAX_KIT_LEVEL:
			if k == last_upgraded_key and candidates.size() > 0:
				continue
			var nxt: int = cur + 1
			var d: Dictionary = defs[k][nxt]
			candidates.append({
				"kind": "kit_upgrade", "key": k, "next_level": nxt,
				"tag": tags[k], "title": d["title"], "desc": d["desc"], "color": colors[k],
			})
	# Garante opções se a filtragem de diversidade deixou vazio
	if candidates.is_empty():
		for k in ["dash", "passive", "active"]:
			var cur: int = int(RunData.kit_levels.get(k, 1))
			if cur < RunData.MAX_KIT_LEVEL:
				var nxt: int = cur + 1
				var d: Dictionary = defs[k][nxt]
				candidates.append({
					"kind": "kit_upgrade", "key": k, "next_level": nxt,
					"tag": tags[k], "title": d["title"], "desc": d["desc"], "color": colors[k],
				})
	while candidates.size() < 3:
		candidates.append({
			"kind": "chest_bonus", "gold_amount": 30, "reroll_amount": 1,
			"title": "Troféu do Chefe (+30 Ouro · +1 Reroll)",
			"desc": "+30 de ouro e +1 Reroll para o restante da incursão.",
			"tag": "RECOMPENSA", "color": Color(1.0, 0.85, 0.35),
		})
	var enriched: Array = []
	for off in candidates.slice(0, 3):
		enriched.append(_enrich_offer(off))
	return enriched


static func generate_merchant_offers() -> Array:
	var discount: float = 1.0 - clampf(float(RunData.get_attribute("CHA")) * 0.02, 0.0, 0.35)
	var c1: int = maxi(5, int(round(15.0 * discount)))
	var c2: int = maxi(8, int(round(25.0 * discount)))
	var c3: int = maxi(6, int(round(18.0 * discount)))
	var c_crystal: int = maxi(12, int(round(30.0 * discount)))
	var offers: Array = []
	if RunData.gold >= c1:
		offers.append({
			"kind": "merchant_heal", "cost": c1, "tag": "MERCADOR · %d OURO" % c1,
			"title": "Elixir da Caravana (%d Ouro)" % c1,
			"desc": "Restaura 100% do HP e concede +35% de carga na Ultimate.",
			"color": Color(0.45, 1.0, 0.65),
		})
	else:
		offers.append({"kind": "heal", "tag": "MERCADOR · CORTESIA", "title": "Água Fresca (Grátis)", "desc": "Recupera 35% do HP máximo.", "color": Color(0.5, 0.9, 0.7)})
	if RunData.gold >= c2:
		var might_title: String = ("Foco de Cristal Arcano (%d Ouro)" if RunData.hero_type == "mage" else "Pedra de Amolar Rara (%d Ouro)") % c2
		var might_desc: String = "+15% de dano em todas as magias pelo resto desta run." if RunData.hero_type == "mage" else "+15% de dano em todas as armas pelo resto desta run."
		offers.append({
			"kind": "merchant_might", "cost": c2, "tag": "MERCADOR · %d OURO" % c2,
			"title": might_title,
			"desc": might_desc,
			"color": Color(1.0, 0.72, 0.32),
		})
	else:
		offers.append({"kind": "gold", "tag": "MERCADOR · TROCA", "title": "Moeda da Sorte (+15 Ouro)", "desc": "+15 de ouro para gastar depois.", "color": Color(1.0, 0.85, 0.3)})
	if not RunData.has_escape_crystal and RunData.gold >= c_crystal:
		offers.append({
			"kind": "merchant_crystal", "cost": c_crystal, "tag": "EXTRAÇÃO · %d OURO" % c_crystal,
			"title": "Cristal de Fuga (%d Ouro)" % c_crystal,
			"desc": "Abre o Portal de Extração na arena para sair com 100% do ouro e espólios.",
			"color": Color(0.45, 0.95, 1.0),
		})
	elif RunData.gold >= c3:
		offers.append({
			"kind": "merchant_reroll", "cost": c3, "tag": "MERCADOR · %d OURO" % c3,
			"title": "Dados do Trapaceiro (%d Ouro)" % c3,
			"desc": "Concede +2 Rerolls para escolhas de level up.",
			"color": Color(0.65, 0.85, 1.0),
		})
	else:
		var lead_attr: String = String(_hero_attrs()[0])
		var is_mage: bool = RunData.hero_type == "mage"
		offers.append({
			"kind": "attribute", "attr": lead_attr, "amount": 2,
			"tag": "MERCADOR · %s" % ("ESTUDO" if is_mage else "TREINO"),
			"title": ("Tomo Rápido (+2 %s)" if is_mage else "Lição Rápida (+2 %s)") % lead_attr,
			"desc": "+2 de %s imediato." % String(ATTR_INFO[lead_attr]["name"]),
			"color": Color(0.95, 0.8, 0.45),
		})
	var enriched: Array = []
	for off in offers:
		enriched.append(_enrich_offer(off))
	return enriched


static func generate_lore_offers(lore_def: Dictionary) -> Array:
	var lore_title: String = String(lore_def.get("title", "Crônica Antiga"))
	var lore_id: String = String(lore_def.get("id", ""))
	var primary_attrs: Array = _hero_attrs()
	var a0: String = String(primary_attrs[0]) if primary_attrs.size() > 0 else "FOR"
	var a1: String = String(primary_attrs[1]) if primary_attrs.size() > 1 else "DEX"
	var raw_offers: Array = [
		{
			"kind": "lore_archive", "lore_id": lore_id,
			"title": "Preservar na Crônica (%s)" % lore_title,
			"desc": "Guarda o fragmento na Biblioteca da Taverna (+25 XP de Taverna e +1 Reroll).",
			"tag": "LORE · TAVERNA", "color": Color(0.55, 0.92, 1.0),
		},
		{
			"kind": "lore_absorb",
			"title": "Absorver Energia Ancestral",
			"desc": "Recupera 25%% do HP, concede +1 %s/+1 %s e +20 Ouro na run." % [a0, a1],
			"tag": "LORE · PODER", "color": Color(0.95, 0.8, 0.45),
		},
	]
	var enriched: Array = []
	for off in raw_offers:
		enriched.append(_enrich_offer(off))
	return enriched


static func _attr_unlock_preview(attr: String, cur_val: int, next_val: int) -> Dictionary:
	if cur_val >= RunData.MAX_ATTRIBUTE or next_val < RunData.MAX_ATTRIBUTE:
		return {}
	# Prioriza Fusões 20+20 se o atributo parceiro já estiver em 20
	var dual_checks: Array = [
		{"id": "astral_archmage", "a": "INT", "b": "WIS"},
		{"id": "chaos_sovereign", "a": "INT", "b": "CHA"},
		{"id": "arcane_vessel", "a": "WIS", "b": "CON"},
		{"id": "blade_storm", "a": "FOR", "b": "DEX"},
		{"id": "juggernaut", "a": "FOR", "b": "CON"},
		{"id": "phantom_guard", "a": "DEX", "b": "CON"},
	]
	for dc in dual_checks:
		var id: String = String(dc["id"])
		if RunData.has_attr_infusion(id):
			continue
		var partner: String = ""
		if attr == String(dc["a"]):
			partner = String(dc["b"])
		elif attr == String(dc["b"]):
			partner = String(dc["a"])
		if partner != "" and RunData.get_attribute(partner) >= RunData.MAX_ATTRIBUTE:
			var d_info: Dictionary = RunData.ATTR_INFUSIONS.get(id, {})
			return {"name": String(d_info.get("name", id)), "tag": "★ FUSÃO 20+20"}
	var solo_map: Dictionary = {
		"FOR": "apex_for", "DEX": "apex_dex", "CON": "apex_con",
		"INT": "apex_int", "WIS": "apex_wis", "CHA": "apex_cha",
	}
	var s_id: String = String(solo_map.get(attr, ""))
	if s_id != "" and not RunData.has_attr_infusion(s_id):
		var s_info: Dictionary = RunData.ATTR_INFUSIONS.get(s_id, {})
		return {"name": String(s_info.get("name", s_id)), "tag": "★ ÁPICE NV 20"}
	return {}


static func _kit_before_after(key: String, next_lv: int) -> String:
	var cur_lv: int = int(RunData.kit_levels.get(key, 1))
	if RunData.hero_type == "mage":
		match key:
			"dash":
				return "Blink Nv %d → %d · %s" % [cur_lv, next_lv, "CD 1,10s → 0,85s" if next_lv == 2 else "Explosão rúnica na origem"]
			"passive":
				return "Fluxo Nv %d → %d · %s" % [cur_lv, next_lv, "Acúmulos 5 → 4" if next_lv == 2 else "-35% CD + Atordoa"]
			"active":
				return "Onda Nv %d → %d · %s" % [cur_lv, next_lv, "CD 5,2s → 4,2s · +25% dano" if next_lv == 2 else "CD 4,2s → 3,2s · Nova Astral"]
	var meta: Dictionary = RunData.get_hero_meta()
	var skill_name: String = String(meta.get(key, key.capitalize()))
	return "%s Nv %d → %d" % [skill_name, cur_lv, next_lv]


static func _enrich_offer(raw: Dictionary, milestone: Dictionary = {}) -> Dictionary:
	var offer: Dictionary = raw.duplicate()
	var kind: String = String(offer.get("kind", ""))
	var m_tag: String = String(offer.get("milestone_tag", ""))
	var before_after: String = String(offer.get("before_after", ""))

	match kind:
		"attribute":
			var attr: String = String(offer.get("attr", ""))
			var cur: int = RunData.get_attribute(attr)
			var amt: int = int(offer.get("amount", 2))
			var nxt: int = mini(cur + amt, RunData.MAX_ATTRIBUTE)
			var unlock: Dictionary = _attr_unlock_preview(attr, cur, nxt)
			if not unlock.is_empty():
				before_after = "%s %d → %d · ★ ATIVA %s" % [attr, cur, nxt, String(unlock["name"]).to_upper()]
				m_tag = String(unlock["tag"])
			else:
				var left: int = maxi(0, RunData.MAX_ATTRIBUTE - nxt)
				before_after = "%s %d → %d · %s" % [attr, cur, nxt, "Ápice alcançado" if left == 0 else "Faltam %d p/ Ápice 20" % left]
		"attribute_split":
			var aa: String = String(offer.get("attr_a", ""))
			var ab: String = String(offer.get("attr_b", ""))
			var ca: int = RunData.get_attribute(aa)
			var cb: int = RunData.get_attribute(ab)
			var na: int = mini(ca + 1, RunData.MAX_ATTRIBUTE)
			var nb: int = mini(cb + 1, RunData.MAX_ATTRIBUTE)
			before_after = "%s %d → %d · %s %d → %d" % [aa, ca, na, ab, cb, nb]
			var ua: Dictionary = _attr_unlock_preview(aa, ca, na)
			var ub: Dictionary = _attr_unlock_preview(ab, cb, nb)
			if not ua.is_empty():
				before_after += " · ★ %s" % String(ua["name"]).to_upper()
				m_tag = String(ua["tag"])
			elif not ub.is_empty():
				before_after += " · ★ %s" % String(ub["name"]).to_upper()
				m_tag = String(ub["tag"])
		"weapon":
			var slot_idx: int = RunData.first_empty_slot()
			var disp_slot: int = (slot_idx + 1) if slot_idx >= 0 else RunData.MAX_WEAPON_SLOTS
			before_after = "Slot [%d/%d] livre → %s" % [disp_slot, RunData.MAX_WEAPON_SLOTS, String(offer.get("title", ""))]
			if m_tag == "":
				m_tag = "★ NOVO SLOT [%d/%d]" % [disp_slot, RunData.MAX_WEAPON_SLOTS]
		"infusion":
			var slot: int = int(offer.get("slot", 0))
			var el: String = String(offer.get("element", ""))
			var cur_inf: Dictionary = RunData.get_infusion(slot)
			var cur_lv: int = int(cur_inf.get("level", 0)) if String(cur_inf.get("element", "")) == el else 0
			var nxt_lv: int = int(offer.get("next_level", mini(cur_lv + 1, RunData.MAX_INFUSION_LEVEL)))
			var el_name: String = String(RunData.ELEMENT_NAMES.get(el, el.capitalize()))
			var ready_fusion: String = ""
			var near_fusion: String = ""
			var near_partner: String = ""
			for fp in FUSION_PAIRS:
				var fa: String = String(fp["a"])
				var fb: String = String(fp["b"])
				if el != fa and el != fb:
					continue
				var other_el: String = fb if el == fa else fa
				var other_slot: int = RunData.element_slot(other_el)
				if other_slot >= 0 and other_slot != slot:
					var other_lv: int = int(RunData.get_infusion(other_slot).get("level", 0))
					if nxt_lv >= RunData.MAX_INFUSION_LEVEL and other_lv >= RunData.MAX_INFUSION_LEVEL:
						ready_fusion = String(fp["name"])
						break
					elif nxt_lv >= RunData.MAX_INFUSION_LEVEL:
						near_fusion = String(fp["name"])
						near_partner = String(RunData.ELEMENT_NAMES.get(other_el, other_el))
			if ready_fusion != "":
				before_after = "%s %s → %s · ★ ATIVA FUSÃO %s" % [el_name, _roman(maxi(cur_lv, 1)) if cur_lv > 0 else "0", _roman(nxt_lv), ready_fusion.to_upper()]
				m_tag = "★ FUSÃO ELITE"
			elif near_fusion != "":
				before_after = "%s %s → %s · Falta %s III p/ %s" % [el_name, _roman(cur_lv) if cur_lv > 0 else "0", _roman(nxt_lv), near_partner, near_fusion]
				m_tag = "★ FUSÃO PRONTA"
			elif cur_lv == 0:
				var w_inf: WeaponData = RunData.get_weapon(slot)
				before_after = "%s: Sem infusão → %s I" % [w_inf.weapon_name if w_inf != null else "Slot %d" % (slot + 1), el_name]
			elif nxt_lv >= RunData.MAX_INFUSION_LEVEL:
				before_after = "%s %s → %s · Máximo (pronta p/ Fusão)" % [el_name, _roman(cur_lv), _roman(nxt_lv)]
				m_tag = "★ FUSÃO PRONTA"
			else:
				before_after = "%s %s → %s · Faltam %d p/ Fusão" % [el_name, _roman(cur_lv), _roman(nxt_lv), RunData.MAX_INFUSION_LEVEL - nxt_lv]
		"proficiency":
			var pid: String = String(offer.get("id", ""))
			var pdef: Dictionary = RunData.PROFICIENCIES.get(pid, {})
			var pcur: int = RunData.get_proficiency(pid)
			var pmax: int = int(pdef.get("max", 3))
			before_after = "Maestria Nv %d → %d (máx %d)" % [pcur, pcur + 1, pmax]
			if m_tag == "" and pcur + 1 >= pmax:
				m_tag = "★ MAESTRIA MÁX"
		"kit_upgrade":
			var kkey: String = String(offer.get("key", ""))
			var knxt: int = int(offer.get("next_level", mini(int(RunData.kit_levels.get(kkey, 1)) + 1, RunData.MAX_KIT_LEVEL)))
			before_after = _kit_before_after(kkey, knxt)
			if m_tag == "":
				m_tag = "★ KIT NV III · MÁX" if knxt >= RunData.MAX_KIT_LEVEL else "★ KIT NV II"
		"weapon_reforge":
			var rs: int = clampi(int(offer.get("slot", RunData.active_slot)), 0, RunData.MAX_WEAPON_SLOTS - 1)
			var rlv: int = int(RunData.slot_reforge_levels[rs])
			before_after = "Reforja +%d → +%d · Dano +%d%% → +%d%%" % [rlv, rlv + 1, rlv * 12, (rlv + 1) * 12]
		"swap_infusion":
			before_after = "Infusão Slot %d ↔ Slot %d" % [int(offer.get("from_slot", 0)) + 1, int(offer.get("to_slot", 1)) + 1]
		"heal":
			var cur_hp: int = int(ceil(RunData.hp))
			var new_hp: int = mini(RunData.max_hp, cur_hp + int(round(RunData.max_hp * 0.35)))
			before_after = "HP %d → %d / %d" % [cur_hp, new_hp, RunData.max_hp]
		"gold":
			before_after = "Ouro %d → %d (+15)" % [RunData.gold, RunData.gold + 15]
		"chest_bonus":
			var ga: int = int(offer.get("gold_amount", 25))
			var ra: int = int(offer.get("reroll_amount", 0))
			if ra > 0:
				before_after = "Ouro %d → %d · Rerolls %d → %d" % [RunData.gold, RunData.gold + ga, RunData.rerolls_left, RunData.rerolls_left + ra]
			else:
				before_after = "Ouro %d → %d (+%d)" % [RunData.gold, RunData.gold + ga, ga]
		"merchant_heal":
			var ch: int = int(offer.get("cost", 0))
			var u0: int = int(round(RunData.ultimate_charge))
			before_after = "HP %d → %d · Ult %d%% → %d%% · Ouro -%d" % [int(ceil(RunData.hp)), RunData.max_hp, u0, mini(100, u0 + 35), ch]
		"merchant_might":
			var cm: int = int(offer.get("cost", 0))
			var b0: int = int(round(RunData.merchant_damage_bonus * 100.0))
			before_after = "Dano +%d%% → +%d%% · Ouro -%d" % [b0, b0 + 15, cm]
		"merchant_reroll":
			var cr: int = int(offer.get("cost", 0))
			before_after = "Rerolls %d → %d · Ouro -%d" % [RunData.rerolls_left, RunData.rerolls_left + 2, cr]
		"merchant_crystal":
			var cc: int = int(offer.get("cost", 0))
			before_after = "Portal de Extração: Ativado · Ouro -%d" % cc
			if m_tag == "":
				m_tag = "★ EXTRAÇÃO"
		"lore_archive":
			before_after = "Crônica +1 · XP Taverna +25 · Rerolls %d → %d" % [RunData.rerolls_left, RunData.rerolls_left + 1]
		"lore_absorb":
			var pa: Array = _hero_attrs()
			var la0: String = String(pa[0]) if pa.size() > 0 else "FOR"
			var la1: String = String(pa[1]) if pa.size() > 1 else "DEX"
			before_after = "%s +1 · %s +1 · HP +25%% · Ouro +20" % [la0, la1]

	if m_tag == "" and not milestone.is_empty():
		var m_lv: int = int(milestone.get("level", 0))
		if String(milestone.get("focus", "")) == "infusion" and kind == "infusion":
			m_tag = "★ MARCO NV %d · ELEMENTO" % m_lv
	offer["before_after"] = before_after
	offer["milestone_tag"] = m_tag
	offer["is_milestone_card"] = m_tag != ""
	return offer


static func _roman(n: int) -> String:
	var r: Array = ["", "I", "II", "III", "IV", "V"]
	return r[clampi(n, 0, 5)]
