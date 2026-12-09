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
	"INT": {"name": "Inteligência", "desc": "+2 INT · mais dano arcano/elemental e recarga menor do Blink."},
	"WIS": {"name": "Sabedoria", "desc": "+2 WIS · mais repulsão, área da Onda, carga da Ultimate e alcance de coleta."},
	"CHA": {"name": "Carisma", "desc": "+2 CHA · mais ouro, descontos no Mercador e chance de dobro de Fluxo Arcano."},
}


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


static func generate_offers() -> Array:
	var offers: Array = []
	var used_profs: Array = []

	# A) Atributo
	var attrs: Array = []
	for a in _hero_attrs():
		if RunData.get_attribute(a) < RunData.MAX_ATTRIBUTE:
			attrs.append(a)
	if not attrs.is_empty():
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
				"kind": "attribute", "attr": attr,
				"title": "%s (%d → %d)" % [ATTR_INFO[attr]["name"], RunData.get_attribute(attr), mini(RunData.get_attribute(attr) + 2, RunData.MAX_ATTRIBUTE)],
				"desc": ATTR_INFO[attr]["desc"], "tag": "ATRIBUTO", "color": Color(0.95, 0.8, 0.45),
			})
	else:
		_append_prof(offers, used_profs)

	# B) Arma/Magia faltante ou proficiência
	if RunData.hero_type == "mage" and RunData.first_empty_slot() >= 0:
		var cand_spells: Array = []
		for sd in RunData.EDWIN_SPELLS:
			if not RunData.has_weapon_path(String(sd["path"])):
				cand_spells.append(sd)
		if not cand_spells.is_empty():
			var pick_sp: Dictionary = cand_spells.pick_random()
			offers.append({
				"kind": "weapon", "path": String(pick_sp["path"]),
				"title": String(pick_sp["title"]),
				"desc": "Nova magia arcana: %s" % String(pick_sp["desc"]),
				"tag": "MAGIA", "color": pick_sp["color"],
			})
		else:
			_append_prof(offers, used_profs)
	elif RunData.hero_type == "rogue" and not RunData.has_weapon_type(WeaponData.WeaponType.BOW) and RunData.first_empty_slot() >= 0:
		offers.append({
			"kind": "weapon", "path": RunData.WEAPON_BOW,
			"title": "Arco Curto",
			"desc": "Nova arma à distância: flechas velozes e leque triplo no 3º disparo.",
			"tag": "ARMA", "color": Color(0.85, 0.92, 0.52),
		})
	elif RunData.hero_type == "paladin" and not RunData.has_weapon_type(WeaponData.WeaponType.HAMMER) and RunData.first_empty_slot() >= 0:
		offers.append({
			"kind": "weapon", "path": RunData.WEAPON_HAMMER,
			"title": "Martelo da Aurora",
			"desc": "Nova arma pesada: esmagamento em área com atordoamento no 3º golpe.",
			"tag": "ARMA", "color": Color(1.0, 0.72, 0.30),
		})
	elif RunData.hero_type == "cleric" and not RunData.has_weapon_type(WeaponData.WeaponType.ORB) and RunData.first_empty_slot() >= 0:
		offers.append({
			"kind": "weapon", "path": RunData.WEAPON_GUIDING_BOLT,
			"title": "Raio Guiado",
			"desc": "Nova magia sagrada: projétil luminoso de longo alcance com perfuração.",
			"tag": "ARMA", "color": Color(0.7, 0.96, 1.0),
		})
	elif RunData.hero_type == "azlan" and not RunData.has_weapon_type(WeaponData.WeaponType.AXE) and RunData.first_empty_slot() >= 0:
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
			for element in ["fire", "lightning", "ice", "poison"]:
				if RunData.element_slot(element) < 0:
					candidates.append({"slot": slot, "element": element, "level": 1})
		elif int(inf["level"]) < RunData.MAX_INFUSION_LEVEL:
			# Evoluções pesam o dobro: o caminho até Fusões Elite é perceptível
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
		"kind": "infusion", "slot": int(c["slot"]), "element": element,
		"title": "Infusão de %s %s — %s" % [RunData.ELEMENT_NAMES[element], _roman(lvl), w2.weapon_name],
		"desc": desc, "tag": "INFUSÃO", "color": RunData.ELEMENT_COLORS[element],
	}


