-- Améliorations : BiS par emplacement. Les 5 meilleurs objets de chaque emplacement (« BiS 1 » à « BiS 5 »), ta pièce
-- portée juste dessous si elle n'en fait pas partie ; plus de vue « Pour moi » ni de « Voir plus ». Menus déroulants
-- refermés par un clic ailleurs, par Échap et à la fermeture de la fenêtre.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local clean = function(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
ns:ShowHub("upgrades")
local hub = WFOHubFrame
-- Sections affichées : { titre, lignes = { { right, sub, name } } }
local function sections()
  local out, cur = {}, nil
  for _, r in ipairs(hub.rows or {}) do
    if r._shown then
      if r.isHead then cur = { title = clean(r.head._text), rows = {} }; out[#out + 1] = cur
      elseif cur then cur.rows[#cur.rows + 1] = { right = clean(r.data and r.data.right), sub = clean(r.sub._text), name = clean(r.name._text) } end
    end
  end
  return out
end
local function toolbar()
  local t = {}
  for _, b in ipairs(hub.toolButtons) do if b:IsShown() then t[#t + 1] = clean(b.text._text) end end
  return table.concat(t, " | ")
end

check("titre « Améliorations · BiS par emplacement »", clean(hub.pageTitle._text) == "Améliorations · BiS par emplacement")
check("barre : la spé et l'emplacement, plus de « Pour moi » ni « Tout replier »", toolbar():find("^Spé : ") and toolbar():find("Emplacement : tous", 1, true)
  and not toolbar():find("Pour moi", 1, true) and not toolbar():find("Tout replier", 1, true))
local secs = sections()
local okRanks, okMax, okNoMore, worn, wornBelow = true, true, true, 0, 0
for _, s in ipairs(secs) do
  local top = 0
  for i, r in ipairs(s.rows) do
    if r.name:find("^Voir ") then okNoMore = false end
    if not r.right:find("^BiS %d+") then okRanks = false; print("   rang : " .. r.right) end
    if r.sub:find("[Tt]a pièce portée") then
      wornBelow = wornBelow + 1
      if i <= top then okMax = false end
      local n = tonumber(r.right:match("^BiS (%d+)"))
      if not n or n <= 5 then okMax = false; print("   pièce portée ajoutée alors qu'elle est BiS " .. tostring(n)) end
    else
      top = top + 1
      if r.sub:find("porté", 1, true) then worn = worn + 1 end
    end
  end
  if top > 5 then okMax = false; print("   " .. s.title .. " : " .. top .. " objets") end
end
print("sections : " .. #secs .. " · pièces portées dans les 5 BiS : " .. worn .. " · dessous : " .. wornBelow)
check("rangs écrits « BiS n »", okRanks)
check("5 objets au plus par emplacement, ta pièce dessous seulement si elle n'y est pas", okMax and #secs >= 12)
check("chaque pièce portée apparaît (dans les 5 BiS ou dessous)", worn + wornBelow >= 10)
check("plus de bouton « Voir plus »", okNoMore)

-- « Voir les BiS » d'une pièce (page Équipement) : seulement cet emplacement
hub.filterSlot = 1
ns:ShowHub("upgrades")
secs = sections()
check("filtre d'emplacement : Tête seulement", #secs == 1 and secs[1].title == "Tête" and toolbar():find("Emplacement : Tête", 1, true))
ns:ShowHub("home"); ns:ShowHub("upgrades")
check("filtre oublié en quittant la page", #sections() >= 12)

-- Menu des spés de la barre : refermé par un clic ailleurs, et par la fermeture de la fenêtre
local specB = hub.toolButtons[1]
specB._scripts.OnClick(specB)
local menu = _G.WFOChoiceMenu
check("menu des spés ouvert, fermable par Échap", menu and menu:IsShown() and menu.catcher and menu.catcher:IsShown())
local found = false
for _, n in ipairs(UISpecialFrames) do if n == "WFOChoiceMenu" then found = true end end
check("… inscrit pour Échap", found)
menu.catcher._scripts.OnClick(menu.catcher)
check("clic ailleurs : menu refermé", not menu:IsShown() and not menu.catcher:IsShown())
specB._scripts.OnClick(specB)
hub:Hide()
for _, h in ipairs(hub._hooks.OnHide or {}) do h(hub) end
check("fenêtre fermée : menu refermé", not menu:IsShown())
if fails > 0 then os.exit(1) end
print("BIS OK")
