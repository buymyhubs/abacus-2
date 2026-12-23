local script = ...
require("love.timer")

love.timer.sleep(5)
local status = os.execute(('[ "$(id -u)" -eq 0 ] || sudo=sudo; $sudo bash "%s" webcam -f superview -n -r 720'):format(script))
love.thread.getChannel("startup"):push((status == 0 or status == true) and "gopro" or "webcam")
