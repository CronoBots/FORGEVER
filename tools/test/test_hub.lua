dofile("tools/test/test_drakotan.lua")
-- Hôtel des ventes : deux offres (une amélioration connue de la base, une non)
AuctionHouseFrame = MockFrame.new("AuctionHouseFrame"); AuctionHouseFrame._shown = true
FireEvent("AUCTION_HOUSE_SHOW"); RunTimers()
AH_RESULTS = { { itemKey = { itemID = 22673 }, minPrice = 123456, totalQuantity = 2 }, { itemKey = { itemID = 13340 }, minPrice = 900000, totalQuantity = 1 }, { itemKey = { itemID = 2589 }, minPrice = 10, totalQuantity = 5 } }
CHAT = {}
ns:ScanAH(); RunTimers()
print("requête HV :", AH_QUERY and #AH_QUERY.filters, AH_QUERY and AH_QUERY.maxLevel)
for _, m in ipairs(CHAT) do print("CHAT", (m:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", ""))) end
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
-- Pages de la fenêtre
ns:ToggleWish(22673)
for _, p in ipairs({ "home", "gear", "upgrades", "lookup", "ah", "wish", "progress", "chars", "settings" }) do
  ns:ShowHub(p)
  assert(tostring(WFOHubFrame.pageTitle._text or "") ~= "", "ÉCHEC page sans titre : " .. p)
  local n, heads = 0, 0
  local rows = WFOHubFrame.rows or {}
  for _, r in ipairs(rows) do if r._shown then if r.isHead then heads = heads + 1 else n = n + 1 end end end
  print(("page %-9s : titre=%s, lignes=%d, sections=%d, détail=%s %s"):format(p, WFOHubFrame.pageTitle._text, n, heads, tostring(WFOHubFrame.detail._shown),
    WFOHubFrame.free._text ~= "" and ("texte=" .. clean(WFOHubFrame.free._text):sub(1, 120)) or ""))
end
-- Équipement : vue armurerie, clic sur la tête → détail de l'emplacement
ns:ShowHub("gear")
local a = WFOHubFrame.armory
assert(a._shown, "ÉCHEC vue armurerie de la page Équipement")
print("armurerie affichée :", a._shown, "liste cachée :", not WFOHubFrame.scroll._shown)
for _, slot in ipairs({ 1, 7, 16, 18 }) do
  local b = a.slots[slot]
  print(("  emplacement %2d : iLvl=%s gain=%s point rouge=%s"):format(slot, clean(b.ilvl._text), clean(b.gain._text), tostring(b.dot._shown)))
end
a.slots[1]._scripts.OnClick(a.slots[1], "LeftButton")
local d = WFOHubFrame.detail
print("détail tête :", clean(d.name._text), "|", clean(d.kind._text), "| bouton :", clean(d.primary.text._text), "/", clean(d.secondary.text._text))
for i, l in ipairs(d.lines) do if l.k._shown then print("   ", clean(l.k._text), ":", clean(l.v._text)) end end
-- Améliorations : clic sur la première ligne → détail de l'objet
WFOHubFrame.category = "dungeon"; ns:ShowHub("upgrades"); print("filtre donjons :", clean(WFOHubFrame.rows[1].sub._text))
local first
for _, r in ipairs(WFOHubFrame.rows) do if r._shown and not r.isHead then first = r break end end
first._scripts.OnClick(first, "LeftButton")
print("détail amélioration :", clean(d.name._text), "|", clean(d.kind._text), "| sélection :", tostring(first.sel._shown))
for i, l in ipairs(d.lines) do if l.k._shown then print("   ", clean(l.k._text), ":", clean(l.v._text)) end end
for i, t in ipairs(d.tags) do if t._shown then print("    étiquette", clean(t.text._text)) end end
-- Recherche de l'en-tête depuis l'accueil : bascule sur la page Recherche
ns:ShowHub("home")
local sb = WFOHubFrame.searchBox
sb:SetText("crown"); sb._scripts.OnTextChanged(sb, true)
local hits = 0
for _, r in ipairs(WFOHubFrame.rows) do if r._shown and not r.isHead then hits = hits + 1 end end
print("recherche « crown » depuis l'accueil → page", WFOHubFrame.page, ", résultats :", hits, ", invite :", clean(sb.hint._text))
-- Réglages : sections et interrupteurs
ns:ShowHub("settings")
local sections, switches = {}, 0
for _, r in ipairs(WFOHubFrame.rows) do
  if r._shown and r.isHead then sections[#sections + 1] = clean(r.data.header or r.head._text) end
  if r._shown and r.switch._shown then switches = switches + 1 end
end
print("réglages : sections =", table.concat(sections, " / "), "· interrupteurs =", switches)
-- Changement de thème : même page, même fenêtre
local before = WFOHubFrame
ns.db.skin = "gold"; ns:RebuildHub(); print("thème Taverne :", WFOHubFrame.page, "même fenêtre :", before == WFOHubFrame)
print("enchant conseillé jambes :", ns:EnchantName((ns:BestEnchant(7, EQUIPPED[7]))))
assert(first and first.sel._shown and clean(d.name._text) ~= "", "ÉCHEC clic sur une amélioration : pas de détail")
assert(before == WFOHubFrame and WFOHubFrame.page == "settings", "ÉCHEC changement de thème : page ou fenêtre changée")
print("OK pages de la fenêtre")
