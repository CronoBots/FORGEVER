// Bonus d'ensemble tirés des fichiers du jeu : pour chaque ensemble et chaque palier (2, 3, 4… pièces),
// les identifiants des sorts que le jeu applique (table ItemSetSpell), lus dans le code de WoWSims Forever,
// puis la valeur exacte de ces sorts (table SpellEffect, fichier spell_store_inputs.json de WoWSims).
// Aucun texte n'est interprété ici : on lit le type d'aura et sa valeur.

// Types d'aura des fichiers du jeu (sim/core/dbcenums/auras.go de WoWSims)
const A = {
  MOD_DAMAGE_DONE: 13, MOD_RESISTANCE: 22, MOD_STAT: 29, MOD_SKILL: 30, MOD_INCREASE_HEALTH: 34,
  PROC_TRIGGER_SPELL: 42, PROC_TRIGGER_SPELL_WITH_VALUE: 43, PROC_TRIGGER_DAMAGE: 44,
  MOD_PARRY_PERCENT: 47, MOD_DODGE_PERCENT: 49, MOD_BLOCK_PERCENT: 51, MOD_WEAPON_CRIT_PERCENT: 52,
  MOD_HIT_CHANCE: 54, MOD_SPELL_HIT_CHANCE: 55, MOD_SPELL_CRIT_CHANCE: 57, MOD_POWER_REGEN: 85,
  MOD_ATTACK_POWER: 99, MOD_RANGED_ATTACK_POWER: 124, MOD_HEALING_DONE: 135, MOD_HEALTH_REGEN_IN_COMBAT: 161,
  MOD_RATING: 189, MOD_MAX_HEALTH: 230, MOD_EXPERTISE: 240, MOD_CRIT_PCT: 290, MOD_SHIELD_BLOCKVALUE: 564,
  MOD_ARMOR_NO_MODS: 674,
};
const APPLY_AURA = 6;
const STAT5 = ["STRENGTH", "AGILITY", "STAMINA", "INTELLECT", "SPIRIT"];
// Écoles (masque) : 1 physique, 2 sacré, 4 feu, 8 nature, 16 givre, 32 ombre, 64 arcanes
const SCHOOL: Record<number, string> = { 2: "HOLY", 4: "FIRE", 8: "NATURE", 16: "FROST", 32: "SHADOW", 64: "ARCANE" };
// Conversions officielles Forever (gtCombatRatings) : points de score pour 1 %
const PER_PCT = { HIT: 10, CRIT: 14, EXP: 10, DODGE: 12, PARRY: 15, BLOCK: 5 };

type Eff = { Type: number; Aura: number; BasePoints: number; Misc: number; TriggerID?: number; Target?: number[] };
type Misc = { DurationMs?: number };
export type Bonus = { c: number; spells: number[]; s: Record<string, number>; full: boolean; proc: boolean };

