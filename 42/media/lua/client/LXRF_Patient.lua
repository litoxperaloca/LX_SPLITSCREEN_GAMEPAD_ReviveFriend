--[[
    LX_SPLITSCREEN_GAMEPAD_ReviveFriend - el que cayo: su cartel, gatear, rendirse y volver.

    Todo es por jugador. El original lo hacia solo para el jugador 1 y con teclado y mouse.
]]
require "LXRF_Core"
require "LXRF_Screen"
require "RF_ClientState"
require "RF_Respawn"
require "RF_PatientPanel" -- envuelve los botones de la pantalla de muerte: lo nuestro va por encima
require "ISUI/ISModalDialog"
require "ISUI/ISPostDeathUI"
require "OptionScreens/CoopCharacterCreation"

local S = RF_ClientState
local WHITE, GREY, GREEN = { 1, 1, 1 }, { 0.7, 0.7, 0.7 }, { 0.55, 0.85, 0.55 }
LXRF.STAGE_COLORS = { GREEN, { 0.95, 0.8, 0.35 }, { 0.95, 0.4, 0.35 }, { 0.6, 0.6, 0.6 } }

local NOTICE_MS = 15000  -- cuanto queda a la vista por que se termino
local ARRIVE_MS = 20000

local returning = {}     -- jugador -> rescate terminado, falta que reaparezca
local arrived = {}       -- jugador -> { player, ready, till }
local notices = {}       -- jugador -> { text, till }
local dialogs = {}       -- jugador -> pregunta abierta

local function mine(num) return RF_Incidents.ofUser("p" .. (num + 1)) end

function LXRF.timeLeft(incident, now) return math.max(0, (incident.deadline - now) / 1000) end

function LXRF.stageOf(incident, now)
    return math.max(incident.worstStage, RF_Rules.stage(LXRF.timeLeft(incident, now), incident.window))
end

function LXRF.treatLeft(incident, now)
    local t = incident.treatment
    return math.max(0, math.ceil((t.startedAt + t.quote.total * 1000 - now) / 1000))
end

-- =====================================================================
-- Gatear
-- =====================================================================

local function held(name) return isKeyDown(getCore():getKey(name)) and 1 or 0 end

-- Hacia donde empuja, en la pantalla: x a la derecha, y hacia abajo.
local function push(num)
    local pad = LXRF.pad(num)
    if pad then return getJoypadMovementAxisX(pad.id), getJoypadMovementAxisY(pad.id) end
    if num == 0 then return held("Right") - held("Left"), held("Backward") - held("Forward") end
    return 0, 0
end

local OCTANT = 0.3827 -- seno de 22,5 grados

-- Arriba en la pantalla es el noroeste del mapa. Devuelve -1, 0 o 1 en cada eje del mapa.
local function toWorld(x, y)
    local wx, wy = x + y, y - x
    local size = math.sqrt(wx * wx + wy * wy)
    if size < 0.2 then return 0, 0 end
    local function step(v) return v / size > OCTANT and 1 or v / size < -OCTANT and -1 or 0 end
    return step(wx), step(wy)
end

-- Segundos que todavia puede gatear en este turno, o nil.
local function crawlLeft(incident, now)
    if incident.treatment then return nil end
    local can, seconds = RF_Rules.crawl((now - incident.openedAt) / 1000, LXRF.timeLeft(incident, now))
    return can and seconds or nil
end

local function crawl(num, incident, now)
    local dx, dy = 0, 0
    if not dialogs[num] and not LXRF.menuOpen() and crawlLeft(incident, now) then dx, dy = toWorld(push(num)) end
    local c = incident.crawl
    if dx == 0 and dy == 0 and not (c and (c.dx ~= 0 or c.dy ~= 0)) then return end
    RF_Incidents.setCrawl(incident, dx, dy)
end

-- =====================================================================
-- Pedidos de ayuda
-- =====================================================================

local CALLS = { { sound = "RF_HelpMe1", at = 3000 }, { sound = "RF_HelpMe2", at = 25000, alone = true } }

local function callForHelp(incident, now)
    local nextCall = incident.lxCall or 1
    local call = CALLS[nextCall]
    if not call or now - incident.openedAt < call.at then return end
    incident.lxCall = nextCall + 1
    if call.alone and incident.treatment then return end
    getWorld():getFreeEmitter(incident.x, incident.y, incident.z):playSoundImpl(call.sound, false, nil)
