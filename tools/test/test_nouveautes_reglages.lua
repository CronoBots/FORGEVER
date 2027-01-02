-- Fenêtre des nouveautés (25/12/2026) : chaque nouveauté qui a son réglage s'allume ou s'éteint sur place, et les
-- aides conseillées encore éteintes sont proposées en bas, jamais allumées à la place du joueur.
dofile("tools/test/wowmock.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
PLAYER = { class = "WARLOCK", level = 60, faction = "Horde", name = "Drakotan" }
VERSION = "3.13.0"
C_AddOns.GetAddOnMetadata = function(_, k) if k == "Version" then return VERSION end end
-- Un ancien joueur : aucune aide conseillée allumée d'office
WFO_DB = { usageMode = "all", notesSeen = "3.12.0", startSet = 1 }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()

-- Les notes nomment leurs réglages
local N3130
for _, n in ipairs(ns.UPDATE_NOTES) do if n.v == "3.13.0" then N3130 = n end end
local keys = {}
for _, it in ipairs(N3130.fr) do if it.k then keys[it.k] = it end end
check("notes : les réglages de la version sont nommés", keys.bagsFull and keys.skullMacro and keys.executeKill and keys.drainKill and true)
check("même réglage en anglais", (function() for _, n in ipairs(ns.UPDATE_NOTES) do for i, it in ipairs(n.fr) do if it.k ~= n.en[i].k then return false end end end return true end)())

-- Ce qui a droit à un interrupteur
check("un vrai réglage : interrupteur", ns._NotesSwitchOf({ k = "skullMacro" }) == "skullMacro" and ns._NotesSwitchOf({ o = "set:bagsFull" }) == "bagsFull")
check("bouton d'action, réglage inconnu, page : pas d'interrupteur", ns._NotesSwitchOf({ o = "set:reviewOpen" }) == nil and ns._NotesSwitchOf({ k = "pasunreglage" }) == nil
  and ns._NotesSwitchOf({ o = "ah" }) == nil and ns._NotesSwitchOf({}) == nil)

-- Allumer un réglage allume aussi son parent ; éteindre n'éteint que lui
ns:SetConfort("drainPreview", false); ns:SetConfort("drainKill", false)
ns._NotesFlip("drainKill")
check("allumer : le réglage et son parent", ns:Confort("drainKill") == true and ns:Confort("drainPreview") == true and ns:ConfortOn("drainKill"))
ns._NotesFlip("drainKill")
check("éteindre : lui seul", ns:Confort("drainKill") == false and ns:Confort("drainPreview") == true)

-- La fenêtre
ns:SetConfort("skullMacro", false); ns:SetConfort("bagsFull", true); ns:SetConfort("questXP", false)
ns:ShowUpdateNotes({ N3130 })
RunTimers()
local f = WFOUpdateNotesFrame
check("fenêtre ouverte", f ~= nil and f:IsShown())
local function cardOf(title) for _, c in ipairs(f.cards) do if c:IsShown() and c.item and (c.item.c or c.item.t) == title then return c end end end
local skull, full, bis = cardOf("Macro du crâne"), cardOf("Sacs pleins"), cardOf("L'onglet BiS")
check("carte avec réglage : interrupteur à l'état du joueur", skull and skull.sw:IsShown() and skull.sw.on == false and full and full.sw:IsShown() and full.sw.on == true)
check("carte d'une page sans réglage : pas d'interrupteur, bouton « Ouvrir »", bis and not bis.sw:IsShown() and bis.openBtn:IsShown())
skull.sw:GetScript("OnClick")(skull.sw)
check("clic : allumé, et l'interrupteur le montre", ns:Confort("skullMacro") == true and skull.sw.on == true and (skull.sw.t:GetText() or ""):find("Allumé", 1, true) ~= nil)
skull.sw:GetScript("OnClick")(skull.sw)
check("clic encore : éteint", ns:Confort("skullMacro") == false and skull.sw.on == false)

-- Les autres changements : interrupteur sur les lignes qui ont un réglage
local more = f.toggles.more
more:GetScript("OnClick")(more)
local rowsK, rowsNo = 0, 0
for _, r in ipairs(f.rows) do if r:IsShown() then if r.sw:IsShown() then rowsK = rowsK + 1 else rowsNo = rowsNo + 1 end end end
check("lignes dépliées : interrupteur seulement où il y a un réglage", rowsK >= 2 and rowsNo >= 5, rowsK .. " / " .. rowsNo)

-- Aides conseillées, éteintes chez ce joueur
local adv = f.data.advice
local names = {}
for _, it in ipairs(adv) do names[it.k] = true end
check("conseillées : celles qui sont éteintes, pas celles allumées", names.questXP and names.sellWhere and not names.bagsFull, #adv)
check("rien qui parle dans la discussion n'est conseillé", not names.thanksBuff)
local t = f.toggles.advice
check("ligne « N aides conseillées, éteintes chez toi », repliée", t and t:IsShown() and (t.text:GetText() or ""):find(#adv .. " aides conseillées", 1, true) ~= nil, t and t.text:GetText())
check("rien n'est allumé à la place du joueur", ns:Confort("questXP") == false and not ns:Confort("sellWhere"))
t:GetScript("OnClick")(t)
local row
for _, r in ipairs(f.rows) do if r:IsShown() and r.sw.key == "questXP" then row = r end end
check("dépliée : une ligne par aide, avec son interrupteur", row ~= nil and row.sw:IsShown() and row.sw.on == false)
if row then row.sw:GetScript("OnClick")(row.sw) end
check("clic : l'aide est allumée et reste dans la liste", ns:Confort("questXP") == true and row and row:IsShown() and row.sw.on == true)

-- Tout allumé : plus de ligne de conseils
for _, it in ipairs(adv) do ns:SetConfort(it.k, true) end
ns:ShowUpdateNotes({ N3130 }); RunTimers()
check("tout est allumé : pas de ligne de conseils", #f.data.advice == 0 and not (f.toggles.advice and f.toggles.advice:IsShown()), #f.data.advice)

print(fails == 0 and "=== NOUVEAUTÉS : RÉGLAGES OK ===" or ("=== " .. fails .. " ÉCHECS ==="))
-- Prochaine version (01/01/2027) : chaque ligne qui nomme un réglage a bien son interrupteur, chez la bonne classe ;
-- replié, « N autres changements » dit combien s'allument ou s'éteignent ici ; « Tout allumer » suit les notes
do
  local fr = {}
  local section
  for l in io.lines("tools/notes/prochaine.md") do
    l = l:gsub("\r$", "")
    if l:find("^## ") then section = true end
    if section and l:find("^%- ") then
      local card = l:match("<!%-%- jeu: (.-) %-%->")
      local p = {}
      for x in ((card or "") .. "|"):gmatch("(.-)|") do p[#p + 1] = strtrim and strtrim(x) or x:match("^%s*(.-)%s*$") end
      fr[#fr + 1] = { g = 2, t = l:match("%*%*(.-)%*%*") or "?", d = "", c = card and p[1], s = card and p[2], i = card and p[3], o = card and p[4],
        k = l:match("option: (%w+)") or p[5] }
    end
  end
  local bad, n = {}, 0
  for _, class in ipairs({ "WARLOCK", "HUNTER" }) do
    PLAYER.class = class
    for _, it in ipairs(fr) do
      local key = it.k or (it.o and it.o:match("^set:(.+)$"))
      if key then
        n = n + 1
        if ns._NotesSwitchOf(it) ~= key and not (key == "goalsPets" and class == "WARLOCK") then bad[#bad + 1] = key end
      end
      if it.o and not (it.o == "pets" and class == "WARLOCK") and not ns._NotesOpener(it.o) then bad[#bad + 1] = "page " .. it.o end
    end
  end
  check("prochaine version : chaque réglage nommé a son interrupteur, chaque page s'ouvre", #bad == 0, table.concat(bad, " ") .. " / " .. n)
  PLAYER.class = "WARLOCK"
  local cards = 0
  for _, it in ipairs(fr) do if it.o then cards = cards + 1 end end
  if cards > 0 and n > 0 then -- (un brouillon qui n'a encore que des corrections : ni point fort, ni réglage)
    f.open = {}
    ns:ShowUpdateNotes({ { v = "99.0", fr = fr, en = fr } }); RunTimers()
    check("prochaine version : des points forts, et le nombre de lignes à allumer ou éteindre", #f.data.cards >= 1
      and (f.toggles.more.count:GetText() or ""):find("^%d+ à allumer ou éteindre$") ~= nil, f.toggles.more.count:GetText())
    local keep = ns.UPDATE_NOTES
    ns.UPDATE_NOTES = { { v = "99.0", fr = fr, en = fr } }
    local has = {}
    for _, k in ipairs(ns._NewKeys()) do has[k] = (has[k] or 0) + 1 end
    local each, named = true, 0
    for _, it in ipairs(fr) do if it.k then named = named + 1; each = each and has[it.k] == 1 end end
    check("« Tout allumer » : les réglages des notes, une fois chacun", each and named >= 1, named)
    ns.UPDATE_NOTES = {}
    check("sans note : la liste d'avant", ns._NewKeys() == ns.NEW_FEATURES)
    ns.UPDATE_NOTES = keep
  end
end

if fails > 0 then os.exit(1) end
