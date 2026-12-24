-- Fiche d'un objet : pour quelles classes et spés il est en tête (24/12/2026, « comment savoir pour quelle classe
-- c'est un BiS ? »)
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function lines(id)
  local t = {}
  for _, l in ipairs(ns._HubItemDetail({ id = id }).lines) do t[l[1]] = l[2] end
  return t
end
-- Un objet en tête pour une autre classe que la tienne : sa classe et sa spé sont dites
local pick, rows
for key, list in pairs(ns.BIS_CONSENSUS) do
  if ns.PROFILES[key] and ns.PROFILES[key].class ~= "HUNTER" then
    for id in pairs(ns.ITEMS_DB) do
      local r = ns:BisSpecs(id, "pre")
      if r and #r > 0 and r[1].class ~= "HUNTER" then pick, rows = id, r break end
    end
  end
  if pick then break end
end
check("un objet en tête pour une autre classe", pick ~= nil)
local L = lines(pick)
local txt = L["En tête avant raid"] or ""
local cls = ns.PROFILES[rows[1].key or ""] and ns.PROFILES[rows[1].key].name:match("^(.-)%s*–")
check("fiche : « En tête avant raid », avec la classe", txt ~= "" and (not cls or txt:find(cls, 1, true) ~= nil), txt)
check("fiche : le rang est dit", txt:find("(le meilleur)", 1, true) ~= nil or txt:find("e)", 1, true) ~= nil, txt)
check("fiche : pas de « aucune spé » en plus", L["En tête pour"] == nil)
local n = 0
for _ in txt:gmatch("[^\n]+") do n = n + 1 end
local classes = {}
for _, x in ipairs(rows) do classes[x.class .. x.rank] = true end
local want = 0; for _ in pairs(classes) do want = want + 1 end
check("une ligne par classe et par rang", n == want, n .. " / " .. want)
-- Un objet que personne ne met en tête
local none
for id in pairs(ns.ITEMS_DB) do if not ns:BisSpecs(id, "pre") and not ns:BisSpecs(id, "raid") then none = id break end end
local N = lines(none)
check("objet dans aucune liste : « Aucune spé ne le met dans ses cinq premiers. »", N["En tête pour"] and N["En tête pour"]:find("Aucune spé", 1, true) ~= nil and not N["En tête avant raid"] and not N["En tête avec le raid"], none)
-- Liste de raid
local raid
for id in pairs(ns.ITEMS_DB) do local r = ns:BisSpecs(id, "raid"); if r and #r > 0 then raid = id break end end
if raid then check("objet de la liste de raid : « En tête avec le raid »", lines(raid)["En tête avec le raid"] ~= nil, raid) end
print(fails == 0 and "FICHE BIS : TOUT OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
