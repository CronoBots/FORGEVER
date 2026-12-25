-- Prix de l'hôtel des ventes, 25/12/2026 (« mes membres de guilde ont tous des prix différents », « combien il y en avait
-- à l'HV lors de la dernière analyse ? », « entre tous les joueurs qui possèdent l'addon ») :
--  · le nombre en vente voyage avec le prix, et se lit avec ns:AHCountInfo ;
--  · un arrivant reçoit tous les prix lus pendant son absence, par tranches ;
--  · les prix passent par le groupe, de joueur en joueur, puis sont relayés à la guilde ;
--  · les deux partages sont allumés d'office pour tous (accord du 25/12/2026) et se coupent.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local inGroup = false
function IsInGroup() return inGroup end
function IsInRaid() return false end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, more) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and more) and ("  → " .. tostring(more)) or "")); if not ok then fails = fails + 1 end end
local function run() for _ = 1, 400 do if #TIMERS == 0 then break end RunTimers() end end
run()
local b36 = ns._b36
local function guildH(from)
  local out, parts = {}, {}
  for i = from, #SENT do
    local m = SENT[i][2]
    if SENT[i][1] ~= "WFOP" then
      local b = m:match("^1~H~(.*)$")
      if b then out[#out + 1] = b end
      local id, k, n, chunk = m:match("^1~M~(%d+)~(%d+)~(%d+)~(.*)$")
      if id then
        parts[id] = parts[id] or {}
        parts[id][tonumber(k)] = chunk
        if #parts[id] == tonumber(n) then
          local hb = table.concat(parts[id]):match("^H~(.*)$")
          if hb then out[#out + 1] = hb end
        end
      end
    end
  end
  return out
end
local function worldSent(from)
  local out = {}
  for i = from, #SENT do if SENT[i][1] == "WFOP" then out[#out + 1] = SENT[i] end end
  return out
end
local function entries(list) local n = 0; for _, b in ipairs(list) do for _ in (b:match("^d%^[^%^]*%^(.*)$") or b):gmatch("[^,]+") do n = n + 1 end end return n end

check("les deux partages de prix : allumés d'office (accord du 25/12/2026)", ns.ConfortRow("ahShareWorld") ~= nil and ns:ConfortOn("ahShareWorld") == true and ns.opts.ahShare == true)
check("… allumé une seule fois chez qui avait déjà l'addon : coupé ensuite, il le reste", (function()
  local keep = WFO_DB
  WFO_DB = { optsV = 14, opts = { ahShare = false } }; ns:InitDB()
  local once = ns.opts.ahShare == true
  ns.opts.ahShare = false; ns:InitDB()
  local kept = ns.opts.ahShare == false
  WFO_DB = keep; ns:InitDB()
  return once and kept and ns.opts.ahShare == true
end)())

-- 1. Le nombre en vente voyage avec le prix
local d = ns:AHData()
local now = time()
d.prices = { [19019] = { p = 5000000, n = 3 }, [2589] = { p = 120, n = 240 } }
d.t = now
local from = #SENT + 1
ns:ShareAHPrices(); run()
local h = guildH(from)
check("envoi à la guilde : « objet.prix.âge.nombre »", #h >= 1 and table.concat(h, ","):find(b36(19019) .. "." .. b36(5000000) .. ".0." .. b36(3), 1, true) ~= nil, h[1])
check("ns:AHCountInfo : ta lecture", (function() local n, t, who = ns:AHCountInfo(2589); return n == 240 and t == now and who == "me" end)())
-- Reçu d'un membre : ancien format (sans nombre) et nouveau
d.prices, d.t, d.guild = {}, 0, {}
ns:OnGuildMessage("WFOG", "1~H~d^^" .. b36(2589) .. "." .. b36(130) .. ".5." .. b36(77) .. "," .. b36(2592) .. "." .. b36(300) .. ".5", "GUILD", "Brennos-Hurlesang"); run()
local g = d.guild
check("reçu avec nombre : prix et nombre gardés", g[2589] and g[2589].p == 130 and g[2589].n == 77)
check("reçu sans nombre (version d'avant) : prix gardé, nombre inconnu", g[2592] and g[2592].p == 300 and g[2592].n == nil)
check("ns:AHCountInfo : la lecture d'un membre, avec son heure", (function() local n, t, who, by = ns:AHCountInfo(2589); return n == 77 and math.abs(t - (now - 300)) < 2 and who == "guild" and by ~= nil end)())
check("ns:AHCountInfo : rien quand personne ne l'a compté", ns:AHCountInfo(2592) == nil and ns:AHCountInfo(999999) == nil)
-- Ta lecture plus récente l'emporte
d.prices[2589] = { p = 125, n = 12 }; d.t = now
check("ns:AHCountInfo : la lecture la plus récente des deux", (ns:AHCountInfo(2589)) == 12)

-- 2. Un arrivant reçoit tout, par tranches
d.prices, d.t, d.guild, d.reagents = {}, now, {}, {}
for i = 1, 1500 do d.prices[40000 + i] = { p = 1000 + i, n = i % 7 + 1 } end
from = #SENT + 1
ns:GuildAHAsked(0)
ns:GuildAHResend(0)
RunTimers()
local first = entries(guildH(from))
check("arrivant : une première tranche tout de suite, pas tout d'un coup", first >= 600 and first < 1500 and first % 100 == 0, first)
check("arrivant : la suite attend son tour", ns._AHResendState() ~= nil)
run()
local all = entries(guildH(from))
check("arrivant : les 1 500 prix sont arrivés (600 seulement avant)", all == 1500, all)
check("arrivant : envoi terminé", ns._AHResendState() == nil)
local stars = 0
for _, b in ipairs(guildH(from)) do if b:match("^d%^%*%^.") then stars = stars + 1 end end
local total = #guildH(from)
check("seule la première tranche est marquée « réponse »", stars > 0 and stars < total, stars .. "/" .. total)

-- 3. Tous les joueurs : par le groupe
d.prices, d.t, d.guild, d.reagents = { [2589] = { p = 120, n = 20 }, [19019] = { p = 5000000, n = 1 } }, now, {}, {}
from = #SENT + 1
ns._AHWorldHello(); run()
check("hors groupe : rien ne part", #worldSent(from) == 0)
inGroup = true
ns._AHWorldHello(); run()
local w = worldSent(from)
check("groupe rejoint : « voici ce que j'ai » (un message, canal du groupe)", #w == 1 and w[1][2]:match("^1~H~%w+~2~0$") ~= nil and w[1][3] == "PARTY", w[1] and w[1][2])
local campKey = w[1][2]:match("^1~H~(%w+)~")
-- Un autre joueur n'a rien : on lui propose nos prix
from = #SENT + 1
check("un joueur sans prix se présente : on répond", ns.AHWorldMessage("1~H~" .. campKey .. "~0~" .. b36(46655), "Autre Joueur-") == "offer")
run()
w = worldSent(from)
check("nos prix partent au groupe, avec le nombre", #w == 1 and w[1][2]:find("1~P~" .. campKey .. "~", 1, true) == 1 and w[1][2]:find(b36(2589) .. "." .. b36(120) .. ".0." .. b36(20), 1, true) ~= nil, w[1] and w[1][2])
-- Un joueur aussi à jour que nous : rien
check("un joueur aussi à jour : pas de réponse", ns.AHWorldMessage("1~H~" .. campKey .. "~50~0", "Autre Joueur-") == nil)
check("un autre royaume ou l'autre faction : ignoré", ns.AHWorldMessage("1~H~zzzz~0~" .. b36(46655), "Autre Joueur-") == nil)
-- Réception de prix d'un joueur croisé
d.prices, d.t, d.guild, d.reagents = { [2589] = { p = 120, n = 20 } }, now - 3600, { [3371] = { p = 1000, t = now - 7200, by = "Brennos" } }, {}
from = #SENT + 1
local body = table.concat({
  b36(4338) .. "." .. b36(900) .. ".2." .. b36(55),       -- inconnu chez nous : pris
  b36(2589) .. "." .. b36(5) .. ".2." .. b36(9),          -- 24 fois moins cher que notre lecture : refusé
  b36(3371) .. "." .. b36(90000) .. ".2",                 -- 90 fois le prix de la guilde : refusé
  b36(2592) .. "." .. b36(310) .. "." .. b36(20000),      -- plus de 7 jours : refusé
}, ",")
local taken = ns.AHWorldMessage("1~P~" .. campKey .. "~" .. body, "Autre Joueur-")
check("prix d'un joueur croisé : le nouveau est pris, avec son nombre", taken == 1 and d.guild[4338] and d.guild[4338].p == 900 and d.guild[4338].n == 55, taken)
check("… un prix très loin de ta lecture est refusé", d.guild[2589] == nil)
check("… un prix très loin de celui de ta guilde est refusé", d.guild[3371].p == 1000)
check("… un prix de plus de 7 jours est refusé", d.guild[2592] == nil)
check("prix utilisé partout : celui reçu", (ns:AHPriceInfo(4338)) == 900)
-- Ta lecture plus récente n'est jamais remplacée
d.t = now
check("… un prix plus vieux que ta lecture n'est pas pris", ns.AHWorldMessage("1~P~" .. campKey .. "~" .. b36(2589) .. "." .. b36(118) .. ".9", "Autre Joueur-") == 0 and d.guild[2589] == nil)
run()
h = guildH(from)
check("relais : le prix reçu en groupe est passé à la guilde", table.concat(h, ","):find(b36(4338) .. "." .. b36(900) .. ".", 1, true) ~= nil, h[1])
from = #SENT + 1
ns:ShareAHPrices(); run()
check("… une seule fois", not table.concat(guildH(from), ","):find(b36(4338) .. ".", 1, true))
-- Chuchotement et soi-même : ignorés
local before = d.guild[4338].p
FireEvent("CHAT_MSG_ADDON", "WFOP", "1~P~" .. campKey .. "~" .. b36(4338) .. "." .. b36(950) .. ".0", "WHISPER", "Inconnu-")
check("un chuchotement n'apporte aucun prix", d.guild[4338].p == before)
FireEvent("CHAT_MSG_ADDON", "WFOP", "1~P~" .. campKey .. "~" .. b36(4338) .. "." .. b36(950) .. ".0", "PARTY", "Autre Joueur-")
check("un message du groupe est pris", d.guild[4338].p == 950)
-- Réglage coupé : rien n'entre, rien ne sort
ns:SetConfort("ahShareWorld", false)
from = #SENT + 1
check("réglage coupé : rien n'est pris", ns.AHWorldMessage("1~P~" .. campKey .. "~" .. b36(4338) .. "." .. b36(990) .. ".0", "Autre Joueur-") == nil and d.guild[4338].p == 950)
check("réglage coupé : aucune réponse", ns.AHWorldMessage("1~H~" .. campKey .. "~0~" .. b36(46655), "Autre Joueur-") == nil)
run()
check("réglage coupé : rien ne part", #worldSent(from) == 0)

print(fails == 0 and "OK prix partagés" or ("ÉCHEC prix partagés : " .. fails))
os.exit(fails == 0 and 0 or 1)
