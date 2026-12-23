-- Barre d'ensembles (23/12/2026) : raid, JcJ… un clic met tout ; « + » enregistre ; éteinte au départ
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (v ~= nil and ("  · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
local saved = {}
C_EquipmentSet = { GetEquipmentSetID = function(n) return saved[n] end, CreateEquipmentSet = function(n) saved[#saved + 1] = n; saved[n] = #saved end, SaveEquipmentSet = function() end, GetEquipmentSetIDs = function() return {} end, GetItemIDs = function() return {} end }
check("éteinte au départ, parmi les nouveautés", ns:ConfortOn("setBar") == false and FORGEVEREnsembles == nil)
ns:SetConfort("setBar", true); RunTimers()
local bar = FORGEVEREnsembles
local function shown() local t = {}; for _, b in ipairs(bar.b) do if b:IsShown() then t[#t + 1] = b end end return t end
check("aucun ensemble : juste le « + »", bar:IsShown() and #shown() == 1 and shown()[1].x.key == nil, #shown())
local asked; local realAsk = ns.Ask; ns.Ask = function(x) asked = x end
shown()[1]._scripts.OnClick(shown()[1], "LeftButton"); asked.onAccept("Raid"); asked.onAccept("JcJ"); ns.Ask = realAsk; RunTimers()
local t = shown()
check("deux ensembles et le « + »", #t == 3 and t[1].x.name == "JcJ" and t[2].x.name == "Raid", #t)
check("portés en ce moment : cochés", t[1].worn:IsShown() and t[2].worn:IsShown())
check("dans le jeu aussi : un ensemble chacun", #saved == 2 and saved[1] == "WFO Raid" and saved[2] == "WFO JcJ", table.concat(saved, ", "))
local worn; ns.WearGearSet = function(_, k) worn = k end
t[2]._scripts.OnClick(t[2], "LeftButton"); check("clic : met l'ensemble Raid", worn == "n:Raid", worn)
SlashCmdList.WFOPTIMIZER("ensemble jcj"); check("macro « /wfo ensemble jcj »", worn == "n:JcJ", worn)
worn = nil; t[2]._scripts.OnClick(t[2], "RightButton"); check("clic droit : le menu, rien n'est mis", worn == nil and WFOChoiceMenu and WFOChoiceMenu:IsShown())
ns:ForgetGearSet("n:Raid"); RunTimers(); check("oublié : la case s'en va", #shown() == 2, #shown())
ns:SetConfort("setBar", false); check("option coupée : plus de barre", not bar:IsShown())
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
