dofile("tools/test/test_drakotan.lua")
IsPlayerSpell = function(id) return id == 10660 end
local s = ns:ProfessionSpec("Travail du cuir")
print("spé cuir", s); assert(s == "Tribal")
assert(ns:ProfessionSpec("Forge") == nil)
ns:ShowHub("profs")
print("page", WFOHubFrame.pageSub._text)
-- Aller-retour guilde : la spé voyage dans le 19e champ, ignoré par les anciennes versions
if ns.UpdateMyRecord then pcall(ns.UpdateMyRecord, ns) end
local ex = ns:GuildExport()
print("export", ex:match("Travail du cuir:%d+:[^,;]*") or "(pas de métier dans l'export)")
