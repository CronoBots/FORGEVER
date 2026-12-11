-- Rien d'automatique dans la discussion (demande du 11/12/2026 : « Il ne faut pas spam le chat avec l'addon »). Ce que
-- l'addon dit de lui-même s'affiche un instant à l'écran (ns.Notice) ; ns.Print ne sert qu'à répondre à une commande /wfo.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local made, real = {}, CreateFrame -- tous les cadres créés
function CreateFrame(...) local f = real(...); made[#made + 1] = f return f end
ns = LoadAddon("FORGEVER")
CHAT = {}
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD", true, false)
for _ = 1, 30 do if #TIMERS == 0 then break end RunTimers() end
check("connexion : rien dans la discussion (" .. #CHAT .. ")", #CHAT == 0)

-- Où l'addon a encore le droit d'écrire dans la discussion
local ALLOWED = {
  ["Main.lua"] = true,            -- réponses aux commandes /wfo
  ["CharacterStudio.lua"] = true, -- /wfo atelier
  ["Guide.lua"] = true,           -- /wfo zone
  ["DungeonWindow.lua"] = true,   -- /wfo donjon
  ["Guild.lua"] = true, ["GuildTasks.lua"] = true, -- exemple d'une commande mal tapée
  ["Modules.lua"] = true,         -- une seule fois : les anciens dossiers à supprimer
  ["Core.lua"] = true,            -- la fonction elle-même
}
local MAX = { ["DungeonWindow.lua"] = 1, ["Guild.lua"] = 1, ["GuildTasks.lua"] = 1, ["Modules.lua"] = 1, ["Core.lua"] = 2 }
for f in io.lines("FORGEVER/FORGEVER.toc") do
  f = f:gsub("\r", ""):match("^([%w_]+%.lua)$")
  if f then
    local n, line = 0, 0
    for l in io.lines("FORGEVER/" .. f) do
      line = line + 1
      if not l:find("^%s*%-%-") and (l:find("ns.Print(", 1, true) or l:find("DEFAULT_CHAT_FRAME:AddMessage", 1, true)) then
        n = n + 1
        if not ALLOWED[f] then check(f .. ":" .. line .. " écrit dans la discussion", false) end
      end
    end
    if MAX[f] and n > MAX[f] then check(f .. " : " .. n .. " messages dans la discussion (" .. MAX[f] .. " au plus)", false) end
  end
end
check("aucun autre fichier n'écrit dans la discussion", fails == 0)

-- Message à l'écran : le même n'est pas répété, trois au plus
for _ = 1, 5 do ns.Notice("Bonjour") end
check("messages gardés à l'écran, pas dans la discussion", #CHAT == 0 and SCREEN[#SCREEN] == "Bonjour")
-- Cinq mots au même instant (cinq temps de recharge prêts à la connexion) : trois à la fois, et aucun n'est perdu
do
  local clock, realTime = 1000, GetTime
  GetTime = function() return clock end
  for i = 1, 5 do ns.Notice("Recharge " .. i) end
  local seen, most = {}, 0
  for _ = 1, 400 do
    clock = clock + 0.1
    local n = 0
    for _, f in ipairs(made) do
      local said = rawget(f, "said")
      if said and f._shown then n = n + 1; seen[said] = (seen[said] or 0) + 0.1 end
      if not said and f._shown and f._scripts.OnUpdate then f._scripts.OnUpdate(f, 0.1) end
    end
    most = math.max(most, n)
  end
  local ok = true
  for i = 1, 5 do ok = ok and (seen["Recharge " .. i] or 0) >= 2.5 end
  check("cinq mots d'un coup : tous lus, trois à la fois au plus (" .. most .. ")", ok and most == 3)
  local left = 0
  for _, f in ipairs(made) do if rawget(f, "said") and f._shown then left = left + 1 end end
  check("puis l'écran est vide", left == 0)
  GetTime = realTime
end
print(fails == 0 and "=== DISCUSSION TRANQUILLE ===" or ("=== " .. fails .. " ÉCHECS ==="))
if fails > 0 then os.exit(1) end
