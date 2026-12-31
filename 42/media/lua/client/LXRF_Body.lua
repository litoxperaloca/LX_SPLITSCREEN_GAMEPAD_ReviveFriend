--[[
    LX_SPLITSCREEN_GAMEPAD_ReviveFriend - como se ve el cuerpo mientras gatea.

    Un cuerpo es una imagen quieta: mientras se mueve se dibuja encima un modelo animado (la animacion es del original).
    El modelo es parte de la interfaz, asi que hace falta uno por mitad y no lo corta el borde. Donde quedaria mal (a
    oscuras, tapado por algo, pisando la otra mitad) se ve el cuerpo; y como el cuerpo se muestra o se esconde para
    todos a la vez, alcanza con que uno lo necesite.
]]
require "LXRF_Core"
require "LXRF_Screen"
require "ISUI/ISUI3DModel"

local STEP_MS = 250       -- cada cuanto lo mueven las reglas
local LOST_MS = 1500
local SIZE, GROUND = 131, 0.9 -- alto en pixeles sin zoom, y donde queda el piso
local LIGHT, NEAR = 0.45, 30

local views = {} -- rescate -> { x, y, fromX, fromY, at, moving, models, plain }

local FACING = {
    [-1] = { [-1] = "NW", [0] = "W", [1] = "SW" },
    [0] = { [-1] = "N", [1] = "S" },
    [1] = { [-1] = "NE", [0] = "E", [1] = "SE" },
}

local function looksOf(body)
    local desc = SurvivorFactory.CreateSurvivor(SurvivorType.Neutral, body:isFemale())
    desc:setFemale(body:isFemale())
    desc:getHumanVisual():copyFrom(body:getHumanVisual())
    desc:getWornItems():clear()
    local worn = body:getWornItems()
    for i = 0, worn:size() - 1 do desc:setWornItem(worn:get(i):getLocation(), worn:get(i):getItem()) end
    return desc
end

local function ignore() return false end

local function newModel(body)
    local model = ISUI3DModel:new(0, 0, SIZE, SIZE)
    for _, name in ipairs({ "onMouseDown", "onMouseUp", "onMouseMove", "onMouseMoveOutside", "onMouseUpOutside" }) do model[name] = ignore end
    model:initialise()
    model:instantiate()
    model.javaObject:setConsumeMouseEvents(false)
    model:setAnimSetName("rf-crawl")
    model:setState("crawl")
    model:setIsometric(true)
    model:setSurvivorDesc(looksOf(body))
    model:addToUIManager()
    model:backMost()
    return model
end

local function dropModels(view, body)
    local any = false
    for num, model in pairs(view.models) do
        model:setVisible(false)
        model:removeFromUIManager()
        any = true
    end
    view.models = {}
    if any and body then body:setDoRender(true) end
end

-- Algo adelante lo tapa. Las paredes de la habitacion donde esta el que mira no cuentan: el juego las recorta.
local function isCovered(square, player)
    local own = player:getCurrentSquare()
    local together = own and square:getRoom() ~= nil and own:getRoom() == square:getRoom()
    for i = 0, 3 do
        for _, step in ipairs({ { i, i }, { i + 1, i }, { i, i + 1 } }) do
            local front = getSquare(square:getX() + step[1], square:getY() + step[2], square:getZ())
            if front and front ~= square then
                if front:HasTree() or front:isVehicleIntersecting() then return true end
                if not together and (front:has(IsoFlagType.collideN) or front:has(IsoFlagType.collideW)) then return true end
            end
        end
    end
    return false
end

-- Quienes lo estan viendo, o nil si alguno necesita el cuerpo de verdad. Se mira una vez por paso.
local function watchers(incident, square)
    local list = {}
    for _, player in ipairs(LXRF.people()) do
        local num, own = player:getPlayerNum(), player == incident.player
        local close = math.abs(player:getX() - square:getX()) <= NEAR and math.abs(player:getY() - square:getY()) <= NEAR
        if own or (close and square:isCouldSee(num)) then
            if square:getLightLevel(num) < LIGHT or isCovered(square, player) then return nil end
            list[#list + 1] = num
        end
    end
    return list
end

local function place(view, num, model, z)
    local size = SIZE / getCore():getZoom(num)
    local x = isoToScreenX(num, view.shownX, view.shownY, z) - size / 2
    local y = isoToScreenY(num, view.shownX, view.shownY, z) - size * GROUND
    local left, top = getPlayerScreenLeft(num), getPlayerScreenTop(num)
    if x < left or y < top or x + size > left + getPlayerScreenWidth(num) or y + size > top + getPlayerScreenHeight(num) then return false end
    model:setWidth(size)
    model:setHeight(size)
    model:setX(x)
    model:setY(y)
    model:setDirection(IsoDirections[view.facing])
    return true
end

local function draw(view, incident, body)
    if view.plain or LXRF.menuOpen() then return dropModels(view, body) end
    for num, model in pairs(view.models) do
        local still = false
        for _, n in ipairs(view.watchers) do still = still or n == num end
        if not still then
            model:setVisible(false)
            model:removeFromUIManager()
            view.models[num] = nil
        end
    end
    for _, num in ipairs(view.watchers) do
        if not view.models[num] then
            view.models[num] = newModel(body)
            body:setDoRender(false)
        end
        if not place(view, num, view.models[num], body:getZ()) then
            view.plain = true -- hasta el proximo paso
            return dropModels(view, body)
        end
    end
end

-- La camara sigue al jugador: el que cayo va con su cuerpo.
local function follow(view, player)
    player:setX(view.shownX) player:setY(view.shownY)
    player:setLastX(view.shownX) player:setLastY(view.shownY)
end

-- Las reglas ya movieron el cuerpo.
function LXRF.crawled(incident, moving)
    local body, crawl, now = incident.body, incident.crawl, LXRF.now()
    local view = views[incident]
    if not view then
        view = { models = {}, shownX = incident.player:getX(), shownY = incident.player:getY() }
        views[incident] = view
    end
    view.fromX, view.fromY = view.shownX, view.shownY
    view.x, view.y, view.at, view.moving = body:getX(), body:getY(), now, moving
    view.facing = FACING[crawl.faceX][crawl.faceY]
    view.watchers = moving and body:getSquare() and watchers(incident, body:getSquare()) or nil
    view.plain = view.watchers == nil
end

LXRF.whileOpen(function(now)
    local stay = false
    for incident, view in pairs(views) do
        local body = ReviveFriend.isOnGround(incident.body) and incident.body or nil
        local moving = view.moving and now - view.at < LOST_MS and incident.state == "OPEN"
        local part = math.min(1, (now - view.at) / STEP_MS)
        view.shownX = view.fromX + (view.x - view.fromX) * part
        view.shownY = view.fromY + (view.y - view.fromY) * part
        if incident.player:isDead() and getSpecificPlayer(incident.player:getPlayerNum()) == incident.player then follow(view, incident.player) end
        if body and moving then draw(view, incident, body) else dropModels(view, body or incident.body) end
        if moving or part < 1 then stay = true else views[incident] = nil end
    end
    return stay
end)
