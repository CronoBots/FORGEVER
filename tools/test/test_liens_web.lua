-- Liens à copier (Export.lua) : objet, quête, boss, donjon, dans la langue du joueur ; bouton « Liens » de la page d'un
-- donjon ; Alt + clic sur une quête de classe.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local shown
local realShow = ns.ShowText
ns.ShowText = function(_, title, hint, text) shown = { title = title, hint = hint, text = text } end
local LOC = "frFR"
GetLocale = function() return LOC end

-- 1) L'adresse, selon la langue
ns.LANG = "fr"
check("français : page française", ns.WebLink("item", 13404) == "https://www.wowhead.com/forever/fr/item=13404", ns.WebLink("item", 13404))
check("quête, PNJ, donjon", ns.WebLink("quest", 7848) == "https://www.wowhead.com/forever/fr/quest=7848" and ns.WebLink("npc", 12118) == "https://www.wowhead.com/forever/fr/npc=12118"
  and ns.WebLink("zone", 2717) == "https://www.wowhead.com/forever/fr/zone=2717")
ns.LANG = "en"
check("addon en anglais sur un jeu français : page anglaise", ns.WebLink("item", 13404) == "https://www.wowhead.com/forever/item=13404", ns.WebLink("item", 13404))
LOC = "deDE"; check("jeu en allemand : page allemande", ns.WebLink("quest", 7848) == "https://www.wowhead.com/forever/de/quest=7848")
LOC = "esMX"; check("jeu en espagnol : page espagnole", ns.WebLang() == "es")
LOC = "ptBR"; check("jeu en portugais", ns.WebLang() == "pt")
LOC = "ruRU"; check("jeu en russe", ns.WebLang() == "ru")
LOC = "koKR"; check("autre langue : anglais", ns.WebLang() == "en")
LOC = "enUS"
check("genre inconnu, numéro absent ou douteux : rien", ns.WebLink("page", 5) == nil and ns.WebLink("item", nil) == nil and ns.WebLink("item", 0) == nil and ns.WebLink("item", "12/../x") == nil and ns.WebLink("item", 1.5) == nil)

-- 2) La fenêtre à copier
ns:ShowItemLinks(13404)
check("objet en anglais : Wowhead seul", shown and shown.text == "https://www.wowhead.com/forever/item=13404", shown and shown.text)
ns.LANG = "fr"; LOC = "frFR"
ns:ShowItemLinks(13404)
check("objet en français : Wowhead puis JudgeHype", shown.text:find("/forever/fr/item=13404\nhttps://worldofwarcraft.judgehype.com/objet/13404/", 1, true) ~= nil, shown.text)
shown = nil
check("plusieurs liens : chaque nom, son adresse dessous", ns:ShowWebLinks({ { "zone", 2717, "Cœur du Magma" }, { "npc", 12118, "Lucifron" }, { "page", 1, "rien" } }, "Cœur du Magma") == true
  and shown.text == "Cœur du Magma\nhttps://www.wowhead.com/forever/fr/zone=2717\n\nLucifron\nhttps://www.wowhead.com/forever/fr/npc=12118" and shown.title == "Cœur du Magma", shown and shown.text)
shown = nil
check("aucun lien valable : pas de fenêtre", ns:ShowWebLinks({ { "page", 1 } }) == false and shown == nil)

-- 3) La page d'un donjon : le bouton « Liens »
local hub
ns:ShowHub("instances"); RunTimers()
hub = WFOHubFrame
hub.instSel, hub.instTab, hub.instBoss, hub.instQuest = 2717, "boss", 12118, false
ns:ShowHub("instances"); for _ = 1, 6 do if #TIMERS == 0 then break end RunTimers() end
local btn
for _, b in pairs(hub.toolButtons or {}) do
  local okT, t = pcall(function() return b._shown ~= false and (b.label or b.text) and ((b.label or b.text)._text or (b.label or b.text):GetText()) end)
  if okT and t == "Liens" then btn = b end
end
check("bouton « Liens » sur la page du donjon", btn ~= nil)
if btn then
  shown = nil
  btn:GetScript("OnClick")(btn, "LeftButton")
  check("… le donjon, puis le boss choisi", shown and shown.text:find("zone=2717", 1, true) and shown.text:find("npc=12118", 1, true), shown and shown.text)
  hub.instBoss = false; shown = nil
  btn:GetScript("OnClick")(btn, "LeftButton")
  check("… sans boss choisi : le donjon seul", shown and shown.text:find("zone=2717", 1, true) and not shown.text:find("npc=", 1, true), shown and shown.text)
end
-- (une aile : la page de son donjon)
local wing
for zid in pairs(ns.LIEUX and ns.LIEUX.entrees or {}) do if type(zid) == "number" and zid >= 9000000 then wing = zid break end end
check("une aile mène à la page de son donjon", wing == nil or (ns.WingParent(wing) ~= wing and ns.WingParent(wing) < 9000000), wing)

ns.ShowText = realShow
print(fails == 0 and "LIENS À COPIER : OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
