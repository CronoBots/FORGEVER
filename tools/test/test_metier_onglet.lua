-- Fenêtre de métier du jeu : onglet « Recettes à apprendre » (12/12/2026, ce que What's Training y ajoutait)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
function GetProfessions() return 1, 2 end
function GetProfessionInfo(i) if i == 1 then return "Travail du cuir", "x", 300, 300, 0, 0, 165 else return "Dépeçage", "y", 300, 300, 0, 0, 393 end end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
for _, k in ipairs({ "profLearnTab" }) do ns:SetConfort(k, true) end; RunTimers() -- (nouveautés, coupées au départ)
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

-- La fenêtre du jeu se charge à sa première ouverture : un onglet sur deux affiché
ProfessionsFrame = MockFrame.new("ProfessionsFrame")
ProfessionsFrame.ProfessionsOverviewTab = MockFrame.new()
local t1, t2 = MockFrame.new(), MockFrame.new()
t1._shown = true
ProfessionsFrame.rightProfessionTabs = { t1, t2 }
local anchor
FireEvent("ADDON_LOADED", "Blizzard_Professions"); RunTimers()
local tab = ns._ConfortLearnTab
check("onglet posé sur la fenêtre de métier", tab and tab:GetParent() == ProfessionsFrame and tab:IsShown())
rawset(tab, "SetPoint", function(_, p, rel, rp) anchor = { p, rel, rp } end)
ProfessionsFrame:Show(); RunTimers()
check("sous le dernier onglet affiché du jeu", anchor and anchor[2] == t1 and anchor[3] == "BOTTOMLEFT", anchor and tostring(anchor[2]))
t2._shown = true
ProfessionsFrame:Hide(); ProfessionsFrame:Show(); RunTimers()
check("un métier de plus : il descend d'un cran", anchor and anchor[2] == t2)

-- Le métier affiché, par son numéro ou par son nom
C_TradeSkillUI = C_TradeSkillUI or {}
C_TradeSkillUI.GetBaseProfessionInfo = function() return { professionID = 999, professionName = "Dépeçage" } end
check("métier affiché reconnu par son nom", ns._ProfShownLine() == 393, ns._ProfShownLine())
C_TradeSkillUI.GetBaseProfessionInfo = function() return { professionID = 165, professionName = "?" } end
check("métier affiché reconnu par son numéro", ns._ProfShownLine() == 165, ns._ProfShownLine())

-- Clic : la page « Recettes à apprendre » sur ce métier
C_TradeSkillUI.GetBaseProfessionInfo = function() return { professionID = 393, professionName = "Dépeçage" } end
tab._scripts.OnClick(tab)
local h = WFOHubFrame
check("clic : recettes à apprendre du métier affiché", h and h:IsShown() and h.page == "profs" and h.profTab == "learn" and h.profSel == 393,
  h and (tostring(h.page) .. " " .. tostring(h.profTab) .. " " .. tostring(h.profSel)))

-- Option coupée : l'onglet disparaît
ns:SetConfort("profLearnTab", false); RunTimers()
check("option coupée : plus d'onglet", not tab:IsShown())
ns:SetConfort("profLearnTab", true); RunTimers()
check("option rallumée : l'onglet revient", tab:IsShown())
-- Place et image au choix (comme What's Training) : au-dessus du premier onglet, en bas ; image « atelier »
ns:SetConfort("profLearnTabPos", "top"); RunTimers()
check("place « au-dessus » : sur le premier onglet du jeu", anchor and anchor[1] == "BOTTOMLEFT" and anchor[2] == t1 and anchor[3] == "TOPLEFT", anchor and anchor[1])
ns:SetConfort("profLearnTabPos", "bottom"); RunTimers()
check("place « en bas » : bas de la fenêtre", anchor and anchor[1] == "BOTTOMLEFT" and anchor[2] == ProfessionsFrame and anchor[3] == "BOTTOMRIGHT")
local tex
rawset(tab.icon, "SetTexture", function(_, t) tex = t end)
ns:SetConfort("profLearnTabIcon", "workshop"); RunTimers()
check("image « atelier »", tostring(tex):find("Workshop", 1, true) ~= nil, tostring(tex))
print(fails == 0 and "ONGLET MÉTIER OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
