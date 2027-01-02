-- Textes français : PvP et PvE, jamais JcJ ni JcE (01/01/2027). Les noms de fichiers et de modules gardent le leur.
local p = io.popen('git ls-files "FORGEVER*.lua" "FORGEVER*.toc"')
local files, bad, n = {}, {}, 0
for f in p:lines() do files[#files + 1] = f end
p:close()
for _, f in ipairs(files) do
  if not f:find("FORGEVER_Lang_", 1, true) then -- (l'espagnol dit vraiment JcJ)
    local h = io.open(f, "rb"); local t = h:read("a"); h:close(); n = n + 1
    local k = 0
    for l in t:gmatch("[^\n]+") do
      k = k + 1
      local c = f:find("%.toc") and (l:find("^## ") and l:gsub("^## [^:]*:", "") or "") or l:gsub("^%s*%-%-.*$", ""):gsub("%s%-%- .*$", "")
      for s in (f:find("%.toc") and '"' .. c .. '"' or c):gmatch('"([^"]*)"') do
        s = " " .. s:gsub("FORGEVER_JcJ", ""):gsub("PrixJcJ", "") .. " "
        -- (la note de la 3.15.2 qui annonce justement le changement)
        if f == "FORGEVER/UpdateNotes.lua" then s = s:gsub("L'addon disait tantôt JcJ, tantôt PvP", "") end
        if s:find("%f[%w]Jc[JE]%f[%W]") then bad[#bad + 1] = f .. ":" .. k end
      end
    end
  end
end
print((n > 100 and #bad == 0 and "OK     " or "ÉCHEC  ") .. "PvP et PvE partout en français · " .. n .. " fichiers " .. table.concat(bad, " ", 1, math.min(#bad, 8)))
if n <= 100 or #bad > 0 then print("LUA ERROR") end
