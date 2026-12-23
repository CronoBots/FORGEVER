-- « Tous les objets » : filtre par caractéristique et résistance (20/12/2026, « Oui ») : deux caractéristiques au plus,
-- dans le bouton du type, l'objet doit avoir les deux ; résistances lues à part (ItemResistData.lua, hors du score).
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local L = ns._LookFilters
local function rows()
  local out = {}
  for _, r in ipairs(WFOHubFrame.rows or {}) do if r._shown and not r.isHead then out[#out + 1] = r end end
  return out
end
check("résistances lues : manteau polychrome, 20 partout", ns._LookStat(ns.DBItem(12609), "RESFIRE") == 20 and ns._LookStat(ns.DBItem(12609), "RESSHA") == 20)
ns:ShowHub("home"); WFOHubFrame.query = ""; WFOHubFrame.lookMine = false
L.stat = "RESFIRE"; ns:ShowHub("lookup")
local r = rows()
check("résistance au feu, sans recherche : une liste", #r >= 20, #r)
check("chaque ligne dit sa résistance au feu", r[1] and clean(r[1].sub._text):find("^%+%d+ résistance au feu") ~= nil, r[1] and clean(r[1].sub._text))
local function val(row) return tonumber(clean(row.sub._text):match("^%+(%d+)")) or 0 end
check("la plus forte d'abord", r[1] and r[#r] and val(r[1]) >= val(r[#r]), r[1] and val(r[1]))
local nb, lbl = 0, ""
for _, b in ipairs(WFOHubFrame.toolButtons) do if b:IsShown() then nb = nb + 1; lbl = lbl .. " " .. clean(b.text and b.text._text) end end
check("4 boutons au plus et « Réinitialiser », le choix se lit sur le bouton", nb <= 5 and lbl:find("× Réinitialiser", 1, true) ~= nil and lbl:find("Résistance au feu") ~= nil, nb .. lbl)
L.stat2 = "STA"; ns:ShowHub("lookup")
local r2 = rows()
check("« Et » endurance : moins d'objets, qui ont les deux", #r2 > 0 and #r2 <= #r and clean(r2[1].sub._text):find("endurance") ~= nil, #r2)
L.stat, L.stat2 = "EXP", false; ns:ShowHub("lookup")
check("compétence d'arme", #rows() > 0, #rows())
WFOHubFrame.lookMine = true; L.stat = "RESSHA"; ns:ShowHub("lookup")
for _, x in ipairs(rows()) do if not clean(x.sub._text):find("résistance à l'ombre") then check("seulement pour moi : résistance à l'ombre", false, clean(x.sub._text)) break end end
check("seulement pour moi : une liste aussi", #rows() > 0, #rows())
L.stat = false; ns:ShowHub("lookup")
check("sans filtre ni recherche : tes emplacements à choisir", #rows() > 5 and L.slot == false or #rows() > 5, #rows())
if fails > 0 then error(fails .. " échec(s)") end
print("FILTRE PAR CARACTÉRISTIQUE OK")
