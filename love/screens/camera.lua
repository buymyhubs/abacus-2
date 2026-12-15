local camera = {}

local W, H = 1280, 720
local sources = {
    gopro  = "-skip_loop_filter all -f mpegts -i 'udp://0.0.0.0:8554?overrun_nonfatal=1&fifo_size=5000'",
    webcam = "-f v4l2 -input_format mjpeg -framerate 30 -video_size 1280x720 -i /dev/video0",
}
--- this is set by the startup script. default var there should also be webcam
local input = os.getenv("CAMERA_INPUT") or sources[os.getenv("CAMERA_SOURCE") or "webcam"]

local frames = love.thread.getChannel("camera")
local image = love.graphics.newImage(love.image.newImageData(W, H, "r8"))
local thread

function camera.draw()
    if not thread then
        thread = love.thread.newThread("camthread.lua")
        thread:start(input, W, H)
    end
    
    local frame = frames:pop()
    if frame then image:replacePixels(frame); frame:release() end

    love.graphics.draw(image, 0, 0, 0, GLOBAL.screen_width / W, GLOBAL.screen_height / H)
    love.graphics.setColor(0,0,0,1)
    love.graphics.printf(GLOBAL.camera.text, 0, (GLOBAL.screen_height / 2) - (GLOBAL.font:getHeight() / 2), GLOBAL.screen_width, "center")
    love.graphics.setColor(1,1,1,1)
    love.graphics.printf(GLOBAL.camera.text, 0, (GLOBAL.screen_height / 2) - (GLOBAL.font:getHeight() / 2)-8, GLOBAL.screen_width-8, "center")
end

function camera.stop()
    local pid = love.thread.getChannel("camera_pid"):peek()
    if pid then os.execute("kill -9 " .. pid) end
end

return camera
