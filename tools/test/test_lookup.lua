dofile("tools/test/test_drakotan.lua")
local function clean(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
for _, pg in ipairs({ "home", "lookup", "settings" }) do
  ns:ShowHub(pg)
  if pg == "lookup" then WFOHubFrame.query = "crown"; ns:ShowHub("lookup") end
  if pg == "settings" then WFOHubFrame.query = "march"; ns:ShowHub("settings") end
  local n = 0
  print("== " .. pg .. " " .. clean(WFOHubFrame.free._text))
  for _, r in ipairs(WFOHubFrame.rows) do if r._shown then n = n + 1; if n <= 4 then print("  ", clean(r.name._text), "|", clean(r.sub._text), "|", clean(r.right._text), clean(r.right2._text)) end end end
  print("  lignes", n)
  assert(pg ~= "lookup" or n > 1, "ÉCHEC recherche « crown » : aucun résultat")
end
local t = os.clock(); WFOHubFrame.query = "of the"; ns:ShowHub("lookup"); print("recherche 'of the' ms", (os.clock() - t) * 1000)
ns.db.skin = "night"; ns:RebuildHub(); print("skin night ok")
print("OK recherche d'objets")
