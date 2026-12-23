-- Menu « Ensembles ▾ » : une colonne, jamais hors de l'écran (23/12/2026)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (v ~= nil and ("  · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
ns:ShowHub("gear"); RunTimers()
local sets, first = ns:GearSets(), nil
ns.GearSets = function() local t = {}; for i, x in ipairs(sets) do t[i] = { key = x.key, name = x.name, set = i == 1 and { s = {} } or nil } end return t end
first = sets[1].key
local b = CreateFrame("Button", nil, UIParent); b:SetSize(130, 26)
b.GetLeft = function() return 100 end; b.GetEffectiveScale = function() return 1 end
UIParent.GetWidth = function() return 1600 end; UIParent.GetEffectiveScale = function() return 1 end
local point
ns._GearSetMenu(b)
local m = WFOChoiceMenu
local function items() local t = {}; for _, i in ipairs(m.items) do if i:IsShown() then t[#t + 1] = i end end return t end
local function find(txt) for _, i in ipairs(items()) do if tostring(i.t:GetText()):find(txt, 1, true) then return i end end end
local col = 0; for _, i in ipairs(items()) do col = math.max(col, i.col) end
check("une seule colonne", col == 1, col)
check("court", #items() <= 14, #items() .. " lignes")
check("mettre, garder, comparer, oublier", find("Mettre l'équipement de") and find("Enregistrer ce que je porte") and find("Comparer dans l'infobulle") and find("Oublier un ensemble") and true)
find("Oublier un ensemble")._scripts.OnClick(find("Oublier un ensemble"))
check("oublier : seulement les ensembles gardés, et le retour", m:IsShown() and #items() == 3 and find("Retour") ~= nil, #items())
find("Retour")._scripts.OnClick(find("Retour"))
check("retour au premier menu", find("Mettre l'équipement de") ~= nil and m:IsShown())
local forgot; ns.ForgetGearSet = function(_, k) forgot = k end
find("Oublier un ensemble")._scripts.OnClick(find("Oublier un ensemble")); items()[2]._scripts.OnClick(items()[2])
check("oublié", forgot == first and not m:IsShown(), forgot)
-- Bord droit de l'écran
m.SetPoint = function(_, p) point = p end
ns._GearSetMenu(b); check("à gauche : part de la gauche du bouton", point == "TOPLEFT", point); m:Hide()
b.GetLeft = function() return 1500 end
ns._GearSetMenu(b); check("au bord droit : aligné sur la droite du bouton", point == "TOPRIGHT", point)
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
