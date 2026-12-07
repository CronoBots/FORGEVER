-- Demande des fiches (« Q ») : chaque arrivée reçoit une réponse, plusieurs arrivées rapprochées n'en déclenchent qu'une
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
local pending = {}
C_Timer.After = function(d, fn) pending[#pending + 1] = { t = CLOCK + d, fn = fn } end
-- Exécute les minuteries échues (bornées : certaines se reprogramment elles-mêmes)
local function run(upTo)
  for _ = 1, 500 do
    local hit
    for i, p in ipairs(pending) do if p.t <= upTo then hit = i; break end end
    if not hit then return end
    local p = table.remove(pending, hit); p.fn()
  end
end
table.insert(GUILD_ROSTER, { "Arrivant-Hurlesang", "Membre", 3, 60, "", "", "", "", true, 0, "ROGUE" })
table.insert(GUILD_ROSTER, { "Second-Hurlesang", "Membre", 3, 60, "", "", "", "", true, 0, "MAGE" })
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); run(CLOCK + 60)
local n = 0
local orig = ns.GuildBroadcastMe
ns.GuildBroadcastMe = function(...) n = n + 1 end
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
CLOCK = CLOCK + 100
ns:OnGuildMessage("WFOG", "1~Q~", "GUILD", "Arrivant-Hurlesang"); run(CLOCK)
check("première arrivée : réponse tout de suite", n == 1)
CLOCK = CLOCK + 5
ns:OnGuildMessage("WFOG", "1~Q~", "GUILD", "Second-Hurlesang"); run(CLOCK)
ns:OnGuildMessage("WFOG", "1~Q~", "GUILD", "Second-Hurlesang"); run(CLOCK)
check("deuxième arrivée 5 s après : réponse attendue, pas encore envoyée", n == 1)
CLOCK = CLOCK + 30; run(CLOCK)
check("deuxième arrivée : une seule réponse groupée, 30 s après la première", n == 2)
ns.GuildBroadcastMe = orig
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
