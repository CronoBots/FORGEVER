-- Réglages : une longue description s'affiche en entier sur une ligne plus haute, une courte garde la hauteur normale
-- (18/12/2026, mesuré avec le rendu virtuel : vraies largeurs de la police de la fenêtre)
dofile("tools/rendu/moteur.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
WFO_DB = { optsV = 10, usageMode = "all" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
ns:ShowSettings("butin"); RunTimers()
local v = WFOHubFrame.settingsView
local long, short
for _, r in ipairs(v.rows) do
  local x = rawget(r, "x")
  if type(x) == "table" and x.key == "farm" then long = r end
  if type(x) == "table" and x.key == "quickLoot" then short = r end
end
check("ligne du compteur de farm trouvée", long ~= nil)
check("ligne du butin d'un clic trouvée", short ~= nil)
if long and short then
  check("longue description : ligne plus haute", long:GetHeight() > short:GetHeight(), long:GetHeight() .. " / " .. short:GetHeight())
  check("courte description : hauteur normale", short:GetHeight() == 48, short:GetHeight())
  check("longue description sur plusieurs lignes", long.desc:GetStringHeight() > 14, long.desc:GetStringHeight())
end
if fails > 0 then error(fails .. " échec(s)") end
print("OK réglages longs")
