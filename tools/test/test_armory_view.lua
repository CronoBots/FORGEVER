-- Vue armurerie : noms des pièces et enchantements autour du personnage, sans panneau de détail
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local clean = function(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
ns.db.armoryView = nil -- par défaut : vue armurerie
ns:ShowHub("gear")
local a = WFOHubFrame.armory
local named, ench = 0, 0
for slot, b in pairs(a.slots) do
  if b.lbl:IsShown() then named = named + 1 end
  if b.lbl2:IsShown() then ench = ench + 1; print("  ", slot, clean(b.lbl._text), "·", clean(b.lbl2._text)) end
end
print("noms :", named, "enchantements :", ench)
check("noms des pièces affichés", named >= 12)
check("panneau de détail caché", not WFOHubFrame.detail:IsShown())
-- Clic sur une pièce : retour en vue détaillée sur la pièce
a.slots[1]._scripts.OnClick(a.slots[1], "LeftButton")
check("clic : vue détaillée sur la pièce", WFOHubFrame.gearDetail == true and WFOHubFrame.selKey == "slot:1")
local hidden = true
for _, b in pairs(a.slots) do if b.lbl:IsShown() then hidden = false end end
check("vue normale : noms masqués", hidden)
if fails > 0 then os.exit(1) end
