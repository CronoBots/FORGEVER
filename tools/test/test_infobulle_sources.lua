-- Infobulles d'objets (Réglages › Infobulles › Objets) : « d'où vient l'objet » aussi quand le score n'est pas affiché,
-- jamais deux fois ; « Quête finie : tu peux le supprimer » sur un objet de quête dont les quêtes sont finies ou abandonnées
-- (abandon retenu : la quête quitte le journal sans être rendue). Les deux sont coupées au départ.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function plain(x) return (x:gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", "")) end
local function tip(link)
  local t = { out = {} }
  function t:GetTooltipData() return {} end
  function t:AddLine(l) self.out[#self.out + 1] = l end
  function t:AddDoubleLine(a, b) self.out[#self.out + 1] = a .. "  ||  " .. b end
  function t:GetName() return "WFOTestTip" end
  t.GetItem = function() return "x", link end
  _G.WFOTestTipTextLeft4 = { GetText = function() return "Torse" end }
  ns._OnTooltipItem(t)
  return plain(table.concat(t.out, "\n"))
end
local function count(s, w) local n = 0; for _ in s:gmatch(w:gsub("%p", "%%%0")) do n = n + 1 end return n end

-- 1) D'où vient l'objet ---------------------------------------------------------------------------------------------
-- Une pièce tombée sur un boss de donjon ; score coupé (Réglages › Infobulles › Score)
local plate
local ids = {}
for id in pairs(ns.ITEMS_DB) do ids[#ids + 1] = id end
table.sort(ids)
for _, id in ipairs(ids) do
  local d = ns.DBItem(id)
  local t = ns.ParseSource(d.src)
  if t == "d" and d.cls == 4 and d.sub == 4 and d.req >= 50 then plate = id; break end
end
local src = plain(ns:SourceText(ns.DBItem(plate)))
check("coupée au départ", not ns:ConfortOn("bossDrops") and not ns:ConfortOn("questLeftTip"))
ns.opts.tooltip = false; ns.gen = (ns.gen or 0) + 1
local before = tip(LINK(plate))
check("coupée : pas de source sans score", not before:find(src, 1, true), before)
ns:SetConfort("bossDrops", true); RunTimers()
local after = tip(LINK(plate))
check("allumée : la source, même sans score (" .. src .. ")", after:find(src, 1, true) ~= nil, after)
ns.opts.tooltip = true; ns.gen = ns.gen + 1
-- Objet avec un score qui montre déjà sa source : une seule fois
local scored
for _, id in ipairs(ids) do
  local d = ns.DBItem(id)
  if ns.ParseSource(d.src) == "d" and d.loc == "INVTYPE_CLOAK" and d.req >= 55 then
    local s = tip(LINK(id))
    local sx = plain(ns:SourceText(d))
    if s:find(sx, 1, true) then scored = { s, sx }; break end
  end
end
check("score affiché avec sa source : pas de doublon", scored and count(scored[1], scored[2]) == 1, scored and scored[1])
ns:SetConfort("bossDrops", false); RunTimers()

-- 2) Objet de quête à jeter --------------------------------------------------------------------------------------------
-- Objet 182 : demandé par la quête 6 (ConfortSacsData.lua)
local DONE, LOG = {}, {}
C_QuestLog.IsQuestFlaggedCompleted = function(q) return DONE[q] or false end
C_QuestLog.IsOnQuest = function(q) return LOG[q] or false end
local LINE = "Quête finie : tu peux le supprimer"
DONE[6] = true
check("coupée : pas de ligne", not tip(LINK(182)):find(LINE, 1, true))
ns:SetConfort("questLeftTip", true); RunTimers()
check("quête rendue : la ligne", tip(LINK(182)):find(LINE, 1, true) ~= nil)
LOG[6] = true; check("quête de nouveau dans le journal : pas de ligne", not tip(LINK(182)):find(LINE, 1, true))
-- (28/12/2026, « savoir quel objet je peux supprimer ») sinon, l'infobulle dit pour quelle quête il sert encore
local st, sq = ns.QuestItemState(182)
check("… à la place : à garder, sa quête est dans ton journal", st == "now" and sq == 6 and tip(LINK(182)):find("À garder : pour ", 1, true) ~= nil and tip(LINK(182)):find("dans ton journal", 1, true) ~= nil, tip(LINK(182)))
LOG[6] = nil
DONE[6] = nil
check("quête pas faite : pas de ligne", not tip(LINK(182)):find(LINE, 1, true))
st = ns.QuestItemState(182)
check("… à garder, quête pas encore prise", st == "later" and tip(LINK(182)):find("pas encore prise", 1, true) ~= nil)
check("objet sans quête connue : rien", ns.QuestItemState(999123) == nil)
-- Abandon : la quête quitte le journal sans être rendue
LOG[6] = true; FireEvent("QUEST_ACCEPTED", 6)
LOG[6] = nil; FireEvent("QUEST_REMOVED", 6); RunTimers()
check("quête abandonnée : la ligne", tip(LINK(182)):find(LINE, 1, true) ~= nil)
check("… et l'objet est proposé dans « Objets de quête oubliés »", ns.QuestLeftover(182))
FireEvent("QUEST_ACCEPTED", 6); LOG[6] = true
check("quête reprise : plus de ligne", not tip(LINK(182)):find(LINE, 1, true))
-- Quête rendue : QUEST_TURNED_IN avant QUEST_REMOVED, jamais prise pour un abandon
FireEvent("QUEST_TURNED_IN", 6, 100, 0); LOG[6] = nil; FireEvent("QUEST_REMOVED", 6); RunTimers()
check("quête rendue : pas notée abandonnée", not ns.ConfortChar().abandoned[6])
ns:SetConfort("questLeftTip", false); RunTimers()
print(fails == 0 and "INFOBULLES SOURCES OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
