


-- LuaTools需要PROJECT和VERSION这两个信息
PROJECT = "pwmdemo"
VERSION = "1.0.0"

log.info("main", PROJECT, VERSION)

-- sys库是标配
_G.sys = require("sys")

--添加硬狗防止程序卡死
if wdt then
    wdt.init(9000)--初始化watchdog设置为9s
    sys.timerLoopStart(wdt.feed, 3000)--3s喂一次狗
end

    -- 读取开关状态
    function readSwitch(switch)
        -- 读取开关状态
        local switch_state = gpio.get(swith_num[switch])
        log.info("readSwitch", "switch_state = "..switch_state)
        return switch_state
    end

        -- 设置gpio27为中断, 默认双向触发
    gpio.setup(32, function(val)
        print("IRQ_32",val) -- 提醒, val并不代表触发方向, 仅代表中断后某个时间点的电平
    end, gpio.PULLDOWN)

sys.taskInit(function()

    while 1 do
        print(">>1>>>>>>>>>>>>")
        sys.wait(1000)
    end


end)

-- 用户代码已结束---------------------------------------------
-- 结尾总是这一句
sys.run()
-- sys.run()之后后面不要加任何语句!!!!!
