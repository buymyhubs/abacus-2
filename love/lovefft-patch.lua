local loveFFT = require("libs.lovefft")
local unpack = table.unpack or unpack

---@diagnostic disable-next-line: duplicate-set-field
function loveFFT:get()
    local latest
    while self.channelFFT:getCount() > 0 do latest = self.channelFFT:pop() end
    if latest then self.fftArray = latest end
    return self.fftArray, latest ~= nil
end

function loveFFT:pushSamples(buffer, count)
    self.channelToFFT:push({unpack(buffer, 1, count)})
    local err = self.threadFFT:getError()
    if err then error(err) end
end

return loveFFT
