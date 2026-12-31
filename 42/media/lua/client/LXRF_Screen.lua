--[[
    LX_SPLITSCREEN_GAMEPAD_ReviveFriend - un cartel por jugador, dentro de su mitad de la pantalla.

    El original dibujaba el suyo en el centro de la ventana: en pantalla partida, justo entre los dos. Este solo existe
    mientras hay algo que decir, no se queda con el mouse ni con el mando, y corta el texto para que entre en la mitad.
]]
require "LXRF_Core"
require "ISUI/ISPanel"

local Panel = ISPanel:derive("LXRF_Panel")
local TOP, PAD, GAP, BAR, MOST = 40, 12, 4, 6, 460

local panels = {}

local function wrap(text, font, width)
    local tm = getTextManager()
    if tm:MeasureStringX(font, text) <= width then return { text } end
    local rows, row = {}, ""
    for word in string.gmatch(text, "%S+") do
        local longer = row == "" and word or row .. " " .. word
        if row ~= "" and tm:MeasureStringX(font, longer) > width then
            rows[#rows + 1], row = row, word
        else
            row = longer
        end
    end
    rows[#rows + 1] = row
    return rows
end

function Panel:prerender()
    ISPanel.prerender(self)
    for _, row in ipairs(self.rows) do
        local c = row.color
        if row.bar then
            self:drawRect(PAD, row.y, self.width - PAD * 2, BAR, 0.6, 0.2, 0.2, 0.2)
            self:drawRect(PAD, row.y, (self.width - PAD * 2) * row.bar, BAR, 1, c[1], c[2], c[3])
        else
            self:drawTextCentre(row.text, self.width / 2, row.y, c[1], c[2], c[3], 1, row.font)
        end
    end
end

local function ignore() return false end

local function newPanel(num)
    local panel = ISPanel.new(Panel, 0, 0, 100, 40)
    panel.backgroundColor = { r = 0, g = 0, b = 0, a = 0.75 }
    panel.rows, panel.num = {}, num
    for _, name in ipairs({ "onMouseDown", "onMouseUp", "onMouseMove", "onMouseMoveOutside", "onMouseUpOutside" }) do panel[name] = ignore end
    panel:initialise()
    panel:instantiate()
    panel.javaObject:setConsumeMouseEvents(false)
    panel:addToUIManager()
    return panel
end

-- lines: { { text =, color = { r, g, b }, font = }, { bar = 0..1, color = } }. Se llama unas pocas veces por segundo.
function LXRF.show(num, lines)
    local panel = panels[num]
    if not panel then
        panel = newPanel(num)
        panels[num] = panel
    end
    local width = math.min(MOST, getPlayerScreenWidth(num) - 20)
    local rows, y = {}, PAD
    for _, line in ipairs(lines) do
        if line.bar then
            rows[#rows + 1] = { bar = math.max(0, math.min(1, line.bar)), color = line.color, y = y + 2 }
            y = y + BAR + GAP + 4
        else
            local font = line.font or UIFont.Small
            local step = getTextManager():getFontHeight(font) + 2
            for _, text in ipairs(wrap(line.text, font, width - PAD * 2)) do
                rows[#rows + 1] = { text = text, font = font, color = line.color, y = y }
                y = y + step
            end
            y = y + GAP
        end
    end
    panel.rows = rows
    panel:setWidth(width)
    panel:setHeight(y - GAP + PAD)
    panel:setX(getPlayerScreenLeft(num) + (getPlayerScreenWidth(num) - width) / 2)
    panel:setY(getPlayerScreenTop(num) + TOP)
end

function LXRF.hide(num)
    local panel = panels[num]
    if not panel then return end
    panels[num] = nil
    panel:setVisible(false)
    panel:removeFromUIManager()
end

function LXRF.panel(num) return panels[num] end

-- =====================================================================
-- Mandos
-- =====================================================================

-- El mando de ese jugador, si esta conectado.
function LXRF.pad(num)
    local pad = JoypadState.players[num + 1]
    if pad and pad.controller and pad.id and isJoypadConnected(pad.id) then return pad end
    return nil
end

local LABELS = { A = "A", B = "B", X = "X", Y = "Y", LeftBump = "LB", RightBump = "RB" }

-- Como se llama el boton de una accion con los controles que tenga puestos.
function LXRF.buttonOf(binding)
    local button = binding:getJoypadButton()
    for name, label in pairs(LABELS) do
        if button == JoypadButton[name] then return label end
    end
    return "?"
end

-- Con el menu principal abierto, o alguien creando un personaje, no se toca nada.
function LXRF.menuOpen()
    return MainScreen.instance ~= nil and MainScreen.instance:isReallyVisible() or CoopCharacterCreation.instance ~= nil
end
