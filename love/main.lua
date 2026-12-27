math.randomseed(os.time())
local debug_mode = false
local lldebugger_enabled = os.getenv("LOCAL_LUA_DEBUGGER_VSCODE") == "1"
if lldebugger_enabled or os.getenv("ABACUS_2_DEBUG") == "1" then
  if lldebugger_enabled then require("lldebugger").start() end
  debug_mode = true
end
GLOBAL = { FFT = {}, sample = {}, transient = {}, beat = {}, font = {}, camera = {} }
---@diagnostic disable-next-line: deprecated
local unpack = table.unpack or unpack
GLOBAL.FFT.size = 1024
GLOBAL.FFT.result = {}
GLOBAL.base_amplitude = 10
GLOBAL.amplitude = 10
GLOBAL.touch = 0
local touch_boost = 20
GLOBAL.sample.peak = 0
GLOBAL.sample.low_energy = 0
GLOBAL.kick_detection_enabled = false
GLOBAL.kick_color_enabled = false
GLOBAL.kick_screen_enabled = false
GLOBAL.kick_bump_enabled = true
GLOBAL.kick_active = false
GLOBAL.camera.text = "RESEARCH"

-- random value between 0 and 1 that changes on each kick detection
GLOBAL.bump = 1
GLOBAL.bump_triggered = false

local default_kick_sensitivity = 3
GLOBAL.kick_sensitivity = default_kick_sensitivity
GLOBAL.transient.threshold = 1
GLOBAL.transient.triggered = false
GLOBAL.beat.tempo = 120
GLOBAL.beat.division = 4
GLOBAL.beat.triggered = false
GLOBAL.beat.playing = false
GLOBAL.sample.buffer = {}
GLOBAL.sample.buffer_count = 0
GLOBAL.recording = false

local pd = require("pd")

local colors = require("colors")
local lights = require("lights")

local screens = {
    status = require("screens.status"),
    bars = require("screens.bars"),
    spec = require("screens.spec"),
    osc = require("screens.osc"),
    boxes = require("screens.boxes"),
    stripes = require("screens.stripes"),
    squiggle = require("screens.squiggle"),
    camera = require("screens.camera")
    -- kick = require("screens.kick")
}
local current_screen = screens.status
local splash = require("splash")

local screen_keys = {}
for k in pairs(screens) do
    table.insert(screen_keys, k)
end


local canvas
---@diagnostic disable-next-line: duplicate-set-field
function love.resize()
    canvas = love.graphics.newCanvas(GLOBAL.screen_width, GLOBAL.screen_height)
    GLOBAL.screen_width, GLOBAL.screen_height = love.graphics.getDimensions()
    love.mouse.setVisible(false)
    GLOBAL.font = love.graphics.newFont("screens/assets/AlteHaasGroteskBold.ttf", GLOBAL.screen_width/18)
    love.graphics.setFont(GLOBAL.font)
end
love.resize()
print(GLOBAL.screen_width)
local color_shader = love.graphics.newShader [[
        uniform vec4 color_A;
        uniform vec4 color_B;
        vec4 effect(vec4 color, Image texture, vec2 texture_coords, vec2 pixel_coords)
        {
            vec4 texturecolor = Texel(texture, texture_coords);
            float lum = texturecolor.r;
            vec4 mapped = mix(color_B, color_A, lum);
            return mapped * color;
        }
    ]]

local color_A = colors.white
local color_B = colors.black
local function update_colors()
    color_shader:sendColor("color_A", color_A)
    color_shader:sendColor("color_B", color_B)
end
update_colors()

local time_since_beat = 0
local time_per_beat = 0
local function set_tempo(new_tempo)
    GLOBAL.beat.triggered = true
    time_since_beat = 0
    time_per_beat = GLOBAL.beat.tempo/60/GLOBAL.beat.division
end
set_tempo()

local kick_release = 0.500
local active_kick = 0
local prev_loudness_low = 0
local kick_lo, kick_hi = 1, 4
local flux_size = 43
local flux_history = {}
local flux_index = 0
local flux_sum = 0
local min_flux = 0.01

