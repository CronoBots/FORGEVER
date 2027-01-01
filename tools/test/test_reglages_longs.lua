-- Réglages : une longue description s'affiche en entier sur une ligne plus haute, une courte garde la hauteur normale
-- (18/12/2026, mesuré avec le rendu virtuel : vraies largeurs de la police de la fenêtre)
dofile("tools/rendu/moteur.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
WFO_DB = { optsV = 10, usageMode = "all" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
-- (chacune amenée à l'écran : elles ne tiennent plus ensemble dans la page, toutes les aides du sujet y sont)
local function at(key)
  ns:ShowSettings(key); RunTimers()
  for _, r in ipairs(WFOHubFrame.settingsView.rows) do
    local x = rawget(r, "x")
    if type(x) == "table" and x.key == key and r:IsShown() then
      local h, d = r:GetHeight(), r.desc:GetStringHeight()
      return { GetHeight = function() return h end, desc = { GetStringHeight = function() return d end } }
    end
  end
end
local long, short = at("farm"), at("quickLoot")
check("ligne du compteur de farm trouvée", long ~= nil)
check("ligne du butin d'un clic trouvée", short ~= nil)
if long and short then
  check("longue description : ligne plus haute", long:GetHeight() > short:GetHeight(), long:GetHeight() .. " / " .. short:GetHeight())
  check("courte description : hauteur normale", short:GetHeight() == 48, short:GetHeight())
  check("longue description sur plusieurs lignes", long.desc:GetStringHeight() > 14, long.desc:GetStringHeight())
end
if fails > 0 then error(fails .. " échec(s)") end
print("OK réglages longs")
