
-- LuaTools需要PROJECT和VERSION这两个信息
PROJECT = "fotademo"
VERSION = "1.0.9"

sys = require "sys"

-- sys库是标配
-- _G.sys = require("sys")
--[[特别注意, 使用mqtt库需要下列语句]]
_G.sysplus = require("sysplus")

-- sysplus = require("sysplus")
-- local switch = require("switch")

require "iot"               -- ota 升级

-- tcp 链接需要
libnet = require "libnet"
-- mqtt 链接需要
require "single_mqtt"       -- MQTT单链接
require "CloudQuickCharge"  -- 云快充



if wdt then
    --添加硬狗防止程序卡死，在支持的设备上启用这个功能
    wdt.init(9000)--初始化watchdog设置为9s
    sys.timerLoopStart(wdt.feed, 3000)--3s喂一次狗
end

local Net_Status = gpio.setup(27, 0, gpio.PULLUP)

-- 统一联网函数
sys.taskInit(function()
    local device_id = mcu.unique_id():toHex()
    -- if mobile then
    -- elseif socket or mqtt then
    -- else
    --     while 1 do
    --         sys.wait(1000)
    --         log.info("bsp", "本bsp可能未适配网络层, 请查证")
    --     end
    -- end

    -- 默认都等到联网成功
    sys.waitUntil("IP_READY")
    sys.publish("net_ready")
    print("联网成功")
end)


local LEDA= gpio.setup(26, 0, gpio.PULLUP)

-- sys.taskInit(function()
--     --开始流水灯
--         local count = 0
--         while 1 do
--         --流水灯程序
--             sys.wait(200) --点亮时间
--             LEDA(count % 3 == 0 and 1 or 0)
--             count = count + 1
--             if count > 100 then
--                 count = 1
--             end
--         end
--     end)

    -- -- 检查温度 要不正常高2度
    -- sys.taskInit(function()
    --     while 1 do
    --         sys.wait(4000)
    --         local val,result = sensor.ds18b20(10, true) -- GPIO17且校验CRC值
    --         -- val 301 == 30.1摄氏度
    --         -- result true 读取成功
    --         log.info("switch --- getds18b20", getds18b20())
    --         log.info("ds18b20", val , result)
    --     end
    -- end)

sys.run()
