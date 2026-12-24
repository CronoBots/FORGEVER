-- Hôtel des ventes › Tendances : hausses et baisses des composants par rapport à leur prix habituel, moyenne par famille
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
-- classe et sous-classe : 7 = composant (5 tissu, 7 métal, 9 herbe), 2 = arme, 0 = consommable
local KIND = { [501] = { 7, 5 }, [502] = { 7, 5 }, [503] = { 7, 5 }, [504] = { 7, 7 }, [505] = { 7, 9 }, [506] = { 2, 7 }, [507] = { 0, 1 },
  [508] = { 7, 5 }, [509] = { 7, 5 }, [510] = { 7, 5 }, [511] = { 7, 9 } }
local oldInstant = C_Item.GetItemInfoInstant
C_Item.GetItemInfoInstant = function(l)
  local id = tonumber(l) or tonumber(tostring(l):match("item:(%d+)"))
  local k = KIND[id]
  if k then return id, "x", "x", "", 134400, k[1], k[2] end
  return oldInstant and oldInstant(l)
end
GetItemInfoInstant = C_Item.GetItemInfoInstant
local d = ns:AHData()
local day = math.floor(time() / 86400)
local function days(...) local t, v = {}, { ... }; for i, p in ipairs(v) do t[#t + 1] = (day - (#v - i)) .. ":" .. p end; return table.concat(t, ",") end
d.t = 1
d.hist = {
  [501] = days(1000, 1000, 1000, 700),          -- tissu : −30 %
  [502] = days(1000, 1000, 1000, 1050),         -- tissu : +5 %, sous le seuil
  [503] = days(1000, 1200, 800, 1000, 1500),    -- tissu : +50 % sur le prix du milieu (1000)
  [504] = days(2000, 2000, 2000, 2600),         -- métal : +30 %
  [505] = days(500, 500, 400),                  -- herbe : deux jours d'avant seulement
  [506] = days(9000, 9000, 9000, 1000),         -- une arme : jamais
  [507] = days(300, 300, 300, 150),             -- consommable : −50 %, sans famille
  [508] = days(10, 10, 10, 1),                  -- prix habituel trop bas
  [509] = (day - 9) .. ":1000," .. (day - 8) .. ":1000," .. (day - 7) .. ":1000," .. (day - 5) .. ":100", -- pas lu depuis cinq jours
  [510] = (day - 40) .. ":1," .. (day - 4) .. ":1000," .. (day - 3) .. ":1000," .. (day - 2) .. ":1000," .. (day - 1) .. ":1000", -- lu hier, vieux jour ignoré
  [511] = "n'importe quoi",
}
local t = ns:AHTrends()
local function ids(l) local o = {}; for _, x in ipairs(l) do o[#o + 1] = x.id end; return table.concat(o, " ") end
check("baisses : la plus forte d'abord", ids(t.down) == "507 501", ids(t.down))
check("hausses : la plus forte d'abord", ids(t.up) == "503 504", ids(t.up))
check("écarts justes", math.abs(t.down[2].pct + 30) < 0.01 and math.abs(t.up[1].pct - 50) < 0.01 and t.up[1].usual == 1000 and t.up[1].now == 1500 and t.up[1].days == 4)
check("prix suivis : arme, historique court, prix trop bas ou trop vieux écartés", t.n == 6, t.n)
check("famille : la moyenne des tissus", #t.fam == 1 and t.fam[1].key == "cloth" and t.fam[1].n == 4 and math.abs(t.fam[1].pct - (-30 + 5 + 50 + 0) / 4) < 0.01, t.fam[1] and t.fam[1].pct)
check("même lecture : même réponse, sans recalcul", ns:AHTrends() == t)
d.t = 2; d.hist[501] = days(1000, 1000, 1000, 1000)
local t2 = ns:AHTrends()
check("nouvelle lecture : refait", t2 ~= t and ids(t2.down) == "507", ids(t2.down))
d.hist = nil; d.t = 3
check("aucun historique : rien, sans erreur", ns:AHTrends().n == 0 and #ns:AHTrends().up == 0)

-- La page
d.t = 4
d.hist = { [501] = days(1000, 1000, 1000, 700), [502] = days(1000, 1000, 1000, 1050), [503] = days(1000, 1200, 800, 1000, 1500), [504] = days(2000, 2000, 2000, 2600) }
ns:ShowHub("ah"); local hub = WFOHubFrame
local function rows() local o = {}; for _, r in ipairs(hub.rows) do if r:IsShown() and r.data then o[#o + 1] = r.data end end return o end
local btn
for _, b in ipairs(hub.toolButtons) do
  for _, sb in ipairs(b:IsShown() and rawget(b, "segs") or {}) do if sb:IsShown() and sb.text and sb.text._text == "Tendances" then btn = sb end end
end
check("bouton « Tendances » dans la page", btn ~= nil)
if btn then btn:GetScript("OnClick")(btn) else hub.ahTrend = true; ns:ShowHub("ah") end
check("un clic ouvre la vue", hub.ahTrend == true and not hub.ahVendor)
local H = FORGEVER_NS._HeroFrame
check("en-tête : le compte des baisses et des hausses", tostring(H.title._text):find("1 en baisse, 2 en hausse", 1, true) ~= nil, H.title._text)
local list, heads, items = hub.list or rows(), {}, {}
for _, r in ipairs(list) do if r.header then heads[#heads + 1] = r.header elseif r.id then items[#items + 1] = r end end
check("trois groupes : famille, baisses, hausses", #heads == 3 and heads[1] == "Par famille" and heads[2]:find("baisse") and heads[3]:find("hausse"), table.concat(heads, " | "))
check("une ligne par objet qui bouge", #items == 3 and items[1].id == 501 and items[1].right == "−30 %" and items[2].id == 503 and items[2].right == "+50 %", items[1] and items[1].right)
check("la ligne dit le prix habituel et le prix du moment", tostring(items[1].sub):find("D'habitude", 1, true) and tostring(items[1].sub):find("maintenant", 1, true), items[1].sub)
local fam
for _, r in ipairs(list) do if r.title == "Tissus" then fam = r end end
check("famille des tissus : sa moyenne", fam and fam.right == "+8 %" and fam.right2 == "en moyenne", fam and fam.right)
d.hist = {}; d.t = 5; ns:ShowHub("ah")
check("rien à montrer : la page le dit", tostring(H.title._text):find("Pas encore de tendance", 1, true) ~= nil, H.title._text)
hub.ahTrend = false; ns:ShowHub("ah")
check("retour à « Acheter » : sa page", tostring(H.title._text):find("en vente", 1, true) ~= nil, H.title._text)

print(fails == 0 and "OK     Tendances de l'hôtel des ventes" or ("ÉCHEC  " .. fails))
if fails > 0 then os.exit(1) end
