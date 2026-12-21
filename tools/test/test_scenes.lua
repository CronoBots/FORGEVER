-- « Chaque page a sa scène » (21/12/2026) : cartes côte à côte, trois meilleures pièces au clic, grande affiche des
-- donjons, galerie de portraits de la guilde
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, got) print((ok and "OK     " or "ÉCHEC  ") .. label .. (ok and "" or "  (" .. tostring(got) .. ")")); if not ok then fails = fails + 1 end end
local hub
local function show(p) ns:ShowHub(p); RunTimers(); hub = WFOHubFrame; return hub.list end
-- Mes 3 meilleures : trois cartes par rangée, sous le titre de l'emplacement
local L = show("best3")
local i = 0
for k, d in ipairs(L) do if d.header and L[k + 3] and L[k + 3].cell then i = k break end end
check("trois cartes sur la même rangée", i > 0 and L.y[i + 1] == L.y[i + 2] and L.y[i + 2] == L.y[i + 3], i)
check("côte à côte, sans se toucher", i > 0 and L.x[i + 1] == 0 and L.x[i + 2] >= L.w[i + 1] + 5 and L.x[i + 3] > L.x[i + 2])
local nxt = L[i + 4]
check("le titre suivant commence sous la rangée", not nxt or L.y[i + 4] == L.y[i + 3] + L.h[i + 3], nxt and L.y[i + 4])
local r = L.row[i + 1]
check("la carte est dessinée, pas la ligne", r and rawget(r, "cardF") and r.cardF:IsShown() and not r.icon:IsShown() and (r.cardF.name:GetText() or "") ~= "")
-- Les lignes resservent : une page en liste n'a plus aucune carte
L = show("chars")
local left = 0
for _, x in ipairs(hub.rows) do local c = rawget(x, "cardF"); if x:IsShown() and c and c:IsShown() then left = left + 1 end end
check("page en liste : plus aucune carte", left == 0, left)
-- Donjons : grande affiche
L = show("instances")
local hero
for _, f in ipairs({ hub.instCards or false, hub.instView or false }) do if type(f) == "table" and rawget(f, "hero") then hero = f.hero end end
local x = ns._BestInst({ { zid = 1, open = true, min = 58, max = 60, ups = 2 }, { zid = 2, open = true, min = 58, max = 60, ups = 9 }, { zid = 3, open = false, min = 58, max = 60, ups = 50 }, { zid = 4, open = true, raid = true, min = 60, max = 60, ups = 80 } })
check("meilleur choix : le donjon ouvert qui améliore le plus, un raid seulement à défaut", x and x.zid == 2, x and x.zid)
check("rien à gagner nulle part : pas d'affiche", ns._BestInst({ { zid = -1, open = true, min = 58, max = 60, ups = 0 } }) == nil)
-- Guilde : portraits par défaut, liste au choix
GetPlayerInfoByGUID = function() return "Chasseur", "HUNTER", "Troll", "Troll", 3, "x", "" end
show("guild")
local list = ns._GuildTabList("members")
check("membres : un portrait chacun", #list > 0 and list[1].cell == 6 and type(list[1].who) == "table" and list[1].who.line ~= "", list[1] and list[1].cell)
show("g:members")
local menu
for _, b in ipairs(hub.toolButtons) do if b:IsShown() and ToolText(b):find("Trier par", 1, true) then menu = b end end
PickChoice(menu, "Afficher en liste")
check("« Afficher en liste », au bout de « Trier par »", ns.db.gMembersList == true)
list = ns._GuildTabList("members")
check("« Liste » : les lignes d'avant", #list > 0 and list[1].cell == nil)
ns.db.gMembersList = nil
-- Équipement : le clic sur une pièce propose ses meilleures
show("gear")
local a = hub.armory
local b = type(a) == "table" and a.slots and a.slots[1]
if b then hub.planTab = "detail"; b:GetScript("OnClick")(b, "LeftButton") end
local p, n = hub.detail, 0
for _, y in ipairs(type(p) == "table" and rawget(p, "bestRows") or {}) do if y:IsShown() then n = n + 1 end end
check("clic sur une pièce : ses 3 meilleures", n == 3, n)
if n > 0 then local y = p.bestRows[1]; y:GetScript("OnClick")(y); check("clic sur l'une : sa fiche", hub.selKey ~= nil or hub.detailShown) end
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
