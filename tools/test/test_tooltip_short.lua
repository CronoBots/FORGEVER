-- Infobulle d'objet courte (09/12/2026 : bloc FORGEVER jugé trop long) : montants arrondis, fabrication en deux
-- lignes sans formule, moyenne de l'HV seulement pour une bonne affaire, pas de conseil de vente pour un objet lié
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local function plain(x) return (x:gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", "")) end

local ID = 90011
ns.db.crafts = ns.db.crafts or {}
ns.db.crafts[ID] = { r = { [90012] = 2 }, m = 1, p = "Travail du cuir", by = { "Moi" } }
local P = { [90012] = 1241748, [ID] = 2779886 }
local realAH, realDeal, realCmp = ns.AHPrice, ns.AHDeal, ns.PriceCompare
ns.AHPrice = function(_, id) return P[id] end
ns.AHDeal = function() return nil, 2754449 end
ns.PriceCompare = function() return { ah = P[ID], sell = 32856, better = 2607636 } end

local function tip(boundText)
  local t = { out = {} }
  function t:AddLine(l) self.out[#self.out + 1] = l end
  function t:AddDoubleLine(a, b) self.out[#self.out + 1] = a .. "  ||  " .. b end
  function t:GetName() return "WFOTestTip" end
  t.GetItem = function() return "x", "|cff0070dd|Hitem:" .. ID .. "::::::::60:::::|h[Armure de l'aube]|h|r" end
  _G.WFOTestTipTextLeft4 = { GetText = function() return boundText end }
  ns._OnTooltipItem(t)
  return plain(table.concat(t.out, "\n"))
end

local free = tip("Torse")
print(free)
check("fabrication : coût le plus bas, arrondi (2 × 124 po 17 pa = 248 po)", free:find("Coût de fabrication  ||  248", 1, true) ~= nil)
check("bénéfice à l'HV sur une ligne (278 po − 5 % − 248 po = 15 po 74 pa), sans formule", free:find("Bénéfice à l'HV  ||  +15 74", 1, true) ~= nil and not free:find("commission", 1, true))
check("prix à l'HV arrondi (277 po 98 pa 86 pc → 278 po), sans moyenne", free:find("Hôtel des ventes  ||  278\n", 1, true) ~= nil
  and not free:find("moy", 1, true))
check("objet non lié : « Rapporte plus à l'HV »", free:find("Rapporte plus à l'HV  ||  +261", 1, true) ~= nil)
check("plus de « Coût en achetant » ni de « Vends-le »", not free:find("achetant", 1, true) and not free:find("Vends-le", 1, true))

local bound = tip("Lié")
check("objet lié : pas de conseil de vente", not bound:find("Rapporte plus", 1, true) and bound:find("Hôtel des ventes", 1, true) ~= nil)

ns.AHDeal = function() return 12, 3159000 end
check("bonne affaire : écart à la moyenne", tip("Torse"):find("(−12 % sous la moyenne)", 1, true) ~= nil)

ns.AHPrice, ns.AHDeal, ns.PriceCompare = realAH, realDeal, realCmp
ns.db.crafts[ID] = nil
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("OK infobulle courte") end
