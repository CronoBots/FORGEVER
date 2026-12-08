-- Top équipement : pièces portées avec leur rang, « Voir plus » jusqu'au classement complet
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local clean = function(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
ns:ShowHub("upgrades"); WFOHubFrame.upView = "top"; ns:ShowHub("upgrades")
local function rows()
  local t = {}
  for _, r in ipairs(WFOHubFrame.rows or {}) do if r._shown and not r.isHead then t[#t + 1] = r end end
  return t
end
local worn, more = 0, nil
for _, r in ipairs(rows()) do
  if clean(r.sub._text):find("[Pp]orté") then worn = worn + 1 end
  if clean(r.name._text):find("^Voir ") and not more then more = r end
end
print("pièces portées affichées :", worn)
check("chaque pièce portée apparaît avec son rang", worn >= 10)
check("bouton « Voir plus »", more ~= nil)
local before = #rows()
more.data.onClick()
check("« Voir plus » ajoute des objets", #rows() > before)
if fails > 0 then os.exit(1) end
