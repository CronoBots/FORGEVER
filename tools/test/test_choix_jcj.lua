-- Un seul choix (avant raid, raid, JcJ), gardé pour chaque jeu de talents : poids de stats, classements, gains, étoiles,
-- sacs et enchantements le suivent, et tout revient au retour en JcE (demandé le 22/12/2026)
dofile("tools/test/wowmock.lua")
local fails = 0
local function check(l, ok, info) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and info ~= nil) and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
local group = 1
C_SpecializationInfo = C_SpecializationInfo or {}
C_SpecializationInfo.GetActiveSpecGroup = function() return group end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
ns:SetOverride("HUNTER_BM")
local KEY = "HUNTER_BM"

-- Les unités : avec les poids repris, l'addon range les objets cités comme le site
local pairsN, agree = 0, 0
for key, groups in pairs(ns.BIS_PVP) do
  if ns.PVP_WEIGHTS[key] then
    ns:SetBisMode("pvp")
    for g, list in pairs(groups) do
      if g ~= "trinket" and g ~= "finger" then
        for i = 1, #list - 1 do
          local a = ns:ScoreItem("wfo:" .. list[i][1], { profileKey = key, intrinsic = true })
          local b = ns:ScoreItem("wfo:" .. list[i + 1][1], { profileKey = key, intrinsic = true })
          if ns.isNum(a) and ns.isNum(b) then pairsN = pairsN + 1; if a >= b - 0.05 then agree = agree + 1 end end
        end
      end
    end
  end
end
print("ordre du site retrouvé : " .. agree .. " / " .. pairsN)
check("poids JcJ : même ordre que le site (85 % au moins)", pairsN > 300 and agree / pairsN >= 0.85, agree .. "/" .. pairsN)
local n = 0
for _, k in ipairs(ns.PROFILE_ORDER) do if k ~= "GENERIC" and k ~= "PALADIN_SHOCK" and not ns.PVP_WEIGHTS[k] then n = n + 1; print("sans poids JcJ : " .. k) end end
check("poids JcJ pour toutes les spés", n == 0)

local function snap()
  local t = { w = ns:GetWeights(), top = {}, gain = {}, ench = {} }
  for _, g in ipairs(ns:SlotTop(3)) do local l = {}; for _, x in ipairs(g.items) do l[#l + 1] = x.id end; t.top[g.key] = table.concat(l, ",") end
  for _, r in ipairs(ns:BestInGame(1)) do t.gain[r.group.key] = r.list[1] and r.list[1].d.id end
  for _, s in ipairs({ 5, 7, 8, 9, 10, 15 }) do local e = ns:BestEnchant(s); t.ench[s] = e and e.effect end
  t.pct = ns:Progress().pct
  return t
end
local function diff(a, b) local c = 0; for k, v in pairs(a) do if b[k] ~= v then c = c + 1 end end return c end
ns:SetBisMode("pre"); local pve = snap()
ns:PickGearMode("pvp"); local pvp = snap()
check("JcJ : l'Endurance compte", (pve.w.STA or 0) == 0 and pvp.w.STA == 0.8)
check("JcJ : les classements changent", diff(pve.top, pvp.top) >= 8, diff(pve.top, pvp.top))
check("JcJ : les gains changent", diff(pve.gain, pvp.gain) >= 5, diff(pve.gain, pvp.gain))
check("JcJ : Vitesse aux bottes, l'Agilité reste ailleurs pour un chasseur", diff(pve.ench, pvp.ench) >= 1 and pvp.ench[8] == 8737, diff(pve.ench, pvp.ench))
check("fiche de guilde et historique : toujours mesurés en JcE", (function()
  ns:RecordProgress(); local h = ns.db.history[ns.charKey]; local before = h[#h].pct
  ns:SetBisMode("pre"); ns:RecordProgress(); local jce = h[#h].pct
  ns:SetBisMode("pvp"); ns:RecordProgress(); return before ~= nil and h[#h].pct == jce end)())
ns:PickGearMode("pre"); local back = snap()
check("retour en JcE : tout revient", back.w == pve.w and diff(pve.top, back.top) == 0 and diff(pve.gain, back.gain) == 0 and diff(pve.ench, back.ench) == 0 and back.pct == pve.pct)

-- Avant raid : rien du butin de raid parmi les gains ; raid : il y entre
local function raidIn() for _, r in ipairs(ns:BestInGame(5)) do for _, x in ipairs(r.list) do
  local z = tonumber((x.d.src or ""):match("^d:(%-?%d+):")); if z and ns.INSTANCES[z] == 2 then return true end end end return false end
check("avant raid : aucun butin de raid conseillé", not raidIn())
ns:PickGearMode("raid"); check("raid : le butin de raid est conseillé", raidIn()); ns:PickGearMode("pre")

-- Double spécialisation : chaque jeu de talents garde son choix
ns:PickGearMode("pvp"); group = 2; ns:InvalidateCaches("profil")
check("second jeu de talents : son propre choix", ns:BisMode() == "pre")
group = 1; ns:InvalidateCaches("profil")
check("retour au premier : JcJ retrouvé", ns:BisMode() == "pvp")

-- Tes propres poids : un jeu pour le JcJ, un autre pour le JcE
ns:SetWeights(KEY, { AGI = 9 }); check("poids à toi en JcJ", ns:GetWeights(KEY).AGI == 9)
ns:SetBisMode("pre"); check("les poids JcE ne bougent pas", ns:GetWeights(KEY).AGI ~= 9)
ns:SetBisMode("pvp"); ns:ResetWeights(KEY); check("poids JcJ rétablis", ns:GetWeights(KEY) == ns.PVP_WEIGHTS[KEY]); ns:SetBisMode("pre")

-- Le choix se voit : page Équipement et menu de la spé ; la fiche du personnage est redessinée
ns:ShowHub("gear")
local sheet, real = 0, ns.UpdateCharacterSheet
ns.UpdateCharacterSheet = function(...) sheet = sheet + 1; return real(...) end
ns:OpenSpecMenu(WFOHubFrame)
local rows = {}
for _, r in ipairs(ns._specMenu.rows) do if r:IsShown() then rows[#rows + 1] = r end end
local last = rows[#rows]
check("menu de la spé : JcJ en dernier", last and tostring(last.label._text):find("JcJ") or tostring(last and last.label._text):find("PvP"), last and last.label._text)
last._scripts.OnClick(last)
check("menu de la spé : un clic passe en JcJ", ns:BisMode() == "pvp")
check("étoiles de la fiche du personnage refaites", sheet > 0)
local seg = WFOHubFrame.toolButtons[2]
check("page Équipement : le choix est dans la barre", seg and seg:IsShown())
ns:ShowHub("home"); ns:ShowHub("upgrades"); ns:ShowHub("gear")

-- Prêtre Sacré : l'Endurance passe devant l'Intelligence au torse et aux jambes
PLAYER = { class = "PRIEST", level = 60, faction = "Horde", name = "Soin" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
ns:SetOverride("PRIEST_HOLY")
ns:SetBisMode("pre"); local c1, l1 = ns:BestEnchant(5), ns:BestEnchant(7)
ns:SetBisMode("pvp"); local c2, l2 = ns:BestEnchant(5), ns:BestEnchant(7)
check("prêtre : Intelligence en JcE, Endurance en JcJ", c1.stats.INT and not c1.stats.STA and c2.stats.STA and not c2.stats.INT and l1 ~= l2)
if fails > 0 then error(fails .. " échec(s)") end
print("OK choix JcE / JcJ")
