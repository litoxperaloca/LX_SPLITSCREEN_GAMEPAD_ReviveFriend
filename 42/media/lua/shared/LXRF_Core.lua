--[[
    LX_SPLITSCREEN_GAMEPAD_ReviveFriend - nucleo (global LXRF)

    Los archivos de este mod que viven en la MISMA ruta que uno de Revive Friend (RF_*.lua, ReviveFriend.lua) leen el
    ORIGINAL instalado, le aplican reemplazos literales verificados y lo ejecutan en memoria (LXRF_Patch). Nada del
    autor se redistribuye ni se pisa en disco.

    El original parte el trabajo en dos: el servidor decide y cada cliente dibuja a SU jugador. En una partida local no
    hay servidor, asi que no hacia nada. Aca, en una partida local:
      - las reglas (RF_Incidents, RF_Return, ...) son las del original y corren en esta PC. Lo que les pedian al
        servidor (quienes estan, avisarle a alguien, la hora) se lo contestan las funciones de este archivo;
      - lo que se ve y se aprieta es nuestro y por jugador: LXRF_Rescuer, LXRF_Patient y LXRF_Body.
    Conectado a un servidor esas mismas funciones contestan lo de siempre, y queda como el original.
]]

LXRF = LXRF or {}

require("LXRF_Patch").install(LXRF, require("LXRF_Target"), "LoadPatched")

function LXRF.isLocal() return not isClient() and not isServer() end

-- Lo indispensable de cada archivo es un solo grupo de parches: entra entero o no entra. Si Revive Friend cambia y a
-- alguno le falta, en una partida local no se rescata (como el original) en lugar de rescatar a medias. Ya se aviso en
-- pantalla (LXRF_Patch).
local BASE = { ["shared/ReviveFriend.lua"] = "clave_player", ["server/RF_Incidents.lua"] = "motor", ["server/RF_Return.lua"] = "motor",
    ["server/RF_Eligibility.lua"] = "motor", ["server/RF_Corpse.lua"] = "motor" }
local ready = nil

function LXRF.ready()
    if ready ~= nil then return ready end
    ready = true
    for rel, id in pairs(BASE) do
        local report, found = LXRF.report["media/lua/" .. rel], false
        for _, applied in ipairs(report and report.applied or {}) do found = found or applied == id end
        ready = ready and found
    end
    if not ready then LXRF.log("Sin rescates en pantalla partida: esta version de Revive Friend necesita una actualizacion del mod LX.") end
    return ready
end

-- Aca se decide que pasa con cada rescate.
function LXRF.decides() return isServer() or (LXRF.isLocal() and LXRF.ready()) end

-- =====================================================================
-- Quien es quien
-- =====================================================================

-- El original reconoce a cada uno por su nombre de usuario. En una partida local ese nombre cambia justo al reaparecer
-- (es "Bob" hasta entrar al mundo) y puede repetirse. Aca es el lugar que ocupa: no cambia al revivir.
function LXRF.key(player)
    if not LXRF.isLocal() then return player:getUsername() end
    return "p" .. (player:getPlayerNum() + 1)
end

-- Como se llama el personaje de ese lugar.
function LXRF.nameOf(key)
    local player = getSpecificPlayer(tonumber(string.sub(key, 2)) - 1)
    local desc = player and player:getDescriptor()
    local name = desc and desc:getForename() or ""
    return name ~= "" and name or key
end

-- Un jugador de verdad: hay NPC que para el juego tambien son IsoPlayer.
function LXRF.isPerson(player)
    if not LXRF.isLocal() then return true end
    return not player:isNpc() and getSpecificPlayer(player:getPlayerNum()) == player
end

