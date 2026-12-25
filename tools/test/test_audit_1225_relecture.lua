-- Relecture finale du 25/12/2026 : défauts que les corrections de l'audit avaient elles-mêmes introduits
local fails = 0
local function check(n, ok, i) print((ok and "OK     " or "ÉCHEC  ") .. n .. ((not ok and i) and " · " .. tostring(i) or "")); if not ok then fails = fails + 1 end end
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
table.insert(GUILD_ROSTER, { "Garrosh-Hurlesang", "Officier", 1, 60, "", "", "Forgeron", "", true, 0, "WARRIOR" })
table.insert(GUILD_ROSTER, { "Orizine-Hurlesang", "Membre", 3, 60, "", "", "Note", "", true, 0, "MAGE" })
local CLOCK = 1000
function GetTime() return CLOCK end
local T0=os.time(); local skew=0; local rt=os.time; os.time=function(x) if x then return rt(x) end return T0+skew end; time=os.time
GetServerTime=function() return T0+skew end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN")
local function tick(n) for _=1,n do CLOCK=CLOCK+1; skew=skew+1; RunTimers() end end
tick(200)
local d=ns:GuildDB()
local function from(who, kind, p) ns:OnGuildMessage("WFOG", "1~" .. kind .. "~" .. p, "GUILD", who) end
if ns.GuildReserveMessage then
 local date_=T0+skew+10
 local e={id="ab001",raid="MC",date=date_,by="Garrosh-Hurlesang",t=T0,sr=1,signups={}}
 d.events.ab001=e
 tick(300)
 -- Orizine se connecte 5 min en retard, son addon renvoie sa reservation faite la veille
 from("Orizine-Hurlesang","B","ab001^18814^"..(T0-86400))
 check("réservation d'un raideur en retard, jamais reçue : prise", e.res and e.res["Orizine-Hurlesang"] and e.res["Orizine-Hurlesang"].l == "18814")
 from("Orizine-Hurlesang","B","ab001^18815^"..(T0-86000))
 check("déjà connue : ne change plus après la fermeture", e.res["Orizine-Hurlesang"].l == "18814", e.res["Orizine-Hurlesang"].l)
end
-- Partage coupé puis rallumé pendant que les envois attendent
local g=ns.GuildKey()
local alt="Orizine-Hurlesang"
local me=ns.GuildMe(); local mine=ns:MyChars()[me]
local c={} for k,v in pairs(mine) do c[k]=v end; c.t=T0-5000; c.class="MAGE"; ns:MyChars()[alt]=c
ns.opts.recordShare=true
ns:GuildBroadcastMe(1,true); tick(120)
SENT={}
local real=C_ChatInfo.SendAddonMessage
C_ChatInfo.SendAddonMessage=function() return 11 end  -- chat verrouille (boss)
ns:GuildBroadcastMe(1,true); tick(5)
ns.opts.recordShare=false; ns:GuildRecordShareChanged(); tick(5)
ns.opts.recordShare=true; ns:GuildRecordShareChanged(); tick(5)
C_ChatInfo.SendAddonMessage=real
tick(300)
do
  local u, p
  for i, m in ipairs(SENT) do if m[2]:find("~U~") then u = i elseif m[2]:find("~P~", 1, true) then p = i end end
  check("fiche partagée de nouveau : envoyée après le retrait", u and p and p > u, tostring(u) .. " " .. tostring(p))
end
do
  local C = ns.db.crafts or {}; ns.db.crafts = C
  C[12360] = { n = "Barre d'arcanite", p = "Alchimie", m = 1, r = { [12359] = 1, [12363] = 1 }, by = { [ns.charKey or "x"] = true } }
  local a = ns:AHData(); a.t = time(); a.prices[12359] = { p = 5000, n = 9 }; a.prices[12363] = { p = 200000, n = 9 }; a.prices[12360] = nil
  ns:InvalidateCaches("ah")
  local c = ns:ItemCost(12360)
  check("composant à temps de recharge sans prix d'achat : coût de fabrication gardé", c.unit == 205000 and c.src == "craft", c.unit)
end
if fails > 0 then error(fails .. " échec(s)") end
