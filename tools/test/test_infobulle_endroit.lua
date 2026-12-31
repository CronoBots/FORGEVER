-- Infobulle selon l'endroit (demande du 24/12/2026) : une page de l'addon ne fait pas redire à l'infobulle ce qu'elle
-- montre déjà ; un objet à toi ne dit plus où l'obtenir, ni son coût de fabrication quand le fabriquer fait perdre.
-- Maj enfoncé, ou « Version courte » éteinte : tout revient.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local ns = FORGEVER_NS
local function plain(x) return (x:gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", "")) end
local function frame(name, parent, has) return { tipHas = has, GetName = function() return name end, GetParent = function() return parent end } end
local hub = frame("WFOHubFrame", frame("UIParent"))
local bisCell = frame(nil, frame(nil, hub), { source = true, best = true, craft = true, sell = true, bis = true })
local hubRow = frame(nil, frame(nil, hub))
local bag = frame(nil, frame("WFOLieux_Sacs", frame("UIParent")))
local SHIFT = false
IsShiftKeyDown = function() return SHIFT end
local function tip(link, owner, held)
  local t = { out = {} }
  function t:GetTooltipData() return held and { guid = "Item-1" } or {} end
  function t:GetOwner() return owner end
  function t:AddLine(l) self.out[#self.out + 1] = l end
  function t:AddDoubleLine(a, b) self.out[#self.out + 1] = a .. "  ||  " .. b end
  function t:GetName() return "WFOTestTip" end
  t.GetItem = function() return "x", link end
  ns.gen = (ns.gen or 0) + 1
  ns._OnTooltipItem(t)
  return plain(table.concat(t.out, "\n"))
end
C_Item.GetItemLocation = function(g) return g == "Item-1" and {} or nil end

check("où l'on est : case du tableau BiS", ns._TipPlace({ GetOwner = function() return bisCell end }).best == true)
check("où l'on est : autre page de la fenêtre (la source seulement)", ns._TipPlace({ GetOwner = function() return hubRow end }).source == true
  and not ns._TipPlace({ GetOwner = function() return hubRow end }).sell)
check("où l'on est : sacs et reste du jeu, rien de déclaré", ns._TipPlace({ GetOwner = function() return bag end }) == nil
  and ns._TipPlace({ GetOwner = function() return frame("ContainerFrame1Item1") end }) == nil and ns._TipPlace({}) == nil)

-- Une pièce de donjon que tu ne portes pas, avec sa source, un coût de fabrication et un prix
local ids = {}
for id in pairs(ns.ITEMS_DB) do ids[#ids + 1] = id end
table.sort(ids)
local item, src
for _, id in ipairs(ids) do
  local d = ns.DBItem(id)
  if ns.ParseSource(d.src) == "d" and d.loc == "INVTYPE_CLOAK" and d.req >= 55 then
    local sx = plain(ns:SourceText(d))
    if tip(LINK(id)):find(sx, 1, true) then item, src = id, sx; break end
  end
end
check("pièce d'essai trouvée", item ~= nil)
local LOSS = false
ns.CraftTooltipLines = function() return { { "Coût de fabrication", "1 po" }, { LOSS and "Perte à l'HV" or "Bénéfice à l'HV", "2 po" } }, LOSS end
ns.PriceCompare = function() return { ah = 500, buy = 400, save = false } end
ns._WhereLine = function(t, _, _, head) head(); t:AddLine("Vente à l'HV 9 po"); return true end
local function has(s, w) return s:find(w, 1, true) ~= nil end

local out = tip(LINK(item), frame("ContainerFrame1Item1"))
check("ailleurs dans le jeu : rien n'est retiré", has(out, src) and has(out, "Coût de fabrication") and has(out, "Vente à l'HV") and has(out, "Achat marchand"), out)
check("ailleurs : la ligne « BiS · » est là", has(out, "BiS ·"), out)
local withBest
for _, id in ipairs(ids) do
  local d = ns.DBItem(id)
  if d.req >= 50 and (d.loc == "INVTYPE_CLOAK" or d.loc == "INVTYPE_HEAD") and has(tip(LINK(id), frame("ContainerFrame1Item1")), "Meilleur :") then withBest = id; break end
end
check("pièce avec « Meilleur » trouvée", withBest ~= nil)
check("tableau BiS : « Meilleur » retiré, rendu avec Maj", withBest and not has(tip(LINK(withBest), bisCell), "Meilleur :")
  and (function() SHIFT = true; local o = tip(LINK(withBest), bisCell); SHIFT = false; return has(o, "Meilleur :") end)())
out = tip(LINK(item), bisCell)
check("tableau BiS : la source n'est pas redite", not has(out, src), out)
check("tableau BiS : ni coût de fabrication, ni prix", not has(out, "Coût de fabrication") and not has(out, "Vente à l'HV") and not has(out, "Achat marchand"), out)
check("tableau BiS : ni « Meilleur », ni « BiS · »", not has(out, "Meilleur :") and not has(out, "BiS ·"), out)
check("tableau BiS : le score reste", has(out, "FORGEVER"), out)
SHIFT = true
out = tip(LINK(item), bisCell)
check("tableau BiS, Maj enfoncé : tout revient", has(out, src) and has(out, "Coût de fabrication") and has(out, "Vente à l'HV"), out)
SHIFT = false
out = tip(LINK(item), hubRow)
check("autre page : la source n'est pas redite, le prix reste", not has(out, src) and has(out, "Vente à l'HV") and has(out, "Coût de fabrication"), out)
ns:SetConfort("tipShort", false); RunTimers()
out = tip(LINK(item), bisCell)
check("« Version courte » éteinte : tout est affiché", has(out, src) and has(out, "Coût de fabrication") and has(out, "Vente à l'HV"), out)
ns:SetConfort("tipShort", true); RunTimers()

-- Un composant : où le trouver
ns:SetConfort("reagentTip", true); RunTimers()
ns.ReagentWhere = function() return { { "Marchand", "Lhara · Mulgore" }, { "Butin", "Dragonnet incendiaire" } } end
local comp = LINK(item)
out = tip(comp, frame("MerchantItem1"))
check("composant chez un marchand : où le trouver", has(out, "Lhara") and has(out, "Dragonnet"), out)
out = tip(comp, bag, true)
check("composant dans tes sacs : plus de provenance", not has(out, "Lhara") and not has(out, "Dragonnet") and not has(out, "Achat marchand"), out)
check("dans tes sacs : le prix de vente reste", has(out, "Vente à l'HV"), out)
check("dans tes sacs, fabrication qui rapporte : affichée", has(out, "Coût de fabrication") and has(out, "Bénéfice à l'HV"), out)
LOSS = true
out = tip(comp, bag, true)
check("dans tes sacs, fabrication à perte : retirée", not has(out, "Coût de fabrication") and not has(out, "Perte à l'HV"), out)
out = tip(comp, frame("MerchantItem1"))
check("pas à toi, fabrication à perte : affichée", has(out, "Perte à l'HV"), out)
SHIFT = true
out = tip(comp, bag, true)
check("dans tes sacs, Maj enfoncé : tout revient", has(out, "Lhara") and has(out, "Perte à l'HV") and has(out, "Achat marchand"), out)
SHIFT = false
ns.PriceCompare = function() return { ah = 500, buy = 100, save = false, resale = 350 } end
out = tip(comp, bag, true)
check("dans tes sacs, revente qui rapporte : le prix du marchand reste", has(out, "Achat marchand") and has(out, "Revente marchand"), out)
out = tip(comp, hubRow)
check("page qui dit d'où vient l'objet : pas de « où le trouver »", not has(out, "Lhara"), out)
-- Filet au-dessus du bloc « FORGEVER »
do
  local t = { out = {}, hooks = {} }
  local made = 0
  function t:GetTooltipData() return {} end
  function t:GetOwner() return nil end
  function t:AddLine(l) self.out[#self.out + 1] = l end
  function t:AddDoubleLine(a, b) self.out[#self.out + 1] = a .. b end
  function t:GetName() return "WFORuleTip" end
  function t:NumLines() return #self.out end
  function t:HookScript(k, fn) self.hooks[k] = fn end
  function t:GetWidth() return 320 end
  function t:CreateTexture()
    made = made + 1
    local x = { shown = false }
    function x:SetColorTexture(r, g, b) self.col = r .. " " .. g .. " " .. b end
    function x:SetHeight(h) self.h = h end
    function x:SetWidth(w) self.w = w end
    function x:ClearAllPoints() self.at = nil end
    function x:SetPoint(_, rel) self.at = self.at or rel end
    function x:Show() self.shown = true end
    function x:Hide() self.shown = false end
    return x
  end
  t.GetItem = function() return "x", LINK(item) end
  local blank = {}
  rawset(_G, "WFORuleTipTextLeft1", blank)
  ns.gen = ns.gen + 1; ns._OnTooltipItem(t)
  local r, r2 = ns._TipRule(t)
  check("filet : deux moitiés de même largeur, pour le fondu des deux côtés", r and r2 and r2.shown and r.w == 150 and r2.w == 150 and r2.at == r, r and r.w)
  check("filet : posé sur la ligne vide, au-dessus de « FORGEVER »", r and r.shown and r.at == blank and r.h == 1 and t.out[1] == " " and tostring(t.out[2]):find("FORGEVER", 1, true) ~= nil, t.out[2])
  check("filet : doré, comme les noms de ligne (31/12/2026)", r and r.col == "1 0.82 0" and r2.col == "1 0.82 0", r and r.col)
  t.hooks.OnTooltipCleared()
  check("filet : rangé quand l'infobulle se vide", not r.shown and not r2.shown)
  t.out = {}; ns.gen = ns.gen + 1; ns._OnTooltipItem(t)
  check("filet : les deux mêmes moitiés resservent", made == 2 and r.shown and r2.shown, made)
end
if fails > 0 then print("ÉCHEC : " .. fails) os.exit(1) end
print("INFOBULLE SELON L'ENDROIT OK")
