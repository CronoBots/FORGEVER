-- Notes de version bilingues : la dernière version de CHANGELOG.md a sa section dans CHANGELOG.en.md (le workflow
-- de publication envoie à CurseForge l'anglais d'abord, puis le français), cette section est bien en anglais et,
-- depuis la 3.9.5, elle reprend chaque puce et chaque groupe (### …) du français
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local function read(p) local f = io.open(p, "rb"); if not f then return nil end local s = f:read("a"); f:close(); return (s:gsub("\r\n", "\n")) end
local function section(s, v)
  local out, on = {}, false
  for line in (s .. "\n"):gmatch("(.-)\n") do
    local h = line:match("^## (%S+)")
    if h then if on then break end on = (h == v)
    elseif on then out[#out + 1] = line end
  end
  return on or #out > 0, table.concat(out, "\n")
end
local fr, en = read("CHANGELOG.md"), read("CHANGELOG.en.md")
check("CHANGELOG.en.md présent", en ~= nil)
local v = fr and fr:match("\n## (%S+)")
print("  dernière version du journal :", v)
local has, body = section(en or "", v or "?")
check("section " .. tostring(v) .. " en anglais", has and body:find("\n?%- ") ~= nil)
local FR = { " le ", " la ", " les ", " des ", " pour ", " avec ", " sans ", " est ", " une ", " dans ", " qui ", "é", "è", "à " }
local left = {}
local plain = " " .. body:gsub('"[^"]*"', ""):gsub("\n", " ") .. " "
for _, w in ipairs(FR) do if plain:find(w, 1, true) then left[#left + 1] = w end end
check("section anglaise sans mots français (hors citations) : " .. table.concat(left, ","), #left == 0)
-- La version du .toc a aussi sa section (publiée telle quelle si elle est la dernière)
local toc = read("WowForeverOptimizer/WowForeverOptimizer.toc") or ""
local tv = toc:match("## Version: *([%d%.]+)")
check("version du .toc (" .. tostring(tv) .. ") dans le journal français", fr and fr:find("\n## " .. (tv or "?"):gsub("%.", "%%.") .. "\n") ~= nil)
check("version du .toc (" .. tostring(tv) .. ") dans le journal anglais", en and en:find("\n## " .. (tv or "?"):gsub("%.", "%%.") .. "\n") ~= nil)
-- Mêmes notes dans les deux langues (à partir de la 3.9.5) : autant de puces, et les groupes au même endroit
local function num(x) local a, b, c = tostring(x):match("^(%d+)%.(%d+)%.?(%d*)$"); return a and (a * 10000 + b * 100 + (tonumber(c) or 0)) or 0 end
local function shape(text) local t = {} for line in (text .. "\n"):gmatch("(.-)\n") do
  if line:match("^### ") then t[#t + 1] = "#" elseif line:match("^%- ") then t[#t + 1] = "-" end end return table.concat(t) end
for _, ver in ipairs({ v, tv }) do
  if ver and num(ver) >= num("3.9.5") then
    local _, bfr = section(fr or "", ver); local _, ben = section(en or "", ver)
    check(ver .. " : mêmes puces et mêmes groupes en anglais et en français (" .. #shape(bfr) .. "/" .. #shape(ben) .. ")", shape(bfr) == shape(ben) and #shape(bfr) > 0)
  end
end
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("JOURNAL ANGLAIS OK") end
