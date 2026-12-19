-- Fichiers de l'addon : jamais au bord de la limite du jeu (200 variables locales par fichier, Lua 5.1). Le 19/12/2026,
-- Hub.lua l'a dépassée : le fichier entier ne se chargeait plus, la fenêtre manquait et chaque rafraîchissement
-- faisait une erreur (« spam non stop »). Chaque gros fichier doit garder au moins 4 places libres.
local fails = 0
local MARGIN = 4
local files = {}
local win = package.config:sub(1, 1) == "\\"
local d = io.popen(win and "dir /b /ad FORGEVER*" or "ls -d FORGEVER*/")
for dir in d:read("*a"):gmatch("[^\r\n]+") do
  dir = dir:gsub("/$", "")
  local p = io.popen(win and ('dir /b "' .. dir .. '\\*.lua"') or ("ls " .. dir .. "/*.lua"))
  for f in p:read("*a"):gmatch("[^\r\n]+") do files[#files + 1] = win and (dir .. "/" .. f) or f end
  p:close()
end
d:close()
local load = loadstring or load
local checked = 0
for _, f in ipairs(files) do
  local h = io.open(f, "rb")
  if h then
    local src = h:read("*a"); h:close()
    if #src > 60000 then
      checked = checked + 1
      local probe = {}
      for i = 1, MARGIN do probe[#probe + 1] = "local _marge" .. i .. " = 1" end
      local ok, err = load(src .. "\n" .. table.concat(probe, "\n"), "=" .. f)
      if not ok then
        print("ÉCHEC  " .. f .. " : moins de " .. MARGIN .. " variables locales libres · " .. tostring(err))
        fails = fails + 1
      end
    end
  end
end
print("OK     " .. checked .. " gros fichiers vérifiés")
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("MARGE DES LOCALES OK") end