static func apply_offer(offer: Dictionary) -> void:
	match String(offer.get("kind", "")):
		"attribute":
			RunData.add_attribute(offer["attr"], 2)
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
			RunData.add_attribute("FOR", 1)
			RunData.add_attribute("DEX", 1)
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
					"title": "Besta Pesada",
					"desc": "Nova arma do baú: virotes perfurantes (atravessam 2 alvos) com alto crítico.",
					"tag": "BAÚ · ARMA", "color": Color(1.0, 0.58, 0.42),
				})
			elif not RunData.has_weapon_type(WeaponData.WeaponType.BOW):
				offers.append({
					"kind": "weapon", "path": RunData.WEAPON_BOW,
					"title": "Arco Curto",
					"desc": "Nova arma do baú: flechas velozes e leque triplo.",
					"tag": "BAÚ · ARMA", "color": Color(0.85, 0.92, 0.52),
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
		var cur_w: WeaponData = RunData.get_active_weapon()
		var r_lv: int = int(RunData.slot_reforge_levels[RunData.active_slot]) if RunData.active_slot < RunData.slot_reforge_levels.size() else 0
		if cur_w != null and r_lv < 5:
			offers.append({
				"kind": "weapon_reforge", "slot": RunData.active_slot,
				"title": "Reforjar %s (+%d)" % [cur_w.weapon_name, r_lv + 1],
				"desc": "+12%% de dano permanente nesta run para o slot %d." % (RunData.active_slot + 1),
				"tag": "BAÚ · REFORJA", "color": Color(1.0, 0.78, 0.35),
			})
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


static func generate_boss_kit_offers(last_upgraded_key: String = "") -> Array:
	# GDD §7: derrota de chefe evolui habilidades do kit até Nível 3, priorizando diversidade.
	var defs: Dictionary
	if RunData.hero_type == "mage":
		defs = {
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
		defs = {
			"dash": {
				2: {"title": "Passo de Sombra II", "desc": "Dash 20% mais longo e recarga por carga reduzida (0,85 s)."},
				3: {"title": "Passo de Sombra III (3 Cargas)", "desc": "EVOLUÇÃO MÁXIMA: Concede 3 cargas máximas de Passo de Sombra e recarga 0,7 s."},
			},
			"passive": {
				2: {"title": "Oportunista II", "desc": "Críticos pelas costas ou em Stealth causam +25% de dano extra."},
				3: {"title": "Oportunista III (Execução)", "desc": "EVOLUÇÃO MÁXIMA: +45% de dano Oportunista e +80% carga de X-Strike por crítico."},
			},
			"active": {
				2: {"title": "Bomba de Fumaça II", "desc": "Invisibilidade dura 3,2 s e recarga cai para 5,2 s."},
				3: {"title": "Bomba de Fumaça III (Véu Negro)", "desc": "EVOLUÇÃO MÁXIMA: Stealth 3,8 s, raio 195 px e recarga de 4,0 s."},
			},
		}
	elif RunData.hero_type == "paladin":
		defs = {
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
		defs = {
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
	else:
		defs = {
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
	return candidates.slice(0, 3)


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
		offers.append({
			"kind": "merchant_might", "cost": c2, "tag": "MERCADOR · %d OURO" % c2,
			"title": "Pedra de Amolar Rara (%d Ouro)" % c2,
			"desc": "+15% de dano em todas as armas pelo resto desta run.",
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
		offers.append({"kind": "attribute", "attr": "FOR", "tag": "MERCADOR · TREINO", "title": "Lição Rápida (+2 FOR)", "desc": "+2 de Força imediato.", "color": Color(0.95, 0.8, 0.45)})
	return offers


static func generate_lore_offers(lore_def: Dictionary) -> Array:
	var lore_title: String = String(lore_def.get("title", "Crônica Antiga"))
	var lore_id: String = String(lore_def.get("id", ""))
	return [
		{
			"kind": "lore_archive", "lore_id": lore_id,
			"title": "Preservar na Crônica (%s)" % lore_title,
			"desc": "Guarda o fragmento na Biblioteca da Taverna (+25 XP de Taverna e +1 Reroll).",
			"tag": "LORE · TAVERNA", "color": Color(0.55, 0.92, 1.0),
		},
		{
			"kind": "lore_absorb",
			"title": "Absorver Energia Ancestral",
			"desc": "Recupera 25% do HP, concede +1 FOR/+1 DEX e +20 Ouro na run.",
			"tag": "LORE · PODER", "color": Color(0.95, 0.8, 0.45),
		},
	]


static func _roman(n: int) -> String:
	var r: Array = ["", "I", "II", "III", "IV", "V"]
	return r[clampi(n, 0, 5)]
