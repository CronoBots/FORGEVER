-- Relecture de OneForAll 6.19 (20/12/2026), lot « raids et petits conforts » : Étude assidue dans les recharges, discussion
-- cachée après 20 s, fenêtre des jets « jamais » rangée, émote de remerciement écrite par toi, dialogue des PNJ service par
-- service (ancien choix repris), bouton « Zz » des rappels de buffs, raccourcis vers les fenêtres du jeu, déplacer dès le
-- premier pixel
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Drakotan" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function hasOption(key, v)
  for _, o in ipairs(ns.ConfortRow(key).options or {}) do if o[1] == v then return true end end
  return false
end

local study
for _, c in ipairs(ns.CD_SPELLS) do if c.key == "study" then study = c end end
check("Étude assidue (1225469) dans les recharges", study and study.spells[1] == 1225469)
check("Étude assidue : aucun métier exigé", ns.CooldownFits("study", { { n = "Minage" } }))
check("discussion cachée après 20 secondes", hasOption("chatAutoHide", 20))
check("fenêtre des jets : « jamais »", hasOption("rollDelay", 0))
check("remerciement : émote à toi", hasOption("thanksEmote", "OWN") and ns.ConfortRow("thanksOwn") ~= nil)
for _, k in ipairs({ "gossipOther", "gossipStable", "gossipTabard", "gossipBattle", "buffSnooze", "dragInstant" }) do
  check("réglage " .. k .. " : éteint au départ", ns.ConfortRow(k) and ns.ConfortRow(k).def == false)
end
local keys = {}
for _, d in ipairs(ns._InfoBarItems) do keys[d.key] = true end
check("barre d'infos : héritage et boutique", keys.w_legacy and keys.w_store and keys.w_ach and true)

-- Ancien choix « Hôtel des ventes, écurie, tabard et champs de bataille » : repris pour les quatre
local src = io.open("FORGEVER/ConfortBase.lua"):read("*a")
check("ancien choix du dialogue repris pour les quatre services", src:find("s.gossipStable, s.gossipTabard, s.gossipBattle = true, true, true", 1, true) ~= nil)
-- Icônes du jeu : BattleMasterGossipIcon 132051, TabardGossipIcon 132056
check("icônes du jeu à leur service", src:find('{ "gossipTabard", { [132056] = true }', 1, true) and src:find('{ "gossipBattle", { [132051] = true }', 1, true) and true)

print(fails == 0 and "TOUT OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
