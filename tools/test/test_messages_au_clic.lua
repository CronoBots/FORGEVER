-- Messages à l'écran seulement après un clic (20/12/2026 : « les alertes écran, il en faut le moins possible car cela
-- est assez ennuyant ») : ce qui arrivait tout seul (réparation, vente des gris, invitation acceptée, butin, maître de
-- classe, quête de la semaine…) n'apparaît plus ; ce qui répond à un clic ou une touche reste.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Test" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local n = #SCREEN
ns._NoticeAutoReal("repairSay", "Réparation : 1 po")
check("message arrivé tout seul : rien à l'écran d'office", #SCREEN == n and ns._lastAutoNotice == "Réparation : 1 po")
ns:SetConfort("repairSay", true)
ns._NoticeAutoReal("repairSay", "Réparation : 1 po")
check("son option « Un mot à l'écran » allumée : montré", #SCREEN == n + 1)
ns.Notice("Ensemble « Tank » enregistré.")
check("réponse à un clic : montrée", #SCREEN == n + 2)
-- 20/12/2026 : « il faut des options pour tout, mais ça doit bien être dans sa partie, intuitif et pro » : chaque
-- message a son option, coupée d'office, juste sous l'aide qu'il accompagne
local SAY = { summonSay = "autoSummon", resSay = "autoRes", guildDeclineSay = "guildDecline", repairSay = "autoRepair",
  sellSay = "sellJunk", restockSay = "restock", turnInSay = "autoTurnIn", inviteSay = "inviteOn", duelSay = "duelOn",
  runSay = "dungeonRun", listDoneSay = "listCraftDone", recipesSay = "autoRecipes", reserveSay = "raidReserve",
  blockedSay = "shareErrors" }
for key, parent in pairs(SAY) do
  local r = ns.ConfortRow(key)
  check(key .. " : sous « " .. parent .. " », coupé d'office", r and r.parent == parent and r.def == false and r.label == "Un mot à l'écran", r and r.parent)
end
check("réglages repris de l'ancien addon : dans Réglages › Messages", ns.ConfortRow("importSay") and ns.ConfortRow("importSay").def == false)
-- Chaque appel muet a son option
for _, f in ipairs({ "FORGEVER/Main.lua", "FORGEVER/ConfortBase.lua", "FORGEVER/ConfortAides.lua", "FORGEVER/Confort.lua",
  "FORGEVER/ImportOneForAll.lua", "FORGEVER/ConfortSacsIcones.lua", "FORGEVER/ConfortCourse.lua", "FORGEVER/ConfortCourses.lua",
  "FORGEVER/Guild.lua", "FORGEVER_Guilde/Reservations.lua" }) do
  local h = assert(io.open(f)); local s = h:read("*a"); h:close()
  for key in s:gmatch('ns%.NoticeAuto%("(%w+)"') do
    check(f .. " : " .. key .. " est une option", ns.ConfortRow(key) ~= nil)
  end
  check(f .. " : aucun message muet sans option", not s:find("ns%.NoticeAuto%([^\"]"))
end
-- Les options dont le message est tout le but (allumées par le joueur) parlent encore : sinon elles ne feraient plus rien
local function says(file, text)
  local f = assert(io.open(file)); local s = f:read("*a"); f:close()
  return s:find("ns.Notice(" .. text, 1, true) ~= nil and s:find("ns.NoticeAuto(" .. text, 1, true) == nil
end
check("option « Alerte d'amélioration ramassée » : dit", says("FORGEVER/Overlays.lua", 'string.format("|cff00ff00Amélioration ramassée|r'))
check("liste de souhaits : dit", says("FORGEVER/Overlays.lua", '"|cffffd100Liste de souhaits|r'))
check("option « Conseil aux jets de butin » : dit", says("FORGEVER/Extras.lua", 'string.format("Jet : %s'))
check("option « Rappel des sorts à apprendre » : dit", says("FORGEVER/Trainer.lua", 'string.format("|cffffd100Maître de classe|r') and says("FORGEVER/Professions.lua", 'string.format("%s : %d recette%s'))
check("options « Quêtes de la semaine » et « Honneur près du plafond » : dit", says("FORGEVER_JcJ/Parties.lua", 'ns.Tr("Quête de la semaine prête à rendre :")') and says("FORGEVER_JcJ/Parties.lua", 'string.format(ns.Tr("Honneur presque au plafond'))
check("option « Rappel des maîtres de vol » : dit", says("FORGEVER/ConfortLieux.lua", 'ns.Tr("Maître de vol pas encore appris'))
check("option « Récompenses de quête qui t'améliorent » : dit", says("FORGEVER/Overlays.lua", 'string.format("Récompense conseillée') and says("FORGEVER/Guide.lua", '"|cffffd100Cette quête donne une amélioration'))
if fails > 0 then error(fails .. " échec(s)") end
print("MESSAGES AU CLIC OK")
