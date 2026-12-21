dofile("tools/test/test_drakotan.lua")
-- Tamis à sel en recharge (2 j restants), transmutation prête
IsPlayerSpell = function(id) return id == 17187 end
C_Spell = C_Spell or {}
C_Spell.GetSpellCooldown = function(id) return { startTime = 0, duration = 0 } end
local t0 = GetTime()
C_Container = C_Container or {}
C_Container.GetItemCooldown = function(id) if id == 15846 then return t0, 3 * 86400 end return 0, 0 end
C_Item = C_Item or {}
C_Item.GetItemCount = function(id) return id == 15846 and 1 or 0 end
ns:ReadCooldowns()
local s = ns.db.cds[ns.charKey]
assert(s.tr and s.tr.e == 0, "transmutation prête")
assert(s.salt and s.salt.e > time() + 86400, "tamis à sel en recharge")
print(ns:CooldownText(s.salt.e))
local str = ns:CooldownString()
print("partage :", str)
local back = ns.ParseCooldownString(str)
assert(back.salt and back.tr, "relu depuis la fiche de guilde")
local rows = ns:AllCooldowns()
assert(rows[1].key == "tr", "les prêts d'abord")
ns:ShowHub("profs")
-- Cooldowns prêts, comptés sur « Artisans », dans le bloc Guilde du menu (même compte que la page ; 21/12/2026, menu par sujet)
ns:ShowHub("g:cds")
local function tab() return WFOHubFrame.navButtons["g:artisans"].badge.text:GetText() end
print("pastille :", tab())
assert(WFOHubFrame.navGuild and tab() == "1", "pastille : 1 cooldown prêt")
s.salt.e = 0
ns:ShowHub("g:cds")
assert(tab() == "2", "pastille : 2 cooldowns prêts")
ns:ShowHub("home")
assert(not WFOHubFrame.navGuild, "retour au menu du personnage")
print("OK temps de recharge")
