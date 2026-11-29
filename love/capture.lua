local rate, channels = ...
require("love.audio"); require("love.sound"); require("love.timer"); require("love.thread")
local ffi = require("ffi")

local ctl = love.thread.getChannel("cap_ctl")
local viz = love.thread.getChannel("viz")
local wr = love.thread.getChannel("wr")
local writer = love.thread.newThread("writer.lua")
writer:start(rate)
local devices = love.audio.getRecordingDevices()
local dev
local mono = false
local recording = false
local file_n = 0

local function open_device(i)
    if dev then dev:stop() end
    dev = devices[i]
    if not dev:start(rate, rate, 16, channels) then dev:start(rate, rate, 16, 1) end
end

local function downmix(d)
    local n = d:getSampleCount()
    local out = love.sound.newSoundData(n, rate, 16, 1)
    local src = ffi.cast("int16_t*", d:getFFIPointer())
    local dst = ffi.cast("int16_t*", out:getFFIPointer())
    for i = 0, n - 1 do
        dst[i] = math.floor((src[2 * i] + src[2 * i + 1]) / 2)
    end
    d:release()
    return out
end

local function start_recording()
    local ch = mono and 1 or dev:getChannelCount()
    file_n = file_n + 1
    wr:push({"open", os.date("abacus2-%Y%m%d-%H%M%S-") .. file_n .. ".wav", ch})
    recording = true
end

local function stop_recording()
    if not recording then return end
    wr:push({"close"})
    recording = false
end

open_device(1)
while true do
    local err = writer:getError()
    if err then error(err) end

    local msg = ctl:pop()
    if msg == "quit" then break
    elseif msg == "rec" then if recording then stop_recording() else start_recording() end
    elseif msg == "mono" then
        mono = not mono
        if recording then stop_recording(); start_recording() end -- channel count changed: new file
    elseif type(msg) == "number" then stop_recording(); open_device(msg)
    end

    local d = dev:getData()
    if d then
        if mono and d:getChannelCount() == 2 then d = downmix(d) end
        if recording then wr:push({"data", d:getString()}) end
        viz:push(d)
    else
        love.timer.sleep(0.01)
    end
end
stop_recording()
dev:stop()
wr:push({"quit"})
writer:wait()
