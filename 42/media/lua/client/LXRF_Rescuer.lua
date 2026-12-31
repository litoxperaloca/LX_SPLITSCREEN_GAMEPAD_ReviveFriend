--[[
    LX_SPLITSCREEN_GAMEPAD_ReviveFriend - el que rescata: aviso en su mitad, boton directo y menu.

    Con mando, al lado del cuerpo, el boton de interactuar (A) usa el mejor tratamiento que pueda. El menu de opciones (X,
    o clic derecho) muestra los tres. Lo que el original explicaba en tooltips va escrito en la opcion: en pantalla
    partida y con mando los tooltips no sirven.
]]
require "LXRF_Core"
require "LXRF_Screen"
require "RF_ClientState"
require "ISUI/ISButtonPrompt"
require "ISUI/ISContextMenu"
require "TimedActions/RFCheckPulseAction"
require "TimedActions/RFTreatAction"

local S = RF_ClientState
local WHITE, GREY, GREEN = { 1, 1, 1 }, { 0.7, 0.7, 0.7 }, { 0.55, 0.85, 0.55 }

-- =====================================================================
-- Curar
-- =====================================================================

-- La accion del original le pide el inicio y el corte al servidor; aca se avisan directo.
LXRF_TreatAction = RFTreatAction:derive("LXRF_TreatAction")

function LXRF_TreatAction:isValid()
    return self.incident.state == "OPEN" and ReviveFriend.isOnGround(self.incident.body)
end

function LXRF_TreatAction:create()
    -- Recien al empezar: caminar y tomar el pulso lleva tiempo, y el estado puede haber empeorado.
    self.body = self.incident.body
    self.maxTime = self:getDuration()
    ISBaseTimedAction.create(self)
end

function LXRF_TreatAction:start()
    RFTreatAction.start(self)
    RF_Incidents.startTreatment(self.character, self.body, self.tier)
end

function LXRF_TreatAction:stop()
    RF_Incidents.stopTreatment(self.character)
    ISBaseTimedAction.stop(self)
end

-- En el juego una accion avanza 48 por segundo.
function LXRF_TreatAction:getDuration()
    if not self.body then return 1 end
    return math.max(1, math.ceil(RF_Incidents.quoteSeconds(self.character, self.body, self.tier) * 48))
end

function LXRF_TreatAction:new(character, incident, tier)
    local o = ISBaseTimedAction.new(self, character)
    o.incident, o.body, o.tier = incident, incident.body, tier
    o.maxTime = 1 -- se calcula al empezar
    o.forceProgressBar = true
    return o
end

local function needsPulse(player, incident)
    return RF_Config.get().pulseCheck and not incident.checked[LXRF.key(player)]
end

function LXRF.treat(player, incident, tier)
    local square = incident.body and incident.body:getSquare()
    if incident.state ~= "OPEN" or not square or not luautils.walkAdj(player, square) then return end
    if needsPulse(player, incident) then ISTimedActionQueue.add(RFCheckPulseAction:new(player, incident.body)) end
    ISTimedActionQueue.add(LXRF_TreatAction:new(player, incident, tier))
end

-- =====================================================================
-- Que se puede hacer
-- =====================================================================

