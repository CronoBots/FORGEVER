-- Arcanum conseillé sur le casque ou les jambes (25/12/2026, « la démarche n'est pas bien expliquée, je voudrais savoir
-- quoi prendre, quel ingrédient et où ») : ce que demande la quête du libram, ligne par ligne, avec comment l'avoir.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
ns:ShowHub("home")
local hub = WFOHubFrame

-- Voracité : libram, diamant noir, 4 tubercules, 4 cristaux, 30 po (quête 4484, Wowhead Forever)
local q = ns:EnchantQuest({ item = 11645 })
local got = {}
for _, m in ipairs(q.mats) do got[m.id] = m end
check("voracité : libram, diamant noir, 4 tubercules de navetille, 4 cristaux de concentration", #q.mats == 4 and got[11737].n == 1 and got[11754].n == 1 and got[11951].n == 4 and got[11563].n == 4)
check("30 po pour la quête", q.gold == 300000)
check("lié quand ramassé : tubercules et cristaux, pas le libram ni le diamant", got[11951].bound and got[11563].bound and not got[11737].bound and not got[11754].bound)
check("où : Gangrebois pour les tubercules, Un'Goro pour les cristaux", got[11951].how:find("Gangrebois", 1, true) and got[11563].how:find("Un'Goro", 1, true) and got[11563].how:find("10 cristaux de puissance verts et 10 bleus", 1, true) and true)
check("les cinq caractéristiques de la voracité : la même quête", ns:EnchantQuest({ item = 11649 }) ~= nil and #ns:EnchantQuest({ item = 11647 }).mats == 4)
check("constitution et rumination ne sont plus inversées", ns:EnchantQuest({ item = 11642 }).mats[1].id == 11733 and ns:EnchantQuest({ item = 11622 }).mats[1].id == 11732)
local how = ns:EnchantHowTo({ item = 11642, spell = 0 })
check("texte : « Libram de constitution » pour l'arcanum de constitution", ns.isStr(how) and how:find("constitution", 1, true) ~= nil, how)
check("un enchantement d'enchanteur n'est pas une quête", ns:EnchantQuest(ns.EnchantByEffect(1891)) == nil and ns:EnchantQuest(nil) == nil)

-- Détail de la tête : une ligne par objet de la quête, « à trouver » sur ce qui est lié, et l'or de la quête compté
ns.EnchantAdvice = function() return { { slot = 1, status = "missing", best = { item = 11647, spell = 0, effect = 2 } } } end
ns.EnchantPick = function(_, x) return x.best end
ns.EnchantMakers = function() return {} end
GetItemCount = function(id) return id == 11754 and 1 or 0 end
C_Item.GetItemCount = nil
ns.AHPrice = function(_, id) return id == 11737 and 500000 or nil end
ns:ShowHub("gear")
hub.selKey, hub.planTab = "slot:1", "detail"
ns:ShowHub("gear")
local p = hub.detail
local rows = {}
for _, r in ipairs(p.matRows or {}) do if r:IsShown() then rows[#rows + 1] = r end end
for _, r in ipairs(rows) do print("  ligne :", r.name:GetText(), "|", r.count:GetText()) end
print("  en-tête :", p.matHead:GetText(), "|", p.matHint:GetText(), "| pied :", p.matFoot:GetText())
check("quatre lignes, une par objet de la quête", #rows == 4, #rows)
check("en-tête « À apporter pour la quête », aide « survole : où le trouver »", (p.matHead:GetText() or ""):find("À apporter pour la quête", 1, true) and (p.matHint:GetText() or ""):find("où le trouver", 1, true) and true)
check("diamant noir déjà là : coché", rows[2] and rows[2].count:GetText():find("✓ 1", 1, true) ~= nil)
check("tubercules liés : « à trouver »", rows[3] and rows[3].count:GetText():find("à trouver", 1, true) ~= nil and rows[3].count:GetText():find("0 / 4", 1, true) ~= nil)
check("pied : le libram à acheter et les 30 po de la quête", p.matFoot:IsShown() and p.matFoot:GetText():find(ns.MoneyText(800000), 1, true) and p.matFoot:GetText():find("pour la quête", 1, true) and true, p.matFoot:GetText())
-- Infobulle d'une ligne : comment l'avoir
local tip = {}
local realAdd = GameTooltip.AddLine
GameTooltip.AddLine = function(self, t, ...) tip[#tip + 1] = tostring(t); if realAdd then return realAdd(self, t, ...) end end
rows[3]:GetScript("OnEnter")(rows[3])
GameTooltip.AddLine = realAdd
check("infobulle : la démarche à Gangrebois", table.concat(tip, " | "):find("baume végétal cénarien", 1, true) ~= nil, table.concat(tip, " | "))
-- Tu as déjà l'arcanum : lui seul
GetItemCount = function(id) return id == 11647 and 1 or 0 end
hub.selKey = nil; ns:ShowHub("gear"); hub.selKey, hub.planTab = "slot:1", "detail"; ns:ShowHub("gear")
rows = {}
for _, r in ipairs(hub.detail.matRows or {}) do if r:IsShown() then rows[#rows + 1] = r end end
check("arcanum déjà dans les sacs : une seule ligne, lui", #rows == 1 and rows[1].mat.id == 11647, #rows)

if fails > 0 then error(fails .. " échec(s)") end
print("OK libram")
