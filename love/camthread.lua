local input, w, h = ...
require("love.image"); require("love.timer")

local frames = love.thread.getChannel("camera")
local pids = love.thread.getChannel("camera_pid")
local hwaccel = ""

-- use hw decoding with the gopro only, disabled by setting CAMERA_HWDECODE to 0.
-- mpegts check should prevent this for webcams
if os.getenv("CAMERA_HWDECODE") ~= "0" and input:find("mpegts", 1, true) then
    -- check for the pi hardware decoder, else use ffmpeg's auto option. unknown if this works on the pi yet
    hwaccel = "$(if cat /sys/class/video4linux/*/name 2>/dev/null | grep -qi decode; then echo -c:v h264_v4l2m2m; else echo -hwaccel auto; fi) "
end
local cmd = ("echo $$; exec ffmpeg -nostdin -loglevel error -fflags nobuffer -flags low_delay -probesize 500000 -analyzeduration 500000 %s%s -an -fps_mode passthrough -vf scale=%d:%d,format=gray -f rawvideo - 2>/dev/null"):format(hwaccel, input, w, h)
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
