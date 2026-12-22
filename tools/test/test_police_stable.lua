-- Titres de section : « au lancement de l'addon les titres changent de taille plusieurs fois » (22/12/2026). Les polices
-- sont reposées 0,2, 1 et 3 s après la première ouverture : chaque texte doit garder celle que sa page lui a donnée.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
WFO_DB = { optsV = 14, opts = {}, usageMode = "all" }
local last, changed, watch = {}, {}, false
function MockFrame:SetFont(path, size)
  if watch and last[self] and last[self] ~= path .. size then changed[#changed + 1] = tostring(self._text) .. " " .. last[self] .. " > " .. path .. size end
  last[self] = path .. size; return true
end
function MockFrame:IsVisible() return true end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
-- Les trois rappels de la première ouverture, gardés pour être lancés à la main
local late, after = {}, C_Timer.After
C_Timer.After = function(d, fn) if d == 0.2 or d == 1 or d == 3 then late[#late + 1] = fn else after(d, fn) end end
ns:ShowHub("settings")
-- (puis la première page qui montre des titres de section)
local heads = 0
for _, page in ipairs({ "g:overview", "g:me", "attunes", "upgrades", "cquests", "instances", "profs", "chars", "bags" }) do
  if heads == 0 then
    ns:ShowHub(page)
    for _, r in ipairs(WFOHubFrame.rows) do if r.head and r:IsShown() and r.head:IsShown() then heads = heads + 1 end end
  end
end
C_Timer.After = after
check("des titres de section à l'écran", heads > 0, heads)
check("les rappels de police sont prévus", #late >= 3, #late)
watch = true
for _, fn in ipairs(late) do fn() end
check("aucun texte ne change de taille après l'ouverture", #changed == 0, #changed .. " : " .. tostring(changed[1]))
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) end
