-- LX_SPLITSCREEN_GAMEPAD_ReviveFriend: lee el ORIGINAL de Revive Friend instalado
-- (media/lua/server/RF_Incidents.lua),
-- le aplica estos parches en memoria y lo ejecuta. Si el original cambia y un parche no
-- encaja, se omite y se avisa en pantalla y en console.txt.
-- Generado por gen_revivefriend_split.py: no editar a mano.
require "LXRF_Core"

return LXRF.LoadPatched("media/lua/server/RF_Incidents.lua", {
    {
        id = "motor",
        group = "base",
        count = 1,
        find = [=[
if isClient() then return end
]=],
        repl = [=[
if isClient() then return end
local isServer, getOnlinePlayers, sendServerCommand, getTimestampMs = LXRF.decides, LXRF.players, LXRF.tell, LXRF.now
]=],
    },
    {
        id = "lista_de_rescates",
        group = "base",
        count = 1,
        find = [=[
function I.ofUser(username) return byUser[username] end
]=],
        repl = [=[
function I.ofUser(username) return byUser[username] end

function I.all() return byUser end
]=],
    },
    {
        id = "sin_copias_para_la_misma_pc",
        count = 1,
        find = [=[
function I.publish(incident)
    local now = getTimestampMs()
    incident.publishedAt, incident.dirty = now, false
]=],
        repl = [=[
function I.publish(incident)
    local now = getTimestampMs()
    incident.publishedAt, incident.dirty = now, false
    if LXRF.isLocal() then return end
]=],
    },
    {
        id = "gateo_directo",
        count = 1,
        find = [=[
    local body, crawl = incident.body, incident.crawl
    if not body then return end
]=],
        repl = [=[
    local body, crawl = incident.body, incident.crawl
    if not body then return end
    if LXRF.isLocal() then return LXRF.crawled(incident, moving) end
]=],
    },
    {
        id = "despertar",
        group = "base",
        count = 1,
        find = [=[
    nextId = nextId + 1
    byUser[username] = incident
]=],
        repl = [=[
    nextId = nextId + 1
    byUser[username] = incident
    LXRF.opened(incident)
]=],
    },
    {
        id = "lo_salvo_otro_mod",
        count = 1,
        find = [=[
        incident.playerSeenAt = now
]=],
        repl = [=[
        incident.playerSeenAt = now
        if LXRF.stoodUp(incident, player) then
            handled[incident.username], handledPlayer[incident.username] = nil, nil
            return I.close(incident, "respawned")
        end
]=],
    },
    {
        id = "buscar_el_cuerpo_por_cuadro_solo_al_principio",
        count = 1,
        find = [=[
        if incident.state == "OPEN" and not incident.body then
]=],
        repl = [=[
        if incident.state == "OPEN" and not incident.body and now - incident.openedAt < LXRF.SEARCH_MS then
]=],
    },
    {
        id = "trabajar_a_pedido",
        group = "base",
        count = 1,
        find = [=[
    Events.OnTick.Add(function() I.onTick() end)
]=],
        repl = [=[
    LXRF.rulesTick(function() I.onTick() end)
]=],
    },
    {
        id = "muerte_en_la_misma_pc",
        group = "base",
        count = 1,
        find = [=[
        if isServer() and instanceof(character, "IsoPlayer") and not character:isAnimal() then
]=],
        repl = [=[
        if isServer() and instanceof(character, "IsoPlayer") and not character:isAnimal() and not LXRF.dying(character) then
]=],
    },
    {
        id = "abrir_si_sigue_muerto",
        group = "base",
        count = 1,
        find = [=[
    Events.OnServerStarted.Add(function()
]=],
        repl = [=[
    LXRF.whenDead(function(player) ReviveFriend.try("Death event", I.open, player, "event") end)
    Events.OnServerStarted.Add(function()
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
        id = "clave_p",
        group = "base",
        count = "*",
        find = [=[
p:getUsername()]=],
        repl = [=[
LXRF.key(p)]=],
    },
    {
        id = "clave_players",
        group = "base",
        count = "*",
        find = [=[
players:get(i):getUsername()]=],
        repl = [=[
LXRF.key(players:get(i))]=],
    },
})
