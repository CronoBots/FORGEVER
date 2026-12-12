-- Lot A1 (revue OneForAll, 12/12/2026) : jetons de palier 1 — ce qu'un jeton donne (ta classe d'abord) dans son
-- infobulle, le jeton dans celle d'une pièce, et un clic sur un jeton (jets de butin, historique) ouvre son ensemble
dofile("tools/test/wowmock.lua")
PLAYER = { class = "MAGE", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local clean = function(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
LOCALIZED_CLASS_NAMES_MALE = { HUNTER = "Chasseur", MAGE = "Mage", DRUID = "Druide", WARRIOR = "Guerrier", PALADIN = "Paladin", ROGUE = "Voleur",
  PRIEST = "Prêtre", SHAMAN = "Chaman", WARLOCK = "Démoniste" }

local HELM, HELM_PIECE = 279031, 280455 -- (jeton de tête « du Gardien » : chasseur, mage, druide ; 280455 : pièce de mage)
local pieces, token = ns.TokenPieces(HELM)
check("un jeton : ses six pièces", pieces and #pieces == 6 and token == HELM, pieces and #pieces)
check("… ta classe d'abord", pieces[1].cls == "MAGE" and pieces[2].cls ~= "MAGE", pieces[1].cls) -- (une pièce de mage, quatre de druide : une par spé)
local cls = {}
for _, p in ipairs(pieces) do cls[p.cls or "?"] = true end
check("… trois classes : chasseur, mage, druide", cls.HUNTER and cls.MAGE and cls.DRUID and not cls["?"])
check("… chaque pièce avec son ensemble", pieces[1].set and pieces[1].set.id and pieces[1].set.i)
check("une pièce : son jeton", select(2, ns.TokenPieces(HELM_PIECE)) == HELM)
check("un jeton se reconnaît, une pièce non", ns.IsTierToken(HELM) and not ns.IsTierToken(HELM_PIECE) and not ns.IsTierToken(6948))

-- Infobulles
local function tipFor(id)
  local lines, heads = {}, 0
  local fake = { AddLine = function(_, a) lines[#lines + 1] = clean(a) end, AddDoubleLine = function(_, a, b) lines[#lines + 1] = clean(a) .. " = " .. clean(b) end }
  for _, fn in ipairs(ns.TOOLTIP_EXTRA) do pcall(fn, fake, id, "item:" .. id, function() heads = heads + 1 end) end
  return table.concat(lines, " | "), heads
end
ns.opts.tooltip = true
local t, heads = tipFor(HELM)
check("infobulle du jeton : ce qu'il donne", t:find("S'échange contre", 1, true) and heads > 0, t)
check("… tes pièces, puis les autres classes", t:find("Aussi pour : ", 1, true) and t:find("Chasseur", 1, true) and t:find("Druide", 1, true) and not t:find("Pour : Mage", 1, true), t)
check("… ta pièce, avec son ensemble", t:find("Manaflare Crown", 1, true) and not t:find("Grovekeeper", 1, true), t)
t = tipFor(HELM_PIECE)
check("infobulle d'une pièce : le jeton qui la donne", t:find("Tombe en jeton = ", 1, true) and t:find("279031", 1, true), t)
PLAYER.class = "WARRIOR"
t = tipFor(HELM)
check("autre classe : pas pour toi, pour qui", t:find("Pas pour ta classe", 1, true) and t:find("Pour : ", 1, true), t)
PLAYER.class = "MAGE"
ns.opts.tooltip = false
check("infobulles de FORGEVER coupées : rien", tipFor(HELM) == "")
ns.opts.tooltip = true
check("un objet ordinaire : rien", not tipFor(6948):find("jeton", 1, true))

-- Clic : son ensemble
check("ouvre l'ensemble de ta classe", ns.OpenTokenSets(HELM) == true)
local S = ns._SetsView
check("… page Ensembles, ta classe, l'ensemble ouvert", WFOHubFrame.page == "sets" and S.class == "MAGE" and S.open == pieces[1].set.id, tostring(S and S.open) .. " " .. tostring(WFOHubFrame.page))
local found
for _, d in ipairs(WFOHubFrame.list or {}) do if d.key == "set:" .. pieces[1].set.id then found = true end end
check("… il est dans la liste", found)

-- Fenêtre des jets de butin : clic sur le jeton
local T0 = 1000; GetTime = function() return T0 end
local D = {}
C_LootHistory = { GetSortedInfoForDrop = function(e, k) return D[e .. ":" .. k] end, GetLootHistoryTime = function() return T0 end,
  GetSortedDropsForEncounter = function(e) local l = {}; for _, d in pairs(D) do l[#l + 1] = d end return l end }
ns:SetConfort("rollWindow", true); RunTimers()
D["3:1"] = { lootListKey = 1, itemHyperlink = "|cffa335ee|Hitem:" .. HELM .. "::::::::60:::::|h[Heaume corrompu]|h|r", startTime = T0, duration = 60,
  rollInfos = { { playerName = "Test", playerClass = "MAGE", state = 4, isSelf = true } } }
S.open, S.class = nil, false
ns:ShowHub("home")
FireEvent("LOOT_HISTORY_UPDATE_DROP", 3, 1)
local w = WFOLieux_jets
local row = w and w.rows and w.rows[1]
check("jets de butin : le jeton est là", row and row.d and row.d.link:find(tostring(HELM), 1, true))
if row then
  row:GetScript("OnClick")(row)
  check("… clic : son ensemble", WFOHubFrame.page == "sets" and S.open == pieces[1].set.id, tostring(S.open))
end

print(fails == 0 and "TOUT EST BON" or (fails .. " échec(s)"))
os.exit(fails == 0 and 0 or 1)
