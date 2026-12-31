-- LX_SPLITSCREEN_GAMEPAD_ReviveFriend: lee el ORIGINAL de Revive Friend instalado
-- (media/lua/client/RF_PatientPanel.lua),
-- le aplica estos parches en memoria y lo ejecuta. Si el original cambia y un parche no
-- encaja, se omite y se avisa en pantalla y en console.txt.
-- Generado por gen_revivefriend_split.py: no editar a mano.
require "LXRF_Core"

return LXRF.LoadPatched("media/lua/client/RF_PatientPanel.lua", {
    {
        id = "solo_en_red",
        count = 1,
        find = [=[
    Events.OnTick.Add(onTick)
]=],
        repl = [=[
    LXRF.whenOnline(onTick)
]=],
    },
})
