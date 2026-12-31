-- LX_SPLITSCREEN_GAMEPAD_ReviveFriend: lee el ORIGINAL de Revive Friend instalado
-- (media/lua/server/RF_Eligibility.lua),
-- le aplica estos parches en memoria y lo ejecuta. Si el original cambia y un parche no
-- encaja, se omite y se avisa en pantalla y en console.txt.
-- Generado por gen_revivefriend_split.py: no editar a mano.
require "LXRF_Core"

return LXRF.LoadPatched("media/lua/server/RF_Eligibility.lua", {
    {
        id = "motor",
        group = "base",
        count = 1,
        find = [=[
if isClient() then return end
]=],
        repl = [=[
if isClient() then return end
local getTimestampMs = LXRF.now
]=],
    },
    {
        id = "lo_mato_el_companero",
        count = 1,
        find = [=[
function RF_Eligibility.diedToPlayer(player, hostileSeconds)
]=],
        repl = [=[
function RF_Eligibility.diedToPlayer(player, hostileSeconds)
    if LXRF.isLocal() then return LXRF.killedByPartner(player) end
]=],
    },
    {
        id = "acceso_en_la_misma_pc",
        group = "base",
        count = 1,
        find = [=[
    if cfg.access == "everyone" then return true end
]=],
        repl = [=[
    if LXRF.isLocal() or cfg.access == "everyone" then return true end
]=],
    },
    {
        id = "permiso_en_la_misma_pc",
        group = "base",
        count = 1,
        find = [=[
function RF_Eligibility.consent(rescuer, incident, cfg)
]=],
        repl = [=[
function RF_Eligibility.consent(rescuer, incident, cfg)
    if LXRF.isLocal() then return "yes" end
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
    {
        id = "clave_rescuer",
        group = "base",
        count = "*",
        find = [=[
rescuer:getUsername()]=],
        repl = [=[
LXRF.key(rescuer)]=],
    },
    {
        id = "clave_patient",
        group = "base",
        count = "*",
        find = [=[
patient:getUsername()]=],
        repl = [=[
LXRF.key(patient)]=],
    },
})