local function kick()
    -- print("kick!")
    GLOBAL.kick_active = true
    active_kick = kick_release

    if GLOBAL.kick_color_enabled then
        color_A = colors.random_color()
        color_B = colors.get_invert(color_A)
        update_colors()
    end

    if GLOBAL.kick_bump_enabled then
        GLOBAL.bump = math.random()
        GLOBAL.bump_triggered = true
    end
    if GLOBAL.kick_screen_enabled then
        local randomIndex = math.random(1, #screen_keys)
        current_screen = screens[screen_keys[randomIndex]]
    end
end


local function low_energy()
    local sum = 0
    local result = GLOBAL.FFT.result
    for i = kick_lo, kick_hi do
        sum = sum + (result[i] or 0)
    end
    return sum / (kick_hi - kick_lo + 1)
end

local function detect_kick(dt)
    local flux = math.max(0, GLOBAL.sample.low_energy - prev_loudness_low)
    prev_loudness_low = GLOBAL.sample.low_energy

    local count = #flux_history
    local mean = count > 0 and flux_sum / count or 0

    if active_kick > 0 then
        active_kick = active_kick - dt
    elseif flux > min_flux and flux > mean * GLOBAL.kick_sensitivity then
        kick()
    end

    flux_index = flux_index % flux_size + 1
    flux_sum = flux_sum - (flux_history[flux_index] or 0) + flux
    flux_history[flux_index] = flux
end


local sure = false
local keys_pressed = {}
---@diagnostic disable-next-line: duplicate-set-field
function love.update(dt)
    if splash then
        local source = splash.update(dt)
        if not source then return end
        GLOBAL.camera.source = source
        splash = nil
    end
    sure = false
    keys_pressed = {}
    GLOBAL.bump_triggered = false
    -- if GLOBAL.beat.triggered then
    --     GLOBAL.beat.triggered = false
    -- end
    -- if GLOBAL.transient.triggered then
    --     GLOBAL.beat.triggered = false
    -- end
    -- time_since_beat = time_since_beat + dt
    -- if time_since_beat >= time_per_beat then
    --     GLOBAL.beat.triggered = true
    --     time_since_beat = time_since_beat - time_per_beat
    -- end
    pd.update(dt)
    GLOBAL.amplitude = GLOBAL.base_amplitude * touch_boost ^ GLOBAL.touch

    GLOBAL.kick_active = false
    GLOBAL.sample.low_energy = low_energy()
    -- testing out kick detection
    if GLOBAL.kick_detection_enabled then
        detect_kick(dt)
    end

    if love.timer.getTime() % 5 < dt then
        local gc_count = collectgarbage()
        if debug_mode then print("collecting garbage:", gc_count) end
    end
end

local function bool_to_string(bool)
    if bool then
        return "true"
    else
        return "false"
    end
end

---@diagnostic disable-next-line: duplicate-set-field
function love.draw()
    if splash then return splash.draw() end
    love.graphics.setCanvas(canvas)
        love.graphics.clear(0, 0, 0, 1)
        current_screen.draw()
    love.graphics.setCanvas()
    love.graphics.setShader(color_shader)
    love.graphics.draw(canvas)
    love.graphics.setShader()
    if debug_mode then
        love.graphics.print(tostring("FOR RESEARCH PURPOSES ONLY. HW H.264 DECODING: "..(GLOBAL.hw and "YAP" or "NOP") .. (GLOBAL.recording and " REC" or "").." AMPLITUDE: "..GLOBAL.amplitude.." LOW ENERGY: "..GLOBAL.sample.low_energy.." KICK SENSITITVITY: "..GLOBAL.kick_sensitivity.." FPS: "..love.timer.getFPS()), 0, 0, 0, 0.1)
    end
end

local keymap = {
    ["shift"] = function ()
        sure = true
    end,
    ["escape"] = function ()
        love.event.quit()
    end,
    ["up"] = function ()
        GLOBAL.kick_sensitivity = GLOBAL.kick_sensitivity*2
    end,
    ["down"] = function ()
        GLOBAL.kick_sensitivity = GLOBAL.kick_sensitivity/2
    end,
    ["."] = function ()
        GLOBAL.base_amplitude = GLOBAL.base_amplitude*2
    end,
    [","] = function ()
        GLOBAL.base_amplitude = GLOBAL.base_amplitude/2
    end,
    ["0"] = function ()
        current_screen = screens.status
    end,
    ["1"] = function ()
        current_screen = screens.osc
    end,
    ["2"] = function ()
        current_screen = screens.spec
    end,
    ["3"] = function ()
        current_screen = screens.bars
    end,
    ["4"] = function ()
        current_screen = screens.boxes
    end,
    ["5"] = function ()
        current_screen = screens.stripes
    end,
    ["6"] = function ()
        current_screen = screens.camera
    end,
    ["r"] = function ()
        pd.record(not GLOBAL.recording)
    end,
    ["s"] = function ()
        GLOBAL.kick_screen_enabled = not GLOBAL.kick_screen_enabled
    end,
    ["c"] = function ()
        GLOBAL.kick_color_enabled = not GLOBAL.kick_color_enabled
    end,
    ["b"] = function ()
        GLOBAL.kick_bump_enabled = not GLOBAL.kick_bump_enabled
    end,
    ["a"] = function ()
        GLOBAL.kick_bump_enabled = true
        GLOBAL.kick_color_enabled = true
        GLOBAL.kick_screen_enabled = true
    end,
    ["o"] = function ()
        GLOBAL.kick_bump_enabled = false
        GLOBAL.kick_color_enabled = false
        GLOBAL.kick_screen_enabled = false
    end,
    ["i"] = function ()
        color_A = colors.get_invert(color_A)
        color_B = colors.get_invert(color_B)
        update_colors()
    end,
    ["w"] = function ()
        color_A = colors.white
        color_B = colors.black
        update_colors()
    end,
    ["k"] = function ()
        GLOBAL.kick_detection_enabled = not GLOBAL.kick_detection_enabled
    end,
    ["space"] = function ()
        kick()
    end,
    ["/"] = function ()
        GLOBAL.kick_sensitivity = default_kick_sensitivity
    end
}

local screen_order = { screens.status, screens.osc, screens.spec, screens.bars,
    screens.boxes, screens.stripes, screens.camera, screens.squiggle }
local beats_per_speed = { 1, 2, 4, 8, 16 }
local screen_speed, color_speed = 0, 0

--- decimal knobs
local knobs = {
    { name = "SCR", min = 0, max = 127, default = 0, step = 16, set = function (v)
        current_screen = screen_order[math.floor(v * #screen_order / 128) + 1]
    end },
    { name = "RDS", min = 0, max = #beats_per_speed, default = 0, step = 1, set = function (v)
        screen_speed = v
    end },
    { name = "RDC", min = 0, max = #beats_per_speed, default = 0, step = 1, set = function (v)
        color_speed = v
        if v == 0 then keymap["w"]() end
    end },
    { name = "INT", min = 0, max = 127, default = 64, step = 8, set = function (v)
        GLOBAL.base_amplitude = 10 * 2 ^ ((v - 64) / 8)
    end },
}
pd.knobs(knobs)

local function on_beat(speed, beat)
    return speed > 0 and beat % beats_per_speed[speed] == 0
end

pd.on("beat", function (beat)
    if GLOBAL.kick_bump_enabled then
        GLOBAL.bump = math.random()
        GLOBAL.bump_triggered = true
    end
    if on_beat(screen_speed, beat) then
        current_screen = screen_order[math.random(#screen_order)]
    end
    if on_beat(color_speed, beat) then
        color_A = colors.random_color()
        color_B = colors.get_invert(color_A)
        update_colors()
    end
end)

pd.on("touch", function (v)
    GLOBAL.touch = v / 127
end)

pd.on("rec", function (v)
    GLOBAL.recording = v == 1
    if not GLOBAL.recording then pd.sync_later() end
end)
---@diagnostic disable-next-line: duplicate-set-field
function love.keypressed(key, scancode, isrepeat)
    if keymap[key] == nil or (splash and key ~= "escape") then
        return
    end
    keymap[key]()
end

---@diagnostic disable-next-line: duplicate-set-field
function love.quit()
    screens.camera.stop()
    if GLOBAL.recording then
        pd.record(false)
    end
end
