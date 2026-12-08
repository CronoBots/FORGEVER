-- Membres : le personnage joué (connecté) est en tête de la ligne du joueur, ses autres personnages en dessous
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
table.insert(GUILD_ROSTER, { "Glaras-Hurlesang", "Membre", 3, 13, "", "", "", "", false, 0, "PALADIN" })
table.insert(GUILD_ROSTER, { "Mox-Hurlesang", "Membre", 3, 60, "", "", "", "", true, 0, "WARRIOR" })
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local now = time()
local function P(name, class, lvl, main)
  return "1~P~" .. table.concat({ name, class, "Orc", lvl, "Spé", "D", "60.0", "80", main or "", "000000000",
    string.rep("0", 21), "", now, "3.9.2", "" }, "^")
end
ns:OnGuildMessage("WFOG", P("Glaras-Hurlesang", "PALADIN", 13), "GUILD", "Glaras-Hurlesang")
ns:OnGuildMessage("WFOG", P("Mox-Hurlesang", "WARRIOR", 60, "Glaras-Hurlesang"), "GUILD", "Mox-Hurlesang")
CLOCK = CLOCK + 30
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
ns:ShowHub("guild")
-- Rerolls masqués par défaut : une seule ligne, le nombre de persos dans la ligne du joueur
local hidden = ns._GuildTabList("members")
local nMox, nGl, sub = 0, 0, ""
for _, r in ipairs(hidden) do if r.title == "Mox" then nMox = nMox + 1; sub = r.sub end; if r.title == "Glaras" then nGl = nGl + 1 end end
check("rerolls masqués : Mox seul, « reroll de Glaras » sur sa ligne, sans « +1 »", nMox == 1 and nGl == 0 and sub:find("reroll de Glaras", 1, true) ~= nil and not sub:find("+1", 1, true))
check("niveau affiché même au maximum : « Niv 60 » sur la ligne de Mox", sub:find("Niv 60", 1, true) ~= nil)
ns.db.gShowAlts = true
local list = ns._GuildTabList and ns._GuildTabList("members")
if list then
  local headIdx, altIdx
  for i, r in ipairs(list) do
    if r.title == "Mox" and not r.indent then headIdx = i end
    if r.title == "Glaras" and r.indent then altIdx = i end
  end
  check("le personnage joué (Mox) en tête, le principal (Glaras) en dessous", headIdx and altIdx and altIdx == headIdx + 1)
else
  print("SKIP  (liste des membres non exposée au test)")
end
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
