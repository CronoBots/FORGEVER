-- Une potion met les recettes d'alchimie (flacons, élixirs) en recharge quelques minutes : ce n'est pas une recharge
-- de métier, rien n'est noté ni annoncé. Une vraie recharge (un jour) l'est. Les recettes notées par erreur par les
-- versions précédentes sont oubliées une fois.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

IsPlayerSpell = function() return false end
C_Spell = C_Spell or {}
C_Spell.GetSpellCooldown = function() return { startTime = 0, duration = 0 } end
C_Item = C_Item or {}; C_Item.GetItemCount = function() return 0 end
local REM = { [17635] = 120, [17636] = 95, [99999] = 86400 } -- flacons après une potion ; recette propre à Forever
ns.RecipeIDs = function() return { 17635, 17636, 99999 } end
C_TradeSkillUI = { GetRecipeCooldown = function(id) return REM[id] or 0, false, 0, 0 end,
  GetRecipeInfo = function(id) return { name = "Recette " .. id } end }

ns.db.cds = { [ns.charKey] = { s17634 = { e = time() - 5, n = "Flacon de pétrification" } }, ["Autre Perso-X"] = { s17638 = { e = time() + 60 }, salt = { e = 1 } } }
ns.db.cdPotionFix = nil
local told = {}
local realNotice = ns.Notice
ns.Notice = function(t) told[#told + 1] = t end
ns:ReadCooldowns()
local s = ns.db.cds[ns.charKey]
check("ancienne recette notée par erreur : oubliée", s.s17634 == nil and ns.db.cds["Autre Perso-X"].s17638 == nil)
check("autres recharges des autres personnages : gardées", ns.db.cds["Autre Perso-X"].salt ~= nil)
check("flacons en recharge 2 min après une potion : pas notés", s.s17635 == nil and s.s17636 == nil)
check("vraie recharge d'un jour : notée", s.s99999 and s.s99999.e > time() + 80000)
ns:CheckCooldownsReady()
check("aucune annonce « prêt »", #told == 0)

-- Arcanite connue : une potion la met aussi 2 min en recharge → rien ; sa vraie recharge (23 h) → notée
IsPlayerSpell = function(id) return id == 17187 end
ns.db.gchars = ns.db.gchars or {}
local cd = 120
C_Spell.GetSpellCooldown = function() return { startTime = GetTime(), duration = cd } end
ns:ReadCooldowns()
check("arcanite 2 min après une potion : pas notée", not (s.tr and (s.tr.e or 0) > time()))
cd = 23 * 3600
ns:ReadCooldowns()
check("arcanite 23 h : notée", s.tr and s.tr.e > time() + 80000)
ns:CheckCooldownsReady()
check("toujours aucune annonce", #told == 0)
ns.Notice = realNotice

-- Durabilité : une arme usée retirée puis remise (canne à pêche) ne relance pas l'alerte
local alerts = 0
UIErrorsFrame = { AddMessage = function() alerts = alerts + 1 end }
local worn = { [16] = { 5, 100, "|Hitem:1|h[Épée]|h" }, [1] = { 50, 50, "|Hitem:2|h[Casque]|h" } }
GetInventoryItemDurability = function(slot) local w = worn[slot]; if w then return w[1], w[2] end end
GetInventoryItemLink = function(_, slot) return worn[slot] and worn[slot][3] end
ns:SetConfort("durability", true)
local fire = function() FireEvent("UPDATE_INVENTORY_DURABILITY") end
fire()
local first = alerts
local sword = worn[16]; worn[16] = { 40, 40, "|Hitem:3|h[Canne]|h" }; fire()
worn[16] = sword; fire()
check("alerte de durabilité : une fois, pas à chaque échange d'arme (" .. first .. " puis " .. alerts .. ")", first == 1 and alerts == 1)

print(fails == 0 and "TOUT VA BIEN" or (fails .. " ÉCHEC(S)"))
if fails > 0 then os.exit(1) end
