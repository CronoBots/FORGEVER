dofile("tools/test/test_drakotan.lua")
IsPlayerSpell = function(id) return id == 10660 end
local s = ns:ProfessionSpec("Travail du cuir")
print("spé cuir", s); assert(s == "Tribal")
assert(ns:ProfessionSpec("Forge") == nil)
ns:ShowHub("profs")
print("page", WFOHubFrame.pageSub._text)
-- La spé voyage avec la fiche de guilde
local okR, rec = pcall(ns.UpdateMyRecord, ns)
local sp
for _, p in ipairs(okR and type(rec) == "table" and rec.profs or {}) do if p.n == "Travail du cuir" then sp = p.s end end
print("fiche", sp or "(pas de métier dans la fiche)")