-- Los tratamientos permitidos, del mejor al peor, con lo que le falta a cada uno (nil si se puede).
function LXRF.options(player, incident, now)
    local cfg, skill = RF_Config.get(), player:getPerkLevel(Perks.Doctor)
    local stage = math.min(LXRF.stageOf(incident, now), 3)
    local left = LXRF.timeLeft(incident, now) - (needsPulse(player, incident) and cfg.pulseSeconds or 0)
    local list = {}
    for i = #ReviveFriend.TIERS, 1, -1 do
        local tier = ReviveFriend.TIERS[i]
        local t = cfg.tiers[tier]
        if t.enabled then
            local quote = RF_Rules.quote(cfg, tier, skill, stage)
            local o = { tier = tier, quote = quote, cost = t.cost, firstAid = t.firstAid, skill = skill,
                have = #RF_Eligibility.supplies(player, tier) }
            o.missing = o.have < t.cost and "supplies" or skill < t.firstAid and "skill" or quote.total >= left and "toolate" or nil
            list[#list + 1] = o
        end
    end
    return list
end

local function bestOf(options)
    for _, o in ipairs(options) do
        if not o.missing then return o end
    end
    return nil
end

local function itemName(tier) return getItemNameFromFullType(ReviveFriend.ITEMS[tier]) end

-- Por que no puede: lo que esta mas cerca de resolver.
local function whyNot(options)
    local names = {}
    for _, o in ipairs(options) do
        if o.missing == "toolate" then return S.text("Tip_toolate") end
        if o.missing == "skill" then return S.text("Tip_firstaid", tostring(o.firstAid), tostring(o.skill)) end
        names[#names + 1] = o.cost .. " x " .. itemName(o.tier)
    end
    if #names == 0 then return S.text("Reason_tier") end
    return getText("UI_LXRF_need", table.concat(names, " / "))
end

-- El rescate de otro que tiene al lado.
local function besides(player)
    for _, incident in pairs(RF_Incidents.all()) do
        if incident.player ~= player and incident.state == "OPEN" and ReviveFriend.isOnGround(incident.body)
            and RF_Eligibility.isBeside(player, incident.body) then return incident end
    end
    return nil
end

local function canHelp(player)
    return player ~= nil and not player:isDead() and not player:isAsleep() and not player:getVehicle()
end

-- =====================================================================
-- El boton de interactuar
-- =====================================================================

local reach = {} -- jugador -> { incident, best } si esta al lado y puede

local function onPress(prompt, player, incident)
    local r = reach[player:getPlayerNum()]
    if not r or r.incident ~= incident or not canHelp(player) then return end
    local best = bestOf(LXRF.options(player, incident, LXRF.now()))
    if best then LXRF.treat(player, incident, best.tier) end
end

-- El juego rehace las ayudas de todos los botones en cada cuadro: el gancho esta puesto solo mientras hay un rescate.
local before = nil
local function withRescue(self, binding, dir)
    before(self, binding, dir)
    local r = reach[self.player]
    if r and not getCell():getDrag(self.player) then
        self:setButtonBindingPrompt(CharacterJoypadButtonBinding.Interact, r.text, onPress, r.player, r.incident)
    end
end

LXRF.onWake[#LXRF.onWake + 1] = function()
    if ISButtonPrompt.getBestButtonBindingAction == withRescue then return end
    before = ISButtonPrompt.getBestButtonBindingAction
    ISButtonPrompt.getBestButtonBindingAction = withRescue
end

LXRF.onRest[#LXRF.onRest + 1] = function()
    reach = {}
    -- Si otro mod se engancho despues, queda debajo sin hacer nada.
    if ISButtonPrompt.getBestButtonBindingAction == withRescue then ISButtonPrompt.getBestButtonBindingAction = before end
end

-- =====================================================================
-- El aviso en su mitad
-- =====================================================================

local FAR = 60 -- casillas: mas lejos no se le avisa donde esta

local function nearest(player)
    local best, gap = nil, FAR
    for _, incident in pairs(RF_Incidents.all()) do
        if incident.player ~= player and incident.state == "OPEN" then
            local d = math.max(math.abs(incident.x - player:getX()), math.abs(incident.y - player:getY()))
            if d < gap then best, gap = incident, d end
        end
    end
    return best, gap
end

local function linesFor(num, player, now)
    local incident, gap = nearest(player)
    if not incident then return nil end
    local name, treatment = LXRF.nameOf(incident.username), incident.treatment
    local color = LXRF.STAGE_COLORS[LXRF.stageOf(incident, now)]
    local lines = { { text = getText("UI_LXRF_down", name, tostring(math.ceil(LXRF.timeLeft(incident, now)))), color = color, font = UIFont.Medium } }
    if treatment then
        local mine = treatment.primary == LXRF.key(player)
        lines[2] = { text = mine and getText("UI_LXRF_treating", tostring(LXRF.treatLeft(incident, now)))
            or S.text("Treating", LXRF.nameOf(treatment.primary)), color = GREEN }
        return lines
    end
    local beside = canHelp(player) and besides(player) == incident
    local options = LXRF.options(player, incident, now)
    local best = bestOf(options)
    if not best then
        lines[2] = { text = whyNot(options), color = LXRF.STAGE_COLORS[3] }
    elseif beside then
        reach[num] = { player = player, incident = incident, text = getText("UI_LXRF_revive", name) }
        local how = LXRF.pad(num) and getText("UI_LXRF_press", LXRF.buttonOf(CharacterJoypadButtonBinding.Interact),
            LXRF.buttonOf(CharacterJoypadButtonBinding.InteractOptions)) or getText("UI_LXRF_click")
        lines[2] = { text = how, color = WHITE }
        lines[3] = { text = S.text("Tier_" .. best.tier, tostring(math.ceil(best.quote.total))), color = GREY }
    else
        lines[2] = { text = getText("UI_LXRF_go", tostring(math.floor(gap + 0.5))), color = WHITE }
    end
    return lines
end

local LOOK_MS = 400
local nextLook = 0

LXRF.whileOpen(function(now)
    if now < nextLook then return end
    nextLook = now + LOOK_MS
    for num = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(num)
        reach[num] = nil
        if player and not player:isDead() and not LXRF.menuOpen() then
            local lines = linesFor(num, player, now)
            if lines then LXRF.show(num, lines) else LXRF.hide(num) end
        end
    end
end)

LXRF.onRest[#LXRF.onRest + 1] = function() nextLook = 0 end

-- =====================================================================
-- El menu de opciones
-- =====================================================================

local function clicked(incident, worldobjects)
    local body = incident.body
    for _, object in ipairs(worldobjects) do
        local square = object:getSquare()
        if square and square:getZ() == math.floor(body:getZ()) and math.abs(square:getX() + 0.5 - body:getX()) < 1.6
            and math.abs(square:getY() + 0.5 - body:getY()) < 1.6 then return true end
    end
    return false
end

local function wanted(player, worldobjects)
    local beside = besides(player)
    if beside then return beside end
    for _, incident in pairs(RF_Incidents.all()) do
        if incident.player ~= player and incident.state == "OPEN" and ReviveFriend.isOnGround(incident.body)
            and clicked(incident, worldobjects) then return incident end
    end
    return nil
end

local function optionText(o)
    local text = S.text("Tier_" .. o.tier, tostring(math.ceil(o.quote.total))) .. " - "
        .. getText("UI_LXRF_have", tostring(o.have), tostring(o.cost), itemName(o.tier))
    if o.missing == "skill" then text = text .. " - " .. S.text("Tip_firstaid", tostring(o.firstAid), tostring(o.skill)) end
    if o.missing == "toolate" then text = text .. " - " .. S.text("Tip_toolate") end
    return text .. " - " .. getText("UI_LXRF_health", tostring(o.quote.ceiling))
end

Events.OnFillWorldObjectContextMenu.Add(function(num, context, worldobjects, test)
    if not LXRF.isAwake() then return end
    local player = getSpecificPlayer(num)
    if not canHelp(player) then return end
    local incident = wanted(player, worldobjects)
    if not incident then return end
    if test then return ISWorldObjectContextMenu.setTest() end
    local parent = context:addOptionOnTop(getText("ContextMenu_ReviveFriend_Rescue", LXRF.nameOf(incident.username)), nil, nil)
    local menu = ISContextMenu:getNew(context)
    context:addSubMenu(parent, menu)
    if incident.treatment then
        menu:addOption(S.text("Treating", LXRF.nameOf(incident.treatment.primary)), nil, nil).notAvailable = true
        return
    end
    for _, o in ipairs(LXRF.options(player, incident, LXRF.now())) do
        local option = menu:addOption(optionText(o), player, LXRF.treat, incident, o.tier)
        option.notAvailable = o.missing ~= nil
    end
end)

-- =====================================================================
-- Respuestas de las reglas
-- =====================================================================

function LXRF.on.refused(player, args)
    ISTimedActionQueue.clear(player)
    HaloTextHelper.addBadText(player, S.rescuerReason(args.reason))
end

function LXRF.on.pulse(player, args)
    local text = args.reason and S.rescuerReason(args.reason) or S.text("Stage" .. args.stage)
    if args.stage >= 4 then HaloTextHelper.addBadText(player, text) else HaloTextHelper.addText(player, text) end
end

function LXRF.on.done(player, args)
    HaloTextHelper.addGoodText(player, S.text("Done", LXRF.nameOf(args.name)))
end
