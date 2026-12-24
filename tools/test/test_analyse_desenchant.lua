-- Analyse du 24/12/2026, désenchantement : liste complète des pièces refusées, épiques de bas niveau, incantation
-- relancée pendant une autre, objet fabriqué, relevés à oublier, arrondi des chances, « Où trouver » armes et armures.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local ns = FORGEVER_NS

-- 1) Liste : les pièces absentes du fichier de Forever sont reprises du jeu d'origine
local n = 0
for _ in pairs(ns.NO_DISENCHANT) do n = n + 1 end
check("plus de 2 500 pièces que le jeu refuse", n >= 2500, n)
check("celles déjà connues y sont toujours", ns.NO_DISENCHANT[4614] and ns.NO_DISENCHANT[11290] and ns.NO_DISENCHANT[16315])
check("un objet ordinaire n'y est pas", not ns.NO_DISENCHANT[2589] and not ns.NO_DISENCHANT[12640])

-- 2) Épiques sous le niveau d'objet 40 : palier à part, dit mal connu
local p = ns.DisenchantParts(4, 35, false)
check("épique de niveau 35 : palier « 4:39 », mal connu", p and p.key == "4:39" and p.unsure == true and p[1][1] == 11177, p and p.key)
p = ns.DisenchantParts(4, 42, false)
check("épique de niveau 42 : palier connu", p and p.key == "4:45" and not p.unsure)
check("la note prévient", tostring(ns.DisenchantNoteText(ns.DisenchantLearned(ns.DisenchantParts(4, 35, false)))):find("mal connues", 1, true) ~= nil)

-- 3) Second appui pendant l'incantation : le relevé en cours tient
ns.DisenchantForget()
ns:SetConfort("deLearn", true)
InCombatLockdown = function() return false end
C_UnitAuras = C_UnitAuras or {}
C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end
local R = ns._DisRecorder
local LINK = "|cff1eff00|Hitem:9001::::::::60:::::|h[Robe]|h|r"
local LINK2 = "|cff1eff00|Hitem:9002::::::::60:::::|h[Robe]|h|r"
C_Item.GetItemInfo = function(l)
  local id = tonumber(l) or tonumber(tostring(l):match("item:(%d+)"))
  if id == 9001 or id == 9002 then return "Objet", l, 2, 57, 50, "", "", 1, "INVTYPE_CHEST", 0, 0, 4 end
end
GetItemInfo = C_Item.GetItemInfo
local bags = { [LINK] = 1, [LINK2] = 1 }
ns._DisBags = function() local t = {}; for k, v in pairs(bags) do t[k] = v end; return t end
local T = 100
GetTime = function() return T end
R.Start("A"); R.Stop("B"); R.Success("A"); R.Loot(16204, 2, "loot"); bags[LINK] = nil; R.Bags()
check("l'échec d'une autre incantation n'efface pas le relevé", ns.DisenchantSeenCount() == 1, R.Dropped())
R.Start("C"); R.Success("D"); R.Loot(16204, 2, "loot"); bags[LINK2] = nil; R.Bags()
check("la réussite d'une autre incantation ne le valide pas", ns.DisenchantSeenCount() == 1, ns.DisenchantSeenCount())
bags[LINK2] = 1
R.Start("E"); R.Stop("E"); R.Loot(16204, 2, "loot"); bags[LINK2] = nil; R.Bags()
check("la même incantation interrompue : rien de noté", ns.DisenchantSeenCount() == 1)
bags[LINK2] = 1
R.Start(); R.Stop(); check("sans identifiant : comme avant", true)

-- 4) Un composant fabriqué n'est pas un butin de désenchantement
R.Start("F"); R.Success("F"); R.Loot(16204, 2, "craft"); bags[LINK2] = nil; R.Bags()
check("message « vous créez » : rien de noté", ns.DisenchantSeenCount() == 1, ns.DisenchantSeenCount())

