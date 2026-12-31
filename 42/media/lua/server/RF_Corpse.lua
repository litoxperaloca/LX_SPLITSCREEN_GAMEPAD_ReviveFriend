-- LX_SPLITSCREEN_GAMEPAD_ReviveFriend: lee el ORIGINAL de Revive Friend instalado
-- (media/lua/server/RF_Corpse.lua),
-- le aplica estos parches en memoria y lo ejecuta. Si el original cambia y un parche no
-- encaja, se omite y se avisa en pantalla y en console.txt.
-- Generado por gen_revivefriend_split.py: no editar a mano.
require "LXRF_Core"

return LXRF.LoadPatched("media/lua/server/RF_Corpse.lua", {
    {
        id = "motor",
        group = "base",
        count = 1,
        find = [=[
if isClient() then return end
]=],
        repl = [=[
if isClient() then return end
local getOnlinePlayers = LXRF.players
]=],
    },
})
