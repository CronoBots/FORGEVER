-- Icône recadrée (SetTexCoord) puis arrondie par SetMask : rayures dans le jeu (22/12/2026, membres en ligne de la guilde).
-- Une icône recadrée passe par ns.RoundIcon (vraie texture de masque).
local bad = 0
local function lines(path) local t = {}; for l in io.lines(path) do t[#t + 1] = l end return t end
for _, path in ipairs({ "FORGEVER_Guilde/Contacts.lua", "FORGEVER/DungeonWindow.lua", "FORGEVER/DonjonCarte.lua", "FORGEVER/HubPerso.lua", "FORGEVER/HubScenes.lua", "FORGEVER/Recoltes.lua", "FORGEVER_JcJ/HubGuildePvp.lua" }) do
  local L = lines(path)
  for i, l in ipairs(L) do
    local tex = l:match("pcall%(([%w_%.]+)%.SetMask")
    if tex then
      for j = math.max(1, i - 3), math.min(#L, i + 3) do
        if L[j]:find(tex .. ":SetTexCoord(", 1, true) or L[j]:find("pcall(" .. tex .. ".SetTexCoord", 1, true) then bad = bad + 1; print("ÉCHEC  " .. path .. ":" .. i .. " " .. tex) end
      end
    end
  end
end
if bad > 0 then os.exit(1) end
print("OK icônes rondes")