// Valeur d'un sort en stats. full = tous ses effets sont des stats comprises ; proc = il déclenche un effet.
export function spellStats(effects: Eff[] | undefined) {
  const s: Record<string, number> = {};
  const add = (k: string, v: number) => { if (v) s[k] = Math.round(((s[k] ?? 0) + v) * 10) / 10; };
  let full = !!effects?.length, proc = false;
  const melee = { hit: 0, crit: 0 }, spell = { hit: 0, crit: 0 };
  let dmg = 0, heal = 0;
  for (const e of effects ?? []) {
    if (!e.Type) continue; // effet vide
    if (e.Type !== APPLY_AURA) { full = false; continue; }
    // Seuls les effets sur soi comptent (un affaiblissement posé sur la cible n'est pas une stat du porteur)
    if (e.Target && e.Target[0] && e.Target[0] !== 1) { full = false; continue; }
    const v = e.BasePoints, m = e.Misc;
    switch (e.Aura) {
      case A.MOD_STAT: if (m === -1) STAT5.forEach((k) => add(k, v)); else if (STAT5[m]) add(STAT5[m], v); else full = false; break;
      case A.MOD_ATTACK_POWER: add("ATTACK_POWER", v); break;
      case A.MOD_RANGED_ATTACK_POWER: add("RANGED_ATTACK_POWER", v); break;
      case A.MOD_HIT_CHANCE: melee.hit += v; break;
      case A.MOD_SPELL_HIT_CHANCE: spell.hit += v; break;
      case A.MOD_WEAPON_CRIT_PERCENT: melee.crit += v; break;
      case A.MOD_SPELL_CRIT_CHANCE: spell.crit += v; break;
      case A.MOD_CRIT_PCT: melee.crit += v; spell.crit += v; break;
      case A.MOD_EXPERTISE: add("EXPERTISE_RATING", v * PER_PCT.EXP); break;
      case A.MOD_DODGE_PERCENT: add("DODGE_RATING", v * PER_PCT.DODGE); break;
      case A.MOD_PARRY_PERCENT: add("PARRY_RATING", v * PER_PCT.PARRY); break;
      case A.MOD_BLOCK_PERCENT: add("BLOCK_RATING", v * PER_PCT.BLOCK); break;
      case A.MOD_SHIELD_BLOCKVALUE: add("BLOCK_VALUE", v); break;
      case A.MOD_HEALING_DONE: heal = Math.max(heal, v); break;
      case A.MOD_DAMAGE_DONE:
        if ((m & 126) === 126) dmg = Math.max(dmg, v);
        else if (SCHOOL[m]) add(`BONUS_STAT_${SCHOOL[m]}_DAMAGE_DONE`, v);
        else full = false;
        break;
      case A.MOD_POWER_REGEN: if (m === 0) add("MANA_REGENERATION", v); else full = false; break;
      case A.MOD_HEALTH_REGEN_IN_COMBAT: add("HEALTH_REGEN", v); break;
      case A.MOD_INCREASE_HEALTH: case A.MOD_MAX_HEALTH: add("HEALTH", v); break;
      case A.MOD_SKILL: if (m === 95) add("DEFENSE_SKILL_RATING", v); else full = false; break;
      case A.MOD_RESISTANCE: case A.MOD_ARMOR_NO_MODS:
        if (m === 1) add("EXTRA_ARMOR", v);
        else for (const [bit, k] of [[4, "FIRE"], [8, "NATURE"], [16, "FROST"], [32, "SHADOW"], [64, "ARCANE"]] as [number, string][])
          if (m & bit) add(`${k}_RESISTANCE`, v);
        break;
      case A.PROC_TRIGGER_SPELL: case A.PROC_TRIGGER_SPELL_WITH_VALUE: case A.PROC_TRIGGER_DAMAGE: proc = true; full = false; break;
      default: full = false;
    }
  }
  // Toucher et critique : en mêlée/distance et aux sorts dans le même sort = une seule fois (comme le texte « 1 % »)
  add("HIT_RATING", Math.max(melee.hit, spell.hit) * PER_PCT.HIT);
  add("CRIT_RATING", Math.max(melee.crit, spell.crit) * PER_PCT.CRIT);
  if (dmg && dmg === heal) add("SPELL_POWER", dmg);
  else { add("SPELL_DAMAGE_DONE", dmg); add("SPELL_HEALING_DONE", heal); }
  return { s, full, proc };
}

