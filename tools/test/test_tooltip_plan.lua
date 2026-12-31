-- Infobulle d'un plan : son prix à lui, pas celui de l'objet fabriqué (21/12/2026, patron du diadème en étoffe lunaire)
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, got) print((ok and "OK     " or "ÉCHEC  ") .. label .. (ok and "" or " : " .. tostring(got))); if not ok then fails = fails + 1 end end
local function plain(x) return (x:gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local MADE, PLAN = 14140, 14509
local P = { [MADE] = 2950000, [PLAN] = 209590 }
local NAMES = { [MADE] = "Diadème en étoffe lunaire", [PLAN] = "Patron : Diadème en étoffe lunaire" }
ns.AHPriceInfo = function(_, id) if P[id] then return P[id], time(), "me" end end
ns.AHHistory = function() return nil, 0 end
ns.VendorSellPrice = function() return 15000 end
ns.PriceCompare = function() end
local real = GetItemInfo
GetItemInfo = function(x)
  local id = tonumber(x) or tonumber(tostring(x):match("item:(%d+)"))
  if id == MADE or id == PLAN then if NAMES[id] then return NAMES[id], "|Hitem:" .. id .. "|h[" .. NAMES[id] .. "]|h" end return nil end
  return real(x)
end
if C_Item then C_Item.GetItemInfo = GetItemInfo end
local function tip(data)
  local t = { out = {} }
  function t:GetTooltipData() return data end
  function t:AddLine(l) self.out[#self.out + 1] = l end
  function t:AddDoubleLine(a, b) self.out[#self.out + 1] = a .. "  ||  " .. b end
  function t:GetName() return "WFOTestTip" end
  t.GetItem = function() return "x", "|Hitem:" .. MADE .. "|h[x]|h" end -- (le jeu donne l'objet fabriqué)
  ns._OnTooltipItem(t)
  return plain(table.concat(t.out, "\n"))
end
local function shows(s, price)
  for l in s:gmatch("[^\n]+") do if l:find("Hôtel des ventes", 1, true) and l:find("  ||  " .. plain(ns.MoneyShort(price)), 1, true) then return true end end
  return false
end
local title = { { leftText = NAMES[PLAN] } }
local a = tip({ id = PLAN, lines = title })
check("numéro du plan : prix du plan", shows(a, P[PLAN]) and not shows(a, P[MADE]), a)
check("plus de score ni de source de l'objet fabriqué", not a:find("Artisanat", 1, true) and not a:find("inutile", 1, true), a)
local b = tip({ id = MADE, lines = title })
check("numéro de l'objet, titre du plan : prix du plan", shows(b, P[PLAN]) and not shows(b, P[MADE]), b)
local keep = NAMES[PLAN]; NAMES[PLAN] = nil
local c = tip({ id = MADE, lines = title })
check("nom du plan pas encore chargé : prix du plan", shows(c, P[PLAN]), c)
NAMES[PLAN] = keep
P[PLAN] = nil
check("plan sans prix connu : pas celui de l'objet", not tip({ id = PLAN, lines = title }):find("Hôtel des ventes", 1, true))
local d = tip({ id = MADE, lines = { { leftText = NAMES[MADE] } } })
check("l'objet lui-même : son prix", shows(d, P[MADE]), d)
print(fails == 0 and "PLAN OK" or "ERROR " .. fails .. " échec(s)")
