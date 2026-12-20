-- Réglages mieux rangés (20/12/2026 : « la menace doit être classée dans "combat" au lieu de donjon. Ça doit être mieux
-- classé pour tout », choix « Oui, comme proposé ») : sujet Combat, plus de sujet Rappels, « Ta classe » (maître,
-- spé, familier), « Carte et voyages » ; deux groupes de même titre dans un sujet n'en font qu'un.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local where = {}
local seen, dup = {}, nil
for _, g in ipairs(ns.CONFORT_ROWS) do
  local id = g.cat .. " › " .. g.title
  if seen[id] then dup = id end
  seen[id] = true
  for _, r in ipairs(g.rows) do if r.key then where[r.key] = g.cat .. "/" .. g.title end end
end
local cats = {}
for _, c in ipairs(ns.CONFORT_CATS) do cats[c.key] = c end
check("sujet Combat", cats.combat ~= nil and cats.combat.label == "Combat")
check("plus de sujet Rappels ni Chasseur", cats.alertes == nil and cats.chasseur == nil)
for _, g in ipairs(ns.CONFORT_ROWS) do if not cats[g.cat] then check("groupe « " .. g.title .. " » dans un sujet qui existe", false, g.cat) end end
check("aucun titre en double dans un sujet", dup == nil, dup)
local WANT = {
  threatBar = "combat/Menace", buffReminder = "combat/Buffs", returnBuff = "combat/Remerciements",
  lowRank = "combat/Barres d'action", trinketBar = "combat/Barres d'action", classColors = "combat/Cadres de vie",
  breathAlert = "combat/Survie", autoRes = "combat/Survie", autoRelease = "combat/Survie", hideErrors = "combat/Messages d'erreur",
  trainerAlert = "classe/Maître de classe", spellbookTrainer = "classe/Maître de classe", specMessages = "classe/Spé",
  petAlert = "classe/Familier", dockTimer = "carte/Voyages", flightMapNow = "carte/Voyages", flightTimes = "carte/Voyages",
  durability = "equip/Usure", cdAlert = "metiers/Temps de recharge", profLearnTab = "metiers/Fenêtre de métier",
  versionNotice = "general/Messages", autoSummon = "social/Répondre à ta place",
}
for k, w in pairs(WANT) do check(k .. " : " .. w, where[k] == w, where[k]) end
-- Groupe réuni : sa place la plus haute, ses lignes à la suite
local msg
for i, g in ipairs(ns.CONFORT_ROWS) do if g.cat == "general" and g.title == "Messages" then msg = g end end
check("Général › Messages : un seul groupe, ses deux parties", msg and #msg.rows >= 5)
-- « Un mot à l'écran » suit son aide, même déplacée
check("« Un mot à l'écran » sous les résurrections, dans Combat", where.resSay == "combat/Survie")
if fails > 0 then error(fails .. " échec(s)") end
print("CLASSEMENT DES RÉGLAGES OK")