-- Los de esta PC, vivos o muertos.
function LXRF.people()
    local list = {}
    for num = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(num)
        if player and not player:isNpc() then list[#list + 1] = player end
    end
    return list
end

-- Lo mismo con la forma de getOnlinePlayers(), que es como los recorre el original.
function LXRF.players()
    if not LXRF.isLocal() then return getOnlinePlayers() end
    local list = LXRF.people()
    return { size = function() return #list end, get = function(_, i) return list[i + 1] end }
end

function LXRF.someoneStanding(except)
    for _, player in ipairs(LXRF.people()) do
        if player ~= except and not player:isDead() then return true end
    end
    return false
end

-- =====================================================================
-- Avisos: lo que el servidor le mandaba a cada cliente
-- =====================================================================

LXRF.on = {} -- comando -> fn(jugador, datos). Lo que no esta aca no hace falta: cada mitad lee el rescate directo.

function LXRF.tell(player, module, command, args)
    if not LXRF.isLocal() then return sendServerCommand(player, module, command, args) end
    local handler = LXRF.on[command]
    if handler and player then ReviveFriend.try("Aviso " .. command, handler, player, args) end
end

-- =====================================================================
-- Reloj y trabajo por cuadro: solo mientras hay alguien caido
-- =====================================================================

-- Milisegundos de juego. En pausa no avanza, y si se acelera el tiempo se acelera igual que las acciones.
local clock = 0
function LXRF.now()
    if not LXRF.isLocal() then return getTimestampMs() end
    return clock
end

local jobs, awake = {}, false
LXRF.onWake, LXRF.onRest = {}, {} -- se llaman al empezar y al terminar de trabajar

function LXRF.isAwake() return awake end

-- fn(ahora) corre en cada cuadro mientras haya un rescate abierto o alguna devuelva true.
function LXRF.whileOpen(fn, first)
    local job = { fn = fn }
    if first then table.insert(jobs, 1, job) else jobs[#jobs + 1] = job end
end

local function anyOpen()
    for _ in pairs(RF_Incidents.all()) do return true end
    return false
end

local function tick()
    clock = clock + getGameTime():getMultiplier() * 1000 / 48 -- 48 por segundo a velocidad normal
    local stay = false
    for _, job in ipairs(jobs) do
        local ok, more = pcall(job.fn, clock)
        if ok then
            stay = stay or more == true
        elseif not job.failed then -- una vez: si no, llenaria el registro cuadro por cuadro
            job.failed = true
            LXRF.log("ERROR: " .. tostring(more))
        end
    end
    if stay or anyOpen() then return end
    awake = false
    Events.OnTick.Remove(tick)
    for _, fn in ipairs(LXRF.onRest) do fn() end
end

function LXRF.wake()
    if awake or not LXRF.isLocal() then return end
    awake = true
    Events.OnTick.Add(tick)
    for _, fn in ipairs(LXRF.onWake) do fn() end
end

-- Para las reglas del original: en red corren siempre, como antes.
function LXRF.rulesTick(fn)
    if LXRF.isLocal() then LXRF.whileOpen(fn, true) else Events.OnTick.Add(fn) end
end

-- Para las pantallas del original, que solo sirven conectado a un servidor.
function LXRF.whenOnline(fn)
    Events.OnGameStart.Add(function() if isClient() then Events.OnTick.Add(fn) end end)
end

-- =====================================================================
-- Lo que piden los parches de las reglas
-- =====================================================================

LXRF.SEARCH_MS = 5000 -- el cuerpo aparece uno o dos segundos despues de la muerte; pasado esto se lo busca 4 veces por segundo

-- Jugando solo no hay quien lo salve: la muerte es la de siempre.
local function canBeSaved(player)
    return LXRF.ready() and LXRF.isPerson(player) and #LXRF.people() > 1 and RF_Config.get().enabled
end

-- El juego avisa dos veces. En la primera (OnCharacterDeath) todavia tiene el arma en la mano; en la segunda
-- (OnPlayerDeath) ya la solto, pero tambien ya paso por ahi cualquier mod que lo salve de morir, como Extraction. El
-- rescate se abre en la segunda y solo si sigue muerto. El cuerpo aparece despues.
local hands = {}

-- true: es una partida local, el rescate lo abre whenDead.
function LXRF.dying(player)
    if not LXRF.isLocal() then return false end
    if canBeSaved(player) then hands[player:getPlayerNum()] = { player:getPrimaryHandItem(), player:getSecondaryHandItem() } end
    return true
end

function LXRF.whenDead(open)
    if not LXRF.isLocal() then return end
    Events.OnPlayerDeath.Add(function(player)
        if player:isDead() and canBeSaved(player) then open(player) end
    end)
end

function LXRF.opened(incident)
    if not LXRF.isLocal() then return end
    local num = incident.player:getPlayerNum()
    incident.hands, hands[num] = hands[num] or {}, nil
    LXRF.wake()
end

-- Otro mod lo salvo un rato despues: no hay nada que rescatar.
function LXRF.stoodUp(incident, player)
    return LXRF.isLocal() and player == incident.player and not player:isDead()
end

function LXRF.killedByPartner(player)
    local attacker = player:getAttackedBy()
    return attacker ~= nil and attacker ~= player and instanceof(attacker, "IsoPlayer") and LXRF.isPerson(attacker)
end

-- Los libros que tienen paginas. El original recorria todos los items del juego en cada muerte.
local books = nil
function LXRF.books()
    if books then return books end
    books = {}
    local items = getScriptManager():getAllItems()
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        if item:getNumberOfPages() > 0 then books[#books + 1] = item:getFullName() end
    end
    return books
end

-- Lo que otros mods guardan en el personaje. Va antes que las habilidades: subir de nivel les avisa a esos mods.
function LXRF.beforeRestore(player, incident)
    if not LXRF.isLocal() then return end
    local data = player:getModData()
    for key, value in pairs(incident.player:getModData()) do
        if key ~= ReviveFriend.KEY_LIFE and key ~= ReviveFriend.KEY_PLAYER then data[key] = value end
    end
end

local NEAR = 3 -- casillas: si gateo mas lejos, lo que solto queda donde cayo

local function pickUp(player, item)
    local object = item:getWorldItem()
    local square = object and object:getSquare()
    if not square then return player:getInventory():contains(item) end
    if math.abs(square:getX() - player:getX()) > NEAR or math.abs(square:getY() - player:getY()) > NEAR
        or square:getZ() ~= math.floor(player:getZ()) then return false end
    square:transmitRemoveItemFromSquare(object)
    object:removeFromWorld()
    object:removeFromSquare()
    object:setSquare(nil)
    item:setWorldItem(nil)
    player:getInventory():AddItem(item)
    return true
end

-- Al morir se le cae lo que tenia en las manos: vuelve a tenerlo.
function LXRF.afterRestore(player, incident)
    local hands = incident.hands
    ReviveFriend.try("Volver a tomar el arma", function()
        local main, off = hands[1], hands[2]
        if main and pickUp(player, main) then player:setPrimaryHandItem(main) end
        if off and (off == main and player:getPrimaryHandItem() == main or off ~= main and pickUp(player, off)) then
            player:setSecondaryHandItem(off)
        end
    end)
    if LXRF.returned then LXRF.returned(player) end
end
