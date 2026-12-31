-- LX_SPLITSCREEN_GAMEPAD_ReviveFriend: lee el ORIGINAL de Revive Friend instalado
-- (media/lua/server/RF_Return.lua),
-- le aplica estos parches en memoria y lo ejecuta. Si el original cambia y un parche no
-- encaja, se omite y se avisa en pantalla y en console.txt.
-- Generado por gen_revivefriend_split.py: no editar a mano.
require "LXRF_Core"

return LXRF.LoadPatched("media/lua/server/RF_Return.lua", {
    {
        id = "motor",
        group = "base",
        count = 1,
        find = [=[
if isClient() then return end
]=],
        repl = [=[
if isClient() then return end
local isServer, sendServerCommand, getTimestampMs = LXRF.decides, LXRF.tell, LXRF.now
]=],
    },
    {
        id = "libros_una_vez",
        count = 1,
        find = [=[
        local items = getScriptManager():getAllItems()
        for i = 0, items:size() - 1 do
            local fullType = items:get(i):getFullName()
]=],
        repl = [=[
        for _, fullType in ipairs(LXRF.books()) do
]=],
    },
    {
        id = "leer_lo_que_sabe_solo_si_vuelve",
        group = "conocimiento",
        count = 1,
        find = [=[
        knowledge = readKnowledge(player),
]=],
        repl = [=[
        knowledge = not LXRF.isLocal() and readKnowledge(player) or nil,
]=],
    },
    {
        id = "leerlo_al_volver",
        group = "conocimiento",
        count = 1,
        find = [=[
restoreKnowledge, player, data.knowledge)
]=],
        repl = [=[
restoreKnowledge, player, data.knowledge or readKnowledge(incident.player))
]=],
    },
    {
        id = "datos_de_otros_mods",
        count = 1,
        find = [=[
    -- Separate steps: a problem in one must not cancel the others.
]=],
        repl = [=[
    LXRF.beforeRestore(player, incident)
    -- Separate steps: a problem in one must not cancel the others.
]=],
    },
    {
        id = "sin_reenvios_en_la_misma_pc",
        group = "base",
        count = 1,
        find = [=[
    table.insert(resync, { player = player, at = now + 1000 })
    table.insert(resync, { player = player, at = now + 5000 })
]=],
        repl = [=[
    if LXRF.isLocal() then
        LXRF.afterRestore(player, incident)
    else
        table.insert(resync, { player = player, at = now + 1000 })
        table.insert(resync, { player = player, at = now + 5000 })
    end
]=],
    },
    {
        id = "clave_entry_player",
        group = "base",
        count = "*",
        find = [=[
entry.player:getUsername()]=],
        repl = [=[
LXRF.key(entry.player)]=],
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