// Lit, dans les fichiers Go de WoWSims, les sorts de chaque palier de chaque ensemble.
export function parseSetSpells(files: string[]): Map<number, Map<number, Set<number>>> {
  const src = files.join("\n");
  const vars = new Map<string, number>();
  for (const m of src.matchAll(/(\w+)\s*=\s*spelldata\.MustFind\((\d+)\)/g)) vars.set(m[1], Number(m[2]));
  const funcs = new Map<string, string>();
  for (const m of src.matchAll(/\nfunc (\w+)\([^\n]*\{\n([\s\S]*?)\n\}\n/g)) funcs.set(m[1], m[2]);

  const out = new Map<number, Map<number, Set<number>>>();
  const put = (set: number, c: number, ids: number[]) => {
    if (!ids.length) return;
    if (!out.has(set)) out.set(set, new Map());
    const t = out.get(set)!;
    if (!t.has(c)) t.set(c, new Set());
    ids.forEach((i) => t.get(c)!.add(i));
  };
  // Identifiants de sorts nommés dans un morceau de code (récursif sur les fonctions appelées)
  const idsIn = (code: string, depth = 0): number[] => {
    const ids: number[] = [];
    for (const m of code.matchAll(/(?:MustFind|ExposeToAPL)\((\d+)\)/g)) ids.push(Number(m[1]));
    for (const m of code.matchAll(/\b(\w+)\b/g)) {
      if (vars.has(m[1])) ids.push(vars.get(m[1])!);
      else if (depth < 2 && funcs.has(m[1]) && !/^(func|return)$/.test(m[1])) ids.push(...idsIn(funcs.get(m[1])!, depth + 1));
    }
    return [...new Set(ids)];
  };
  // Bloc entre accolades à partir de l'accolade ouvrante en position i
  const block = (s: string, i: number) => {
    let d = 0;
    for (let j = i; j < s.length; j++) { if (s[j] === "{") d++; else if (s[j] === "}" && --d === 0) return s.slice(i + 1, j); }
    return "";
  };
  // Paliers d'une table Bonuses : « N: … » au premier niveau, plus « // N: {ids} » et « Npc (id) » en commentaire
  const thresholds = (setId: number, body: string) => {
    const lines = body.split("\n");
    const indent = Math.min(...lines.filter((l) => /^\s*(?:\/\/\s*)?\d+:/.test(l)).map((l) => l.match(/^\s*/)![0].length));
    let cur: number | null = null, buf: string[] = [];
    const flush = () => { if (cur != null) put(setId, cur, idsIn(buf.join("\n"))); };
    for (const l of lines) {
      const m = l.match(/^(\s*)(?:\/\/\s*)?(\d+):\s*(.*)$/);
      if (m && m[1].length === indent) { flush(); cur = Number(m[2]); buf = [m[3]]; const b = m[3].match(/^\{([\d,\s]+)\}/); if (b) put(setId, cur, b[1].split(",").map(Number)); continue; }
      const todo = l.match(/(\d)pc \((\d+)\)/);
      if (todo) put(setId, Number(todo[1]), [Number(todo[2])]);
      buf.push(l);
    }
    flush();
  };
  // Ensembles générés : NewParsedItemSet(id, "nom", slots, map[int32][]int32{ … })
  for (const m of src.matchAll(/NewParsedItemSet\((\d+),[^\n]*?map\[int32\]\[\]int32\{/g)) {
    thresholds(Number(m[1]), block(src, m.index! + m[0].length - 1));
  }
  // Ensembles écrits à la main : core.NewItemSet(core.ItemSet{ ID: n, … Bonuses: map[…]{ … } })
  const helpers = new Map<string, string>();
  for (const m of src.matchAll(/core\.NewItemSet\(core\.ItemSet\{/g)) {
    const body = block(src, m.index! + m[0].length - 1);
    const bi = body.indexOf("Bonuses:");
    if (bi < 0) continue;
    const bonuses = block(body, body.indexOf("{", bi));
    const idm = body.match(/\bID:\s*(\d+|\w+)/);
    if (!idm) continue;
    if (/^\d+$/.test(idm[1])) thresholds(Number(idm[1]), bonuses);
    else {
      // ID passé en paramètre (fonction utilitaire pour plusieurs ensembles identiques)
      const fn = src.slice(0, m.index).match(/\nfunc (\w+)\([^)]*\)[^\n]*\{\n(?![\s\S]*\nfunc )/);
      if (fn) helpers.set(fn[1], bonuses);
    }
  }
  for (const [name, bonuses] of helpers)
    for (const m of src.matchAll(new RegExp(`\\b${name}\\((\\d+),`, "g"))) thresholds(Number(m[1]), bonuses);
  return out;
}

// Bonus d'un ensemble d'après les fichiers du jeu, palier par palier.
// Un palier ne compte que les sorts que le jeu lui attache en permanence : les sorts qu'un autre sort du palier
// déclenche (buff temporaire, affaiblissement de la cible) et ceux qui ont une durée ne sont pas des stats permanentes.
export function setBonusesFromGame(tiers: Map<number, Set<number>>, effects: Record<string, Eff[]>, misc: Record<string, Misc> = {}): Bonus[] {
  return [...tiers.entries()].sort((a, b) => a[0] - b[0]).map(([c, all]) => {
    const s: Record<string, number> = {};
    let full = true, proc = false;
    const fired = new Set<number>();
    for (const id of all) for (const e of effects[String(id)] ?? []) if (e.TriggerID) fired.add(e.TriggerID);
    const ids = [...all].filter((id) => !fired.has(id) && !((misc[String(id)]?.DurationMs ?? 0) > 0));
    if (ids.length < all.size) proc = true;
    for (const id of ids) {
      const r = spellStats(effects[String(id)]);
      for (const [k, v] of Object.entries(r.s)) s[k] = Math.round(((s[k] ?? 0) + v) * 10) / 10;
      full &&= r.full; proc ||= r.proc;
    }
    return { c, spells: [...all], s, full, proc };
  });
}
