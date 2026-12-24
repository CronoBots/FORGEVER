-- Marchand ou hôtel des ventes (23/12/2026) : une pièce pas encore liée peut valoir plus par ses composants d'enchantement
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (v ~= nil and ("  · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
-- { nom, qualité, niveau d'objet, prix marchand, liaison (1 ramassé, 2 équipé), liée à toi }
local IT = { [900001] = { "Bottes vertes", 2, 30, 500, 2 }, [900002] = { "Plastron vert", 2, 30, 90000, 2 }, [900003] = { "Anneau bleu", 3, 30, 1000, 1 },
  [900004] = { "Cape bleue", 3, 30, 1000, 2, true }, [900005] = { "Gants verts", 2, 30, 1000, 2 }, [900006] = { "Heaume rare", 3, 60, 1000, 2 } }
local function link(id) return "|cff1eff00|Hitem:" .. id .. "::::::::60:::::|h[" .. IT[id][1] .. "]|h|r" end
local old = C_Item.GetItemInfo
C_Item.GetItemInfo = function(l)
  local id = tonumber(l) or tonumber(tostring(l):match("item:(%d+)")); local x = IT[id]
  if x then return x[1], link(id), x[2], x[3], 1, "Armure", "Mailles", 1, "INVTYPE_FEET", 132535, x[4], 4, 3, x[5] end
  return old(l)
end
GetItemInfo = C_Item.GetItemInfo
local BAG = { 900001, 900002, 900003, 900004, 900005, 900006 }
C_Container.GetContainerNumSlots = function(b) return b == 0 and #BAG or 0 end
C_Container.GetContainerItemInfo = function(b, s) local id = b == 0 and BAG[s]; return id and { itemID = id, hyperlink = link(id), quality = IT[id][2], stackCount = 1, isBound = IT[id][6] or false } or nil end
-- Poussière d'âme 10 pa, essence 40 pa, éclat 90 pa : 30 pa en moyenne pour une armure verte ; éclat du 60 sans prix connu
local P = { [11083] = 1000, [11082] = 4000, [11084] = 9000 }
local V = { [900005] = 1800 }
ns.AHPrice = function(_, id) return P[id] or V[id] end
ns.AHValue = function(_, id) return V[id] end
ns.VendorSellPrice = function(_, l) local id = tonumber(l) or tonumber(tostring(l):match("item:(%d+)")); return IT[id] and IT[id][4] end
local a = ns:SellAdvice(900001, link(900001))
check("vert à 5 pa au marchand : HV, prix déduit des composants", a and a.best == "ah" and a.guess and a.ah > 500 and a.ah < a.mats, a and (a.ah .. " / " .. a.mats))
check("vert à 9 po au marchand : marchand", ns:SellAdvice(900002, link(900002)).best == "vendor")
check("lié quand ramassé : aucun conseil", ns:SellAdvice(900003, link(900003)) == nil)
a = ns:SellAdvice(900005, link(900005))
check("prix connu sous la valeur des composants : recherché", a.best == "ah" and not a.guess and a.ah == 1800 and a.wanted)
check("composant sans prix : on ne tranche pas", ns:SellAdvice(900006, link(900006)).best == nil)
-- Page Hôtel des ventes › Vendre
ns.MyInventory = function() local t = {}; for _, id in ipairs(BAG) do t[id] = 1 end return { bags = t } end
local _, _, bags = ns:PriceCompareList()
local by = {}; for _, c in ipairs(bags) do by[c.id] = c end
check("Vendre : bottes et gants à l'HV, plastron au marchand", by[900001].better and by[900005].better and by[900002] and not by[900002].better)
check("Vendre : ni pièce liée, ni liée quand ramassée", not by[900003] and not by[900004])
ns:ShowHub("home"); WFOHubFrame.ahVendor = true; ns:ShowHub("ah"); RunTimers()
local sub
for _, d in ipairs(WFOHubFrame.list) do if d.id == 900001 then sub = d.sub end end
check("la ligne le dit", sub and sub:find("HV environ", 1, true) and sub:find("recherché par les enchanteurs", 1, true) and true, sub)
-- Infobulle
local function tip(id, bound)
  local t = { out = {} }
  function t:AddLine(l) self.out[#self.out + 1] = tostring(l) end
  function t:AddDoubleLine(x, y) self.out[#self.out + 1] = tostring(x) .. " || " .. tostring(y) end
  function t:GetTooltipData() return {} end
  function t:GetName() return "WFOTipV" end
  t.GetItem = function() return "x", link(id) end
  _G.WFOTipVTextLeft4 = { GetText = function() return bound and "Lié" or "Pieds" end }
  ns._OnTooltipItem(t)
  return table.concat(t.out, "\n")
end
ns:SetConfort("sellWhere", false)
check("coupé : les deux prix, sans conseil", not tip(900001):find("Où le vendre", 1, true) and tip(900001):find("Prix de vente aux marchands", 1, true) ~= nil)
ns:SetConfort("sellWhere", true)
check("une ligne à la place des deux prix", not tip(900001):find("Prix de vente aux marchands", 1, true))
local s = tip(900001)
check("allumé : hôtel des ventes et enchanteurs", s:find("Où le vendre || |cff40ff40Hôtel des ventes, environ", 1, true) and s:find("Recherché par les enchanteurs", 1, true) and true, s)
check("marchand", tip(900002):find("Marchand, ", 1, true) ~= nil)
check("pièce liée : rien", not tip(900001, true):find("Où le vendre", 1, true))
-- Version courte : une pièce sans intérêt tient en une ligne, Maj donne tout
local realCmp = ns.CompareToEquipped
local N, O = -2.8, 52.6
ns.CompareToEquipped = function() return N, O, "Pieds" end
ns.SlotRank = function() return 200, 289, nil, { id = 13967, s = 59.9 } end
ns.OwnBetter = function() return { link = "[Bottes de bestiaire]", where = "bank" } end
ns:SetConfort("ownBetter", true); ns.opts.tooltip = true; ns.valGen = (ns.valGen or 0) + 1
local s2 = tip(900001)
check("sans intérêt : ni score, ni meilleur, ni « tu possèdes mieux »", s2:find("inutile", 1, true) and not s2:find("-2.8", 1, true) and not s2:find("Meilleur :", 1, true) and not s2:find("possèdes mieux", 1, true), s2)
IsShiftKeyDown = function() return true end
s2 = tip(900001)
check("Maj : tout le détail", s2:find("-2.8", 1, true) and s2:find("Meilleur :", 1, true) and s2:find("possèdes mieux", 1, true) and true)
IsShiftKeyDown = function() return false end
-- Aucune stat, seulement un effet (carotte de monture, insigne JcJ) : rien plutôt que « inutile »
do
  local stats = ns.GetItemStatTable
  ns.GetItemStatTable = function() return {} end
  N = 0; ns.valGen = ns.valGen + 1
  local e = tip(900003, true)
  check("objet à effet : aucune ligne de note, ni source en double", not e:find("inutile", 1, true) and not e:find("Meilleur", 1, true) and not e:find("Quête", 1, true), e)
  IsShiftKeyDown = function() return true end
  check("objet à effet, Maj : « effet non noté »", tip(900003, true):find("effet non noté", 1, true) ~= nil)
  IsShiftKeyDown = function() return false end
  ns.GetItemStatTable = function() return { INT = 5 } end; ns.valGen = ns.valGen + 1
  check("stats sans intérêt pour ta spé : « inutile »", tip(900003, true):find("inutile", 1, true) ~= nil)
  ns.GetItemStatTable = stats
end
N = 40; ns.valGen = ns.valGen + 1; s2 = tip(900001)
check("moins bonne : le score et l'écart, rien de plus", s2:find("40.0", 1, true) and not s2:find("Meilleur :", 1, true) and not s2:find("possèdes mieux", 1, true) and true)
N = 56; ns.valGen = ns.valGen + 1; s2 = tip(900001)
check("meilleure : la meilleure du jeu reste citée", s2:find("Meilleur :", 1, true) ~= nil)
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
