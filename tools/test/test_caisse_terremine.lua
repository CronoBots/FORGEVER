-- Caisse de ravitaillement endommagée de Terremine : contenu (Wowhead Forever, 1 108 caisses) et valeur moyenne aux prix
-- de l'hôtel des ventes, dans son infobulle (Réglages › Infobulles › Caisses et commissions). Bâton légendaire Taldramir :
-- une note de source à la place de « source inconnue ».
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
  ns._OnTooltipItem(t)
  return plain(table.concat(t.out, "\n"))
end

-- 1) Données : 19 objets, chances entre 0 et 1
local c = ns.REAL_CRATE
check("19 objets possibles", #c.items == 19, #c.items)
local sum = 0
for _, x in ipairs(c.items) do sum = sum + x[2] end
check("1 108 caisses ouvertes, plus d'un objet par caisse en moyenne", c.opened == 1108 and sum > c.opened, sum)

-- 2) Valeur moyenne : prix connus seulement, « ≈ » s'il en manque
local real = ns.AHPrice
ns.AHPrice = function(_, id) if id == 13468 then return 100000 elseif id == 15417 then return 2000 end end -- lotus noir 10 po, cuir 20 pa
local rows, total, missing = ns:RealCrateValue()
local want = 64 / 1108 * 1 * 100000 + 103 / 1108 * 2.5 * 2000
check("valeur moyenne", math.abs(total - want) < 0.01, total .. " / " .. want)
check("prix inconnus comptés", missing == 17, missing)
check("le plus rentable d'abord (lotus noir)", rows[1].item == 13468, rows[1].item)

-- 3) Infobulle : rien tant que l'option est coupée, puis le contenu et la valeur
check("coupée au départ", not ns:ConfortOn("crateTip"))
local off = tip(LINK(272151))
check("coupée : pas de contenu", not off:find("Peut contenir", 1, true), off)
ns:SetConfort("crateTip", true); RunTimers()
local on = tip(LINK(272151))
check("allumée : le contenu", on:find("Peut contenir", 1, true) ~= nil, on)
check("allumée : 6 lignes puis le reste", on:find("et 13 autres objets", 1, true) ~= nil, on)
check("allumée : valeur moyenne approchée", on:find("Valeur moyenne à l'hôtel des ventes  ||  ≈", 1, true) ~= nil, on)
ns:SetConfort("crateTip", false); RunTimers()
ns.AHPrice = real

-- 4) Taldramir : note de source avec « D'où vient l'objet »
ns.opts.tooltip = false; ns.gen = (ns.gen or 0) + 1
ns:SetConfort("bossDrops", true); RunTimers()
local s = tip(LINK(266153))
check("Taldramir : suite de quêtes légendaire", s:find("Suite de quêtes légendaire", 1, true) ~= nil, s)
ns:SetConfort("bossDrops", false); RunTimers()

if fails > 0 then error(fails .. " échec(s)") end
print("OK test_caisse_terremine")
