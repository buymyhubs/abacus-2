local input, w, h = ...
require("love.image"); require("love.timer")

local frames = love.thread.getChannel("camera")
local pids = love.thread.getChannel("camera_pid")
local cmd = ("echo $$; exec ffmpeg -nostdin -loglevel error -fflags nobuffer -flags low_delay -probesize 500000 -analyzeduration 500000 %s -an -fps_mode passthrough -vf scale=%d:%d,format=gray -f rawvideo - 2>/dev/null"):format(input, w, h)

while true do
    local pipe = io.popen(cmd, "r")
    pids:clear(); pids:push(tonumber(pipe:read("*l")))
    while true do
        local data = pipe:read(w * h)
        if not data or #data < w * h then break end
        local img = love.image.newImageData(w, h, "r8", data)
        frames:clear()
        frames:push(img)
        img:release()
    end
    pipe:close()
    love.timer.sleep(1)
end
