local rate = ...
require("love.data")
local ffi = require("ffi")

ffi.cdef[[ void sync(void); ]]
local wr = love.thread.getChannel("wr")
local file, bytes

local function u32(n) return love.data.pack("string", "<I4", n) end

local function sync_fs()
    ffi.C.sync()
    -- os command just in case? idk
    os.execute("sync")
end

local function open_file(name, ch)
    file = assert(io.open(name, "wb"))
    file:write("RIFF", u32(0), "WAVE", "fmt ", u32(16),
        love.data.pack("string", "<I2I2I4I4I2I2", 1, ch, rate, rate * ch * 2, ch * 2, 16),
        "data", u32(0))
    bytes = 0
end

local function close_file()
    if not file then return end
    file:seek("set", 4);  file:write(u32(36 + bytes))
    file:seek("set", 40); file:write(u32(bytes))
    file:close()
    file = nil
    sync_fs()
end

while true do
    local m = wr:demand()
    if m[1] == "data" then
        if file then
            file:write(m[2])
            bytes = bytes + #m[2]
        end
    elseif m[1] == "open" then
        close_file()
        open_file(m[2], m[3])
    elseif m[1] == "close" then
        close_file()
    elseif m[1] == "quit" then
        close_file()
        break
    end
end
