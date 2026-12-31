-- LX_SPLITSCREEN_GAMEPAD_ReviveFriend: lee el ORIGINAL de Revive Friend instalado
-- (media/lua/shared/ReviveFriend.lua),
-- le aplica estos parches en memoria y lo ejecuta. Si el original cambia y un parche no
-- encaja, se omite y se avisa en pantalla y en console.txt.
-- Generado por gen_revivefriend_split.py: no editar a mano.
require "LXRF_Core"

return LXRF.LoadPatched("media/lua/shared/ReviveFriend.lua", {
    {
        id = "la_vida_va_con_el_personaje",
        group = "base",
        count = 1,
        find = [=[
function ReviveFriend.lifeOf(player)
]=],
        repl = [=[
function ReviveFriend.lifeOf(player)
    if LXRF.isLocal() then return player:getModData()[ReviveFriend.KEY_LIFE] end
]=],
    },
    {
        id = "clave_player",
        group = "base",
        count = "*",
        find = [=[
player:getUsername()]=],
        repl = [=[
LXRF.key(player)]=],
    },
})