end

-- =====================================================================
-- El cartel
-- =====================================================================

local function openLines(num, player, incident, now)
    local left, stage = LXRF.timeLeft(incident, now), LXRF.stageOf(incident, now)
    local color = LXRF.STAGE_COLORS[stage]
    local lines = {
        { text = S.text("PanelTime", S.text("Stage" .. stage), tostring(math.ceil(left))), color = color, font = UIFont.Large },
        { bar = left / incident.window, color = color },
    }
    local treatment = incident.treatment
    if treatment then
        lines[3] = { text = S.text("PanelTreating", LXRF.nameOf(treatment.primary), tostring(LXRF.treatLeft(incident, now))), color = WHITE }
    elseif LXRF.someoneStanding(player) then
        lines[3] = { text = S.text("PanelWait"), color = WHITE }
    else
        lines[3] = { text = getText("UI_LXRF_nobody_standing"), color = WHITE }
    end
    local seconds = crawlLeft(incident, now)
    if seconds then
        local key = LXRF.pad(num) and "UI_LXRF_crawl_pad" or "UI_LXRF_crawl_keys"
        lines[4] = { text = getText(key, tostring(math.ceil(seconds))), color = GREEN }
    else
        lines[4] = { text = S.text("PanelStay"), color = GREY }
    end
    return lines
end

-- Que decirle a ese jugador muerto, o nil.
local function linesFor(num, player, now)
    if returning[num] then
        local wait = returning[num].lxNeedsPad and getText("UI_LXRF_needs_pad") or S.text("Coming")
        return { { text = wait, color = WHITE, font = UIFont.Medium } }
    end
    local incident = mine(num)
    if incident and incident.state == "OPEN" then return openLines(num, player, incident, now) end
    local notice = notices[num]
    return notice and { { text = notice.text, color = { 0.8, 0.8, 0.8 }, font = UIFont.Medium } } or nil
end

-- =====================================================================
-- Rendirse
-- =====================================================================

local function closeDialog(num)
    local dialog = dialogs[num]
    dialogs[num] = nil
    if dialog then dialog:destroy() end
end

-- Con mando se confirma con Y: la pantalla de muerte usa A, y repetir el boton no puede terminar un rescate.
local function askToGiveUp(num, after)
    if dialogs[num] then return end
    local text = getText("UI_LXRF_give_up")
    local w, h = ISModalDialog.CalcSize(300, 120, text)
    local dialog = ISModalDialog:new(getPlayerScreenLeft(num) + (getPlayerScreenWidth(num) - w) / 2,
        getPlayerScreenTop(num) + (getPlayerScreenHeight(num) - h) / 2, w, h, text, true, nil, function(_, button)
            dialogs[num] = nil
            if button.internal == "YES" then after() end
        end, num)
    dialog.onGainJoypadFocus = function(self, joypadData)
        ISPanelJoypad.onGainJoypadFocus(self, joypadData)
        self:setISButtonForY(self.yes)
        self:setISButtonForB(self.no)
        self.joypadButtons = {}
    end
    dialog:initialise()
    dialog:addToUIManager()
    dialog:setAlwaysOnTop(true)
    dialog:bringToTop()
    dialogs[num] = dialog
    local pad = JoypadState.players[num + 1]
    if pad then
        dialog.prevFocus = pad.focus
        setJoypadFocus(num, dialog)
    end
end

local deathRespawn = ISPostDeathUI.onRespawn
function ISPostDeathUI:onRespawn(...)
    local num = self.playerIndex
    if not LXRF.isLocal() or not LXRF.isAwake() then return deathRespawn(self, ...) end
    if returning[num] then return end -- ya esta volviendo
    local args = { ... }
    local function go()
        if returning[num] then return end
        local incident = mine(num)
        if incident then RF_Incidents.close(incident, "gaveup") end
        notices[num] = nil
        LXRF.hide(num)
        deathRespawn(self, args[1], args[2], args[3])
    end
    if mine(num) and LXRF.someoneStanding(getSpecificPlayer(num)) then askToGiveUp(num, go) else go() end
end

-- =====================================================================
-- Volver
-- =====================================================================

