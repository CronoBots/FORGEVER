-- Prix de l'hôtel des ventes partagés avec la guilde (GuildAH.lua) : après un scan, les prix lus partent à la guilde
-- (message « H », base 36, âge en minutes) ; chaque membre les garde 7 jours et le prix utilisé est le plus récent
-- (le sien ou celui de la guilde). Un arrivant dit depuis quand il est à jour (4e champ de « Q ») et reçoit les prix
-- lus pendant son absence, d'un seul membre. Réglage « Partager les prix de l'hôtel des ventes » coupé : rien n'est
-- envoyé, les prix des autres arrivent toujours.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local function run() for _ = 1, 50 do if #TIMERS == 0 then break end RunTimers() end end
run()

-- Demande d'arrivée : 4e champ = depuis quand on a les prix de la guilde (0 : jamais)
local q
for _, s in ipairs(SENT) do q = s[2]:match("^1~Q~(.*)$") or q end
check("connexion : la demande « Q » dit depuis quand on a les prix (4e champ)", q and select(4, strsplit("^", q)) == "0")

-- Messages « H » envoyés depuis « from » (réassemblés s'ils sont en plusieurs morceaux)
local function sentH(from)
  local out, parts = {}, {}
  for i = from, #SENT do
    local m = SENT[i][2]
    local b = m:match("^1~H~(.*)$")
    if b then out[#out + 1] = b end
    local id, k, n, chunk = m:match("^1~M~(%d+)~(%d+)~(%d+)~(.*)$")
    if id then
      parts[id] = parts[id] or {}
      parts[id][tonumber(k)] = chunk
      if #parts[id] == tonumber(n) then
        local body = table.concat(parts[id])
        local hb = body:match("^H~(.*)$")
        if hb then out[#out + 1] = hb end
      end
    end
  end
  return out
end
-- Rejoue des messages comme s'ils venaient d'un autre membre
local function replay(list, who)
  for _, b in ipairs(list) do ns:OnGuildMessage("WFOG", "1~H~" .. b, "GUILD", who) end
  run()
end

-- 1. Envoi après un scan
local d = ns:AHData()
local now = time()
d.prices = { [19019] = { p = 5000000, n = 1 }, [2589] = { p = 120, n = 20 } }
d.t = now
d.reagents = { [2592] = { p = 300, t = now - 120 } }
-- 150 objets de plus : plusieurs messages
for i = 1, 150 do d.prices[30000 + i] = { p = 10000 + i, n = 1 } end
local from = #SENT + 1
ns:ShareAHPrices()
run()
local h = sentH(from)
local entries = 0
for _, b in ipairs(h) do for _ in b:gmatch("[^,]+") do entries = entries + 1 end end
print("  messages H :", #h, "prix :", entries)
check("après un scan : les prix partent à la guilde, en plusieurs messages", #h >= 2 and entries == 153)
check("format : « d^^objet.prix.âge » en base 36", h[1]:match("^d%^%^[%w%.]+") ~= nil and h[1]:find(ns._b36(19019) .. "." .. ns._b36(5000000) .. ".0", 1, true) ~= nil)
local longest = 0
for i = from, #SENT do longest = math.max(longest, #SENT[i][2]) end
check("chaque message du jeu fait 255 caractères au plus", longest <= 255)

-- Deuxième envoi juste après : rien de nouveau, rien n'est renvoyé
from = #SENT + 1
ns:ShareAHPrices()
run()
check("rien de nouveau depuis le dernier envoi : aucun message", #sentH(from) == 0)

-- 2. Réception par un autre membre : on oublie nos prix et on rejoue les messages
d.prices, d.reagents, d.t, d.guild = {}, {}, 0, {}
replay(h, "Brennos-Hurlesang")
local g = d.guild
check("réception : prix gardés avec l'auteur", g[19019] and g[19019].p == 5000000 and g[19019].by and g[19019].by:find("Brennos", 1, true) ~= nil)
check("réception : prix du composant et son âge (2 min)", g[2592] and g[2592].p == 300 and math.abs((g[2592].t or 0) - (now - 120)) <= 60)
check("prix utilisé : celui de la guilde quand on n'en a pas", ns:AHPrice(19019) == 5000000 and ns:AHPrice(2592) == 300)

-- Le plus récent l'emporte : notre scan d'il y a 3 jours contre celui de la guilde d'aujourd'hui, puis l'inverse
d.prices[19019] = { p = 4000000, n = 2 }; d.t = now - 3 * 86400
check("prix de la guilde plus récent que notre scan : il l'emporte", ns:AHPrice(19019) == 5000000)
d.t = now + 60
check("notre scan plus récent : notre prix", ns:AHPrice(19019) == 4000000)
d.t = now - 3 * 86400

-- Un prix plus ancien n'écrase pas un plus récent ; messages invalides ignorés
replay({ "d^^" .. ns._b36(19019) .. "." .. ns._b36(1) .. "." .. ns._b36(600) }, "Vieux-Hurlesang")
check("prix plus ancien reçu : ignoré", g[19019].p == 5000000)
replay({ "d^^0.zz.0," .. ns._b36(777) .. ".0.0," .. ns._b36(778) .. "." .. ns._b36(1e12) .. ".0," .. ns._b36(779) .. ".64.zzzz" }, "Faux-Hurlesang")
check("objet 0, prix nul, prix énorme ou âge de plus de 7 jours : ignorés", not g[0] and not g[777] and not g[778] and not g[779])

-- Améliorations en vente : l'objet vu par la guilde, avec le nom de celui qui l'a lu
local realDB, realWear, realGain = ns.DBItem, ns.CanWear, ns.UpgradeGain
ns.DBItem = function(id) return id == 19019 and { loc = "INVTYPE_CHEST" } or nil end
ns.CanWear = function() return true end
ns.UpgradeGain = function(_, key) if key == "wfo:19019" then return 12, 8, "Torse" end end
local ups = ns:AHUpgrades()
ns.DBItem, ns.CanWear, ns.UpgradeGain = realDB, realWear, realGain
check("améliorations : objet de la guilde au prix de la guilde, avec son auteur", ups[1] and ups[1].id == 19019 and ups[1].price == 5000000
  and ups[1].guild and ups[1].guild:find("Brennos", 1, true) ~= nil)

-- Page Hôtel des ventes : nombre de prix de la guilde et dernier auteur
ns:ShowHub("ah")
local sub = tostring(WFOHubFrame.pageSub:GetText())
print("  sous-titre :", sub)
check("page HV : « Guilde : N prix, dernier lu par … »", sub:find("Guilde : 153 prix, dernier lu par Brennos", 1, true) ~= nil)

-- 3. Arrivée d'un membre : il est à jour depuis 1 h → on lui renvoie les prix lus depuis (une seule réponse)
d.ahSyncT = nil
do local e = g[2589]; e.t = now - 2 * 3600; g[2589] = e end -- lu il y a 2 h : il l'a déjà
from = #SENT + 1
ns:OnGuildMessage("WFOG", "1~Q~2^0^0^" .. (now - 3600), "GUILD", "Arrivant-Hurlesang")
run()
local r = sentH(from)
local back, has2589 = 0, false
for _, b in ipairs(r) do
  check("réponse à l'arrivant marquée « * »", b:sub(1, 3) == "d^*")
  for e in b:gmatch("[^,%^]+%.[^,]+") do back = back + 1; if e:match("^" .. ns._b36(2589) .. "%.") then has2589 = true end end
end
print("  réponse à l'arrivant :", #r, "message(s),", back, "prix")
check("arrivant : prix lus depuis son départ renvoyés, pas les plus anciens", back == 152 and not has2589)

-- Un autre membre a déjà répondu avant nous : pas de deuxième réponse
from = #SENT + 1
ns:OnGuildMessage("WFOG", "1~Q~2^0^0^" .. (now - 3600), "GUILD", "Autre-Hurlesang")
ns:OnGuildMessage("WFOG", "1~H~d^*^" .. ns._b36(19019) .. "." .. ns._b36(5000000) .. ".0", "GUILD", "Rapide-Hurlesang")
run()
check("un autre membre a déjà répondu : pas de deuxième réponse", #sentH(from) == 0)

-- Version sans partage des prix (pas de 4e champ) : rien
from = #SENT + 1
ns:OnGuildMessage("WFOG", "1~Q~2^0^0", "GUILD", "Ancien-Hurlesang")
run()
check("arrivant d'une version précédente : pas de prix envoyés", #sentH(from) == 0)

-- 4. Réglage coupé : nos prix ne partent plus
ns.opts.ahShare = false
d.t = time() + 120; d.prices = { [12345] = { p = 999, n = 1 } }; d.ahSharedT = 0
from = #SENT + 1
ns:ShareAHPrices()
run()
check("partage coupé : aucun prix envoyé après un scan", #sentH(from) == 0)
ns.opts.ahShare = true

-- 5. Prix de plus de 7 jours oubliés à la connexion
g[4444] = { p = 10, t = now - 8 * 86400, by = "X" }
FireEvent("PLAYER_LOGIN")
check("connexion : prix de plus de 7 jours oubliés", g[4444] == nil and g[19019] ~= nil)

-- 6. Longue lecture : tout part, 1000 prix à la fois, toutes les 2 minutes (avant le 11/12/2026, le reste n'arrivait jamais)
d.prices = {}
for i = 1, 2300 do d.prices[300000 + i] = { p = 1000 + i, n = 3 } end
d.t = time() + 600; d.ahSharedT = 0
from = #SENT + 1
ns:ShareAHPrices(); run()
local n, first = 0, {}
for _, b in ipairs(sentH(from)) do for id in b:gmatch("(%w+)%.%w+%.%w+") do n = n + 1; first[id] = (first[id] or 0) + 1 end end
local twice = 0
for _, k in pairs(first) do if k > 1 then twice = twice + 1 end end
check("longue lecture : les 2300 prix partent, chacun une fois (" .. n .. ")", n == 2300 and twice == 0)
from = #SENT + 1
ns:ShareAHPrices(); run()
check("relu sans changement : rien n'est renvoyé", #sentH(from) == 0)

-- 7. Déconnexion au milieu d'un long envoi : la suite n'est pas notée comme envoyée
do
  local after = C_Timer.After
  d.prices = {}
  for i = 1, 1500 do d.prices[500000 + i] = { p = 1000 + i, n = 3 } end
  d.t = time() + 300; d.ahSharedT = 5
  local later = {}
  C_Timer.After = function(s, f) if s >= 100 then later[#later + 1] = f else f() end end
  from = #SENT + 1
  GetTime, d._now = function() return 1e6 end, GetTime
  ns:ShareAHPrices()
  check("long envoi en cours : la lecture n'est pas encore notée comme partagée", #sentH(from) > 0 and d.ahSharedT == 5 and #later == 1)
  if later[1] then later[1]() end
  check("dernier prix parti : la lecture est notée comme partagée", d.ahSharedT > 5 and #later == 1)
  C_Timer.After, GetTime, d._now = after, d._now, nil
end

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("PRIX HV PARTAGÉS OK") end