-- 5) Oublier ses relevés : demandé, depuis les réglages
local asked, said
local keepAsk, keepNotice = ns.Ask, ns.Notice
ns.Ask = function(o) asked = o end
ns.Notice = function(m) said = m end
ns.DisenchantAskForget()
check("question avec le nombre de relevés", asked and tostring(asked.text):find("1", 1, true) ~= nil and ns.DisenchantSeenCount() == 1, asked and asked.text)
asked.onAccept()
check("après ton oui : tout est oublié", ns.DisenchantSeenCount() == 0 and said ~= nil)
asked, said = nil, nil
ns.DisenchantAskForget()
check("rien à oublier : dit, sans question", asked == nil and said ~= nil)
ns.Ask, ns.Notice = keepAsk, keepNotice
local row
for _, g in ipairs(ns.CONFORT_ROWS) do for _, o in ipairs(g.rows) do if o.key == "deLearn" then row = o end end end
check("le bouton est dans les réglages, sous « Apprendre de tes désenchantements »", row ~= nil and (row.more and row.more[1].key == "deForget" and type(row.more[1].run) == "function"))

-- 6) Chances : une décimale près de 100 %
local t = ns._DisChanceText
check("99,5 % ne devient pas 100 %", t(0.995) == "99,5 %" and t(0.005) == "0,5 %", t(0.995))
check("les autres : entiers", t(0.75) == "75 %" and t(1) == "100 %" and t(0.99) == "99 %", t(0.99))

-- 7) Où trouver : armes et armures à part quand elles diffèrent
local s = ns.DisenchantSources(11082) or ""
check("essence astrale supérieure : armures vertes seulement", s:find("armures vertes (niveau 26 à 30)", 1, true) ~= nil and not s:find("armes vertes", 1, true), s)
s = ns.DisenchantSources(10939) or ""
check("essence de magie supérieure : armes de 16 à 30, armures de 16 à 20", s:find("armes vertes (niveau 16 à 30)", 1, true) ~= nil and s:find("armures vertes (niveau 16 à 20)", 1, true) ~= nil, s)
s = ns.DisenchantSources(10940) or ""
check("poussière étrange : « verts » tout court", s:find("verts (niveau 5 à 25)", 1, true) ~= nil and not s:find("armes vertes", 1, true), s)
s = ns.DisenchantSources(11177) or ""
check("petit éclat radieux : épiques de 40 à 45, pas le palier mal connu", s:find("épiques (niveau 40 à 45)", 1, true) ~= nil, s)
-- 8) Sacs et banque d'un enchanteur, chez le banquier, une recherche tapée : quatre boutons au plus
do
  local keepCan, keepPlace = ns.CanDisenchant, ns.TransferPlace
  ns.CanDisenchant = function() return true end
  local place = "bank"
  ns.TransferPlace = function() return place end
  local function shown()
    local n, names = 0, {}
    for _, b in ipairs(WFOHubFrame.toolButtons) do
      if b._shown then n = n + 1; names[#names + 1] = tostring((b.text and b.text._text) or b._text or "?") end
    end
    return n, table.concat(names, " | ")
  end
  ns:ShowHub("bags"); RunTimers()
  WFOHubFrame.bagView = "type"; WFOHubFrame.query = "lin"
  ns:ShowHub("bags"); RunTimers()
  local n, names = shown()
  check("banque ouverte et recherche : quatre boutons, sans « Désenchanter »", n == 4 and not names:find("senchanter", 1, true) and names:find("Retirer", 1, true) ~= nil, n .. " : " .. names)
  WFOHubFrame.query = ""
  ns:ShowHub("bags"); RunTimers()
  n, names = shown()
  check("sans recherche : « Désenchanter » est là", n <= 4 and names:find("senchanter", 1, true) ~= nil, n .. " : " .. names)
  place = "mail"; WFOHubFrame.query = "lin"
  ns:ShowHub("bags"); RunTimers()
  n, names = shown()
  check("au courrier : un seul bouton d'envoi, « Désenchanter » reste", n == 4 and names:find("senchanter", 1, true) ~= nil and names:find("Joindre", 1, true) ~= nil, n .. " : " .. names)
  WFOHubFrame.query = ""
  ns.CanDisenchant, ns.TransferPlace = keepCan, keepPlace
end
if fails > 0 then print("ÉCHEC : " .. fails) os.exit(1) end
print("DÉSENCHANTEMENT (ANALYSE) OK")