-- El respawn del propio juego, sin las pantallas de crear personaje y con la misma persona.
local function respawn(num, incident)
    local player, world = getSpecificPlayer(num), getWorld()
    local desc = player:getDescriptor()
    desc:getHumanVisual():copyFrom(player:getHumanVisual())
    desc:getHumanVisual():getBodyVisuals():clear() -- las heridas se dibujan de nuevo segun como quede
    desc:getWornItems():clear()                    -- la ropa sale del cuerpo
    world:setLuaPlayerDesc(desc)
    world:getLuaTraits():clear()
    local traits = player:getCharacterTraits():getKnownTraits()
    for i = 0, traits:size() - 1 do world:addLuaTrait(traits:get(i)) end
    world:setLuaPosX(math.floor(incident.x))
    world:setLuaPosY(math.floor(incident.y))
    world:setLuaPosZ(math.floor(incident.z))
    local function nothing() end
    local pad = LXRF.pad(num)
    CoopCharacterCreation.accept({
        playerIndex = num, joypadData = pad, joypadIndex = pad and pad.id,
        accept1 = function() return true end, initPlayer = nothing, removeFromUIManager = nothing,
    })
end

-- true mientras falte algo.
local function comeBack(num, incident, now)
    if incident.state ~= "RETURNING" then
        returning[num] = nil
        return false
    end
    if LXRF.menuOpen() then return true end
    -- Sin mando el juego lo haria volver como jugador 1: se lo espera, y el tiempo para volver no corre.
    incident.lxNeedsPad = num > 0 and LXRF.pad(num) == nil
    if incident.lxNeedsPad then
        incident.returnBy = now + 30000
        return true
    end
    returning[num] = nil
    closeDialog(num)
    LXRF.hide(num)
    incident.token, incident.accepted = nil, true
    respawn(num, incident)
    return false
end

function LXRF.on.respawn(player)
    local num = player:getPlayerNum()
    returning[num] = mine(num)
end

-- Ya tiene todo puesto; falta que el juego lo meta en el mundo.
function LXRF.returned(player)
    arrived[player:getPlayerNum()] = { player = player, till = LXRF.now() + ARRIVE_MS }
end

Events.OnCreatePlayer.Add(function(num, player)
    local a = arrived[num]
    if a and a.player == player then a.ready = true end
end)

local function welcome(num, a)
    a.player:resetModelNextFrame()
    triggerEvent("OnClothingUpdated", a.player)
    local hours = RF_Store.recoveryLeft(LXRF.key(a.player))
    if hours > 0 then
        HaloTextHelper.addText(a.player, S.text("Recovery", tostring(math.ceil(hours))))
    else
        HaloTextHelper.addGoodText(a.player, S.text("Safe"))
    end
end

-- Se cerro un rescate, o esa muerte no lo permitia.
function LXRF.on.closed(player, args)
    local num = player:getPlayerNum()
    if args.name == LXRF.key(player) then
        notices[num] = { text = S.reasonText(args.reason), till = LXRF.now() + NOTICE_MS }
        LXRF.wake()
    elseif args.reason ~= "gaveup" and args.reason ~= "respawned" and args.reason ~= "disabled" then
        HaloTextHelper.addBadText(player, S.text("Lost", LXRF.nameOf(args.name)))
    end
end

-- =====================================================================
-- Un solo recorrido
-- =====================================================================

local PANEL_MS = 250
local nextPanel = 0

LXRF.whileOpen(function(now)
    local stay, draw = false, now >= nextPanel
    if draw then nextPanel = now + PANEL_MS end
    for num = 0, getNumActivePlayers() - 1 do
        local player, incident = getSpecificPlayer(num), mine(num)
        if incident and incident.state == "OPEN" then
            crawl(num, incident, now)
            callForHelp(incident, now)
        end
        if returning[num] then stay = comeBack(num, returning[num], now) or stay end
        local a = arrived[num]
        if a then
            if a.ready then welcome(num, a) end
            if a.ready or now > a.till then arrived[num] = nil else stay = true end
        end
        local notice = notices[num]
        if notice and (now > notice.till or not player or not player:isDead()) then notices[num], notice = nil, nil end
        stay = stay or notice ~= nil
        if draw and player and player:isDead() and not LXRF.menuOpen() then
            local lines = linesFor(num, player, now)
            if lines then LXRF.show(num, lines) else LXRF.hide(num) end
        end
    end
    return stay
end)

LXRF.onRest[#LXRF.onRest + 1] = function()
    nextPanel = 0
    for num = 0, 3 do LXRF.hide(num) end
end
