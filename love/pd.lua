local socket = require("socket")

local pd = {}
local handlers = {}

local input = assert(socket.udp())
assert(input:setsockname("127.0.0.1", 9000))
input:settimeout(0)

local output = assert(socket.udp())
assert(output:setpeername("127.0.0.1", 9001))

local sync_in
local knobs = {}
local knobs_sent = false

local function padded(length) return length + 4 - length % 4 end

local function parse(packet)
    local address = packet:match("^[^%z]+")
    local tags_at = padded(#address) + 1
    local tags = packet:match("^,f*", tags_at)
    if not tags then return end
    local pos = tags_at + padded(#tags)
    local values = {}
    for i = 1, #tags - 1 do
        values[i], pos = love.data.unpack(">f", packet, pos)
    end
    return address, values
end

function pd.on(name, handler)
    handlers["/ctl/" .. name] = handler
end

function pd.knobs(list)
    knobs = list
    for i, knob in ipairs(list) do
        handlers["/ctl/p" .. i] = knob.set
    end
end

local function send_knobs()
    for i, k in ipairs(knobs) do
        output:send(("knob %d %s %d %d %d %d;\n"):format(i, k.name, k.min, k.max, k.default, k.step))
    end
end

function pd.update(dt)
    local packet = input:receive()
    while packet do
        local address, values = parse(packet)
        if address == "/scope" then
            if not knobs_sent then
                knobs_sent = true
                send_knobs()
            end
            GLOBAL.sample.buffer = values
            GLOBAL.sample.buffer_count = #values
        elseif address == "/fft" then
            GLOBAL.FFT.result = values
        elseif handlers[address] then
            handlers[address](math.floor(values[1]))
        end
        packet = input:receive()
    end

    if sync_in then
        sync_in = sync_in - dt
        if sync_in <= 0 then
            sync_in = nil
            os.execute("sync &")
        end
    end
end

function pd.record(on)
    output:send("rec-state " .. (on and 127 or 0) .. ";\n")
end

function pd.sync_later()
    sync_in = 1
end

return pd
