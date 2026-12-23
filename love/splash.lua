local splash = {}

local MIN_SECONDS = 5
local image = love.graphics.newImage("screens/assets/splash.png")
image:setFilter("linear", "linear")
local result = love.thread.getChannel("startup")
local script = os.getenv("GOPRO_SCRIPT")
local source = not script and (os.getenv("CAMERA_SOURCE") or "webcam") or nil
local elapsed = 0
local thread

if script then
    thread = love.thread.newThread("startup.lua")
    thread:start(script)
end

function splash.update(dt)
    elapsed = elapsed + dt
    if thread then
        local err = thread:getError()
        if err then error(err) end
        source = source or result:pop()
    end
    if elapsed >= MIN_SECONDS then return source end
end

function splash.draw()
    local w, h = love.graphics.getDimensions()
    local scale = math.min(w / image:getWidth(), h / image:getHeight())
    love.graphics.draw(image, w / 2, h / 2, 0, scale, scale, image:getWidth() / 2, image:getHeight() / 2)
end

return splash
