-- Fiche d'un personnage (30/12/2026) : temps de jeu (demandé au jeu sans rien écrire dans la discussion) et valeur des
-- sacs et de la banque, avec les objets les plus chers. Persos.lua, HubPerso.lua (charDetailRows).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
function GetNumSavedInstances() return 0 end
function IsResting() return false end
-- La discussion du jeu : deux fenêtres qui écoutent le temps de jeu
local asked, chatGot = 0, 0
NUM_CHAT_WINDOWS = 2
local function chat()
  local f = { reg = { TIME_PLAYED_MSG = true } }
  function f:IsEventRegistered(e) return self.reg[e] == true end
  function f:UnregisterEvent(e) self.reg[e] = nil end
  function f:RegisterEvent(e) self.reg[e] = true end
  return f
end
ChatFrame1, ChatFrame2 = chat(), chat()
ChatFrame2.reg.TIME_PLAYED_MSG = nil -- (une fenêtre qui ne l'écoutait pas : jamais rebranchée par nous)
function RequestTimePlayed() asked = asked + 1 end
local function answer(total, level)
  for _, f in ipairs({ ChatFrame1, ChatFrame2 }) do if f.reg.TIME_PLAYED_MSG then chatGot = chatGot + 1 end end
  FireEvent("TIME_PLAYED_MSG", total, level)
end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()

ns:SetConfort("homeLife", false) -- (les statistiques de l'accueil demandent aussi le temps de jeu : vues à la fin)
-- 1) Coupé au départ (le détail des personnages est éteint) : rien n'est demandé
check("détail éteint : pas de demande", ns.AskPlayed() == false and asked == 0 and ChatFrame1.reg.TIME_PLAYED_MSG == true)
ns:SetConfort("charDetail", true)
check("réglage : enfant du détail, allumé avec lui", ns:ConfortOn("charWealth") and ns.ConfortRow("charWealth").parent == "charDetail")

-- 2) La demande : la discussion n'écoute plus, puis écoute de nouveau après la réponse
check("demande envoyée", ns.AskPlayed() == true and asked == 1)
check("… la discussion ne l'écoute plus pendant ce temps", ChatFrame1.reg.TIME_PLAYED_MSG == nil)
check("… une seule demande à la fois", ns.AskPlayed() == false and asked == 1)
answer(3 * 86400 + 7200, 5400)
check("… rien n'a été écrit dans la discussion", chatGot == 0)
RunTimers()
check("… la discussion écoute de nouveau, l'autre fenêtre n'est pas touchée", ChatFrame1.reg.TIME_PLAYED_MSG == true and ChatFrame2.reg.TIME_PLAYED_MSG == nil)
local m = ns.CharDetail(ns.charKey)
check("temps noté : total et à ce niveau", m and m.played == 3 * 86400 + 7200 and m.playedLvl == 5400 and m.playedAt ~= nil, m and m.played)
local tot, lvl = ns.PlayedNow(m, true, m.playedAt + 600)
check("toi, en ligne : le temps continue", tot == 3 * 86400 + 7800 and lvl == 6000, tot)
tot = ns.PlayedNow(m, false, m.playedAt + 600)
check("un autre personnage : le temps de sa dernière connexion", tot == 3 * 86400 + 7200)
check("fiche sans temps : rien", ns.PlayedNow({}, true) == nil and ns.PlayedNow(nil, true) == nil)
-- (le joueur tape /played lui-même : la discussion l'affiche, et c'est noté)
chatGot = 0; answer(4 * 86400, 100)
check("/played du joueur : affiché comme toujours, et noté", chatGot == 1 and m.played == 4 * 86400)
-- (pas de réponse : la discussion est rebranchée quand même)
ns.AskPlayed(); check("sans réponse…", ChatFrame1.reg.TIME_PLAYED_MSG == nil)
RunTimers(); check("… la discussion écoute de nouveau", ChatFrame1.reg.TIME_PLAYED_MSG == true)
check("… et une nouvelle demande peut partir", ns.AskPlayed() == true); answer(4 * 86400, 100); RunTimers()
-- (jeu sans la fonction : rien ne casse)
local keep = RequestTimePlayed; RequestTimePlayed = nil
check("fonction absente : pas de demande", ns.AskPlayed() == false and ChatFrame1.reg.TIME_PLAYED_MSG == true)
RequestTimePlayed = function() error("refusé") end
check("demande refusée par le jeu : la discussion reste branchée", ns.AskPlayed() == false and ChatFrame1.reg.TIME_PLAYED_MSG == true)
RequestTimePlayed = keep
-- (déconnexion : le temps passé depuis la réponse est ajouté)
m.played, m.playedLvl, m.playedAt, m.t = 1000, 100, time() - 50, time()
FireEvent("PLAYER_LOGOUT")
check("déconnexion : le temps passé est ajouté", m.played == 1050 and m.playedLvl == 150, m.played)
-- (réglage coupé : plus rien n'est noté)
ns:SetConfort("charWealth", false)
m.played = 7; FireEvent("TIME_PLAYED_MSG", 99999, 1)
check("réglage coupé : rien de noté, rien de demandé", m.played == 7 and ns.AskPlayed() == false)
ns:SetConfort("charWealth", true)
-- (les statistiques de l'accueil le demandent aussi, sans la fiche détaillée)
ns:SetConfort("charDetail", false); ns:SetConfort("homeLife", true); asked = 0
check("accueil : ses statistiques suffisent à demander le temps de jeu", ns.AskPlayed() == true and asked == 1)
answer(5 * 86400, 60); RunTimers()
check("… et la statistique le donne", ns.LifeStat("played").n >= 5 * 86400 and ns.LifeStat("played").value:find("^5 j") ~= nil, ns.LifeStat("played").value)
ns:SetConfort("homeLife", false); ns:SetConfort("charDetail", true)

-- 3) Valeur des sacs et de la banque
local AH, SELL = { [100] = 50000, [200] = 300 }, { [100] = 10, [200] = 100, [300] = 2500, [400] = 0 }
ns.AHValue = function(_, id) return AH[id] end
ns.VendorSellPrice = function(_, id) return SELL[id] end
ns.db.inv[ns.charKey] = { bags = { [100] = 2, [200] = 10, [300] = 1, [400] = 5, [500] = 1 }, bank = { [100] = 1, [300] = 3 }, free = 4, size = 60, t = time() }
ns.gen = (ns.gen or 0) + 1
local w = ns.CharWealth(ns.charKey)
check("total : HV quand il est connu, sinon marchand ; sacs et banque ensemble", w and w.total == 3 * 50000 + 10 * 300 + 4 * 2500 and w.n == 3, w and w.total)
check("objets les plus chers, dans l'ordre", w.top[1].id == 100 and w.top[1].count == 3 and w.top[1].value == 150000 and w.top[1].ah == true and w.top[2].id == 300 and w.top[2].ah == false and w.top[3].id == 200 and #w.top == 3)
check("part comptée à l'hôtel des ventes", w.ah == 153000)
-- (seconde vérification) un objet lié ne se vend pas à l'hôtel des ventes : prix du marchand
do
  local keep = ns.db.inv[ns.charKey]
  ns.db.inv[ns.charKey] = { bags = { [100] = 3 }, bank = { [100] = 1 }, boundBags = { [100] = 2 }, boundBank = {}, t = 1 }
  ns.gen = ns.gen + 1
  local x = ns.CharWealth(ns.charKey)
  check("exemplaires liés au prix du marchand, les autres à l'hôtel des ventes", x.total == 2 * 50000 + 2 * 10 and x.n == 1 and x.top[1].count == 2 and x.top[1].ah == true, x.total)
  -- (relevé d'avant, sans les liens : une arme compte comme liée, une matière non)
  local gi = C_Item.GetItemInfoInstant
  C_Item.GetItemInfoInstant = function(id) if id == 100 then return id, "", "", "", 1, 2, 7 end return id, "", "", "", 1, 7, 5 end
  ns.db.inv[ns.charKey] = { bags = { [100] = 1, [200] = 10 }, t = 2 }; ns.gen = ns.gen + 1
  x = ns.CharWealth(ns.charKey)
  check("relevé d'avant : l'équipement au prix du marchand", x.total == 10 + 10 * 300, x.total)
  C_Item.GetItemInfoInstant = gi
  -- (relevé des sacs : les liés à part)
  local cI, cN = C_Container.GetContainerItemInfo, C_Container.GetContainerNumSlots
  C_Container.GetContainerNumSlots = function(b) return b == 0 and 3 or 0 end
  C_Container.GetContainerItemInfo = function(_, s) return s < 3 and { itemID = 100, stackCount = 2, isBound = s == 1 } or nil end
  ns:ScanInventory()
  local r2 = ns.db.inv[ns.charKey]
  check("sacs relus : quatre exemplaires dont deux liés", r2.bags[100] == 4 and r2.boundBags[100] == 2, r2.boundBags and r2.boundBags[100])
  C_Container.GetContainerNumSlots = function(b) return b == 6 and 3 or 0 end
  ns:ScanBankInventory(); r2 = ns.db.inv[ns.charKey]
  check("banque relue : pareil", r2.bank[100] == 4 and r2.boundBank and r2.boundBank[100] == 2, r2.bank[100])
  C_Container.GetContainerItemInfo, C_Container.GetContainerNumSlots = cI, cN
  ns.db.inv[ns.charKey] = keep; ns.gen = ns.gen + 1
end
check("personnage sans sacs gardés : rien", ns.CharWealth("Personne Inconnu-") == nil)
ns.db.inv["Vide Sac-"] = { bags = {}, bank = {} }
check("sacs vides : zéro, sans erreur", ns.CharWealth("Vide Sac-").total == 0)

-- 4) Sur la page « Mes personnages »
local hub
local function find(key) for _, d in ipairs(hub.list) do if d.key == key then return d end end end
m.played, m.playedLvl, m.playedAt = 2 * 86400 + 3 * 3600, 3600, time()
ns:ShowHub("chars"); RunTimers(); hub = WFOHubFrame
find("char:" .. ns.charKey).onClick(); RunTimers()
local worth, played = find("cworth"), find("cplayed")
check("case « Sacs et banque », avec le plus cher", worth and worth.title:find(ns.MoneyShort(163000), 1, true) and worth.sub:find("×3", 1, true) and worth.tileRight == ns.MoneyShort(150000), worth and worth.title)
check("… le détail au survol dit ce qui est au prix du marchand", worth and table.concat(worth.tipLines, "\n"):find("(marchand)", 1, true) ~= nil)
check("case « Temps de jeu »", played and played.title:find("2 j 3 h", 1, true) ~= nil, played and played.title)
ns:SetConfort("charWealth", false); ns:ShowHub("chars"); RunTimers()
check("réglage coupé : les deux cases partent, le reste de la fiche reste", not find("cworth") and not find("cplayed") and find("cbags") ~= nil)
ns:SetConfort("charWealth", true)
local n = 0; for k in pairs(ns.db.errLog or {}) do n = n + 1; print("  erreur : " .. k) end
check("aucune erreur", n == 0)

print(fails == 0 and "FICHE : TEMPS DE JEU ET VALEUR DES SACS : OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
