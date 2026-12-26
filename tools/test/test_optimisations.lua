-- Allègements du 18/12/2026 : ce qui tournait pendant le jeu sans servir. Recharges d'artisanat relues à chaque temps
-- de recharge global (toutes les 2 s en combat) ; sacs relus à chaque munition tirée ; butin surveillé sans alerte ni
-- équipement automatique ; marques des sacs parcourues toutes coupées ; lignes des infobulles refaites à chaque objet
-- ramassé ; effets et sorts de tout le raid reçus par les aides qui n'écoutent que les tiens.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local combat = false
InCombatLockdown = function() return combat end
local function listens(e)
  for f in pairs(EVENT_FRAMES) do if f._events[e] then return true end end
  return false
end

-- 1) Recharges d'artisanat ------------------------------------------------------------------------------------------
check("recharges : plus d'écoute du temps de recharge global", not listens("SPELL_UPDATE_COOLDOWN"))
local reads, real = 0, ns.ReadCooldowns
ns.ReadCooldowns = function(...) reads = reads + 1; return real(...) end
combat = true
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 11479); RunTimers()
check("recharges : rien relu pendant le combat", reads == 0, reads)
combat = false
FireEvent("PLAYER_REGEN_ENABLED"); RunTimers()
check("recharges : relues une fois à la fin du combat", reads == 1, reads)
FireEvent("PLAYER_REGEN_ENABLED"); RunTimers()
check("recharges : fin de combat sans sort lancé, rien à relire", reads == 1, reads)
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 11479); RunTimers()
check("recharges : relues après un sort lancé hors combat", reads == 2, reads)
ns.ReadCooldowns = real

-- 2) Butin surveillé seulement s'il sert ----------------------------------------------------------------------------
local slots = 0
local get = C_Container.GetContainerItemInfo
C_Container.GetContainerItemInfo = function(...) slots = slots + 1; return get(...) end
ns.opts.lootAlert, ns.opts.autoEquip = false, false
ns.db.wish = {}
ns:CheckNewLoot()
check("butin : alerte, équipement automatique et souhaits coupés → sacs non lus", slots == 0, slots)
ns.opts.lootAlert = true
ns:CheckNewLoot()
check("butin : alerte allumée → sacs lus", slots > 0, slots)
slots = 0; combat = true
ns:CheckNewLoot()
check("butin : rien lu pendant le combat", slots == 0, slots)
combat = false
-- Une pièce ramassée en combat : annoncée à la fin du combat
local before = #SCREEN
BAGS[0][9] = LINK(19120)
combat = true; FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
combat = false; FireEvent("PLAYER_REGEN_ENABLED"); RunTimers()
check("butin : relu à la fin du combat (relevé à jour)", slots > 0, slots)
ns.opts.lootAlert = false

-- 3) Inventaire des sacs : une seule lecture après le combat --------------------------------------------------------
local scans, scan = 0, ns.ScanInventory
ns.ScanInventory = function(...) scans = scans + 1; return scan(...) end
combat = true
for _ = 1, 5 do FireEvent("BAG_UPDATE_DELAYED"); RunTimers() end
check("sacs : pas de relevé pendant le combat", scans == 0, scans)
combat = false
FireEvent("PLAYER_REGEN_ENABLED"); RunTimers()
check("sacs : un seul relevé à la fin du combat", scans == 1, scans)
ns.ScanInventory = scan

-- 4) Infobulles : lignes gardées quand seuls les sacs changent ------------------------------------------------------
ns.opts.tooltip = true
-- (noms des objets chargés par le jeu : une ligne qui attend un nom n'est jamais gardée)
C_Item = C_Item or {}
C_Item.GetItemInfo = function(id) return "Objet " .. id, LINK(id) end
local builds = 0
local link = LINK(13963)
local function tip()
  local t = { out = {} }
  function t:GetTooltipData() return {} end
  function t:AddLine(l) self.out[#self.out + 1] = l end
  function t:AddDoubleLine(a, b) self.out[#self.out + 1] = a .. b end
  function t:GetName() return "WFOOptTip" end
  t.GetItem = function() return "x", link end
  ns._OnTooltipItem(t)
  return table.concat(t.out, "\n")
end
local cmp = ns.CompareToEquipped
ns.CompareToEquipped = function(...) builds = builds + 1; return cmp(...) end
local a = tip()
local n1 = builds
ns:InvalidateCaches("bags")
local b = tip()
check("infobulle : même texte après un changement des sacs", a == b and a ~= "")
check("infobulle : pas recalculée après un changement des sacs", builds == n1, builds - n1)
ns:InvalidateCaches("equip")
tip()
check("infobulle : recalculée quand l'équipement change", builds > n1)
ns.CompareToEquipped = cmp

-- 5) Effets et sorts : écoutés pour toi seul ------------------------------------------------------------------------
ns:SetConfort("thanksBuff", true)
local unitOnly = false
for f in pairs(EVENT_FRAMES) do
  if f._events.UNIT_AURA and f ~= ns._ConfortFrame then
    local u = rawget(f, "_units"); if u and u.UNIT_AURA and u.UNIT_AURA[1] == "player" then unitOnly = true end
  end
end
check("aides : UNIT_AURA écouté pour « player » seulement", unitOnly)
check("aides : UNIT_AURA pas sur le cadre de tous les événements", not ns._ConfortFrame._events.UNIT_AURA)

-- 6) /wfo verif : mémoire de FORGEVER et de chaque module chargé --------------------------------------------------
local MEM = { FORGEVER = 18500, FORGEVER_Guilde = 410, FORGEVER_Quetes = 1900, FORGEVER_JcJ = 210 }
local updated = false
UpdateAddOnMemoryUsage = function() updated = true end
GetAddOnMemoryUsage = function(n) return MEM[n] or 0 end
local rep = ns.MemoryReport()
local byLabel = {}
for _, x in ipairs(rep or {}) do byLabel[x[1]] = x[2] end
check("mémoire : recomptée à la demande", updated)
check("mémoire : FORGEVER, Guilde, Quêtes, JcJ et le total", byLabel.FORGEVER == 18500 and byLabel.Guilde == 410 and byLabel["Quêtes et réputations"] == 1900
  and byLabel.JcJ == 210 and byLabel.Total == 18500 + 410 + 1900 + 210 and rep[#rep][1] == "Total")
check("mémoire : un module sans mémoire n'a pas de ligne", byLabel["Hauts faits"] == nil)
local printed = {}
local print0 = ns.Print
ns.Print = function(m) printed[#printed + 1] = tostring(m) end
SlashCmdList.WFOPTIMIZER("verif")
ns.Print = print0
local line
for _, m in ipairs(printed) do if m:find("Mémoire", 1, true) then line = m end end
check("/wfo verif : ligne de mémoire en Mo et Ko", line and line:find("FORGEVER 18.1 Mo", 1, true) and line:find("Guilde 410 Ko", 1, true) and line:find("Total 20.5 Mo", 1, true), line)

print(fails == 0 and "OK allègements" or ("ÉCHEC " .. fails))
if fails > 0 then os.exit(1) end
