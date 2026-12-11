--注意:
--1、tm1640驱动的数码管应该选用共阴数码管
--2、tm1640也可以驱动LED，如果是LED，则应该将LED连接成共阴数码管内部相同的电路
--3、AIR101官方核心板，底层为LuatOS-SoC_V0017_AIR101.soc，经测试此脚本库的串行时钟频率为20KHz
-- 用法实例：
PROJECT = "fotademo"
VERSION = "1.0.9"

sys = require "sys"


local tm1650 = require("tm1650")
 --注意:
--1、tm1650驱动的数码管应该选用共阴数码管
--2、tm1650也可以驱动LED，如果是LED，则应该将LED连接成共阴数码管内部相同的电路
--3、支持按键扫描，此模式下tm1650的DP/KP引脚为中断输出引脚
--=========按键扫描例子==========
local function tm1650_kcb(key_code)
   log.info('tm1650 user cb,key code=',string.format("%02X",key_code))
end
sys.taskInit(function()
    -- scl_pin，定义了时钟线驱动引脚
    -- sda_pin，定义了数据线驱动引脚
    -- mode，定义了工作模式，tm1650.MODE_LED_OUTPUT，数码管LED驱动模式；tm1650.MODE_KEY_INPUT，按键检测模式
    -- irq_pin，定义按键中断引脚
    -- function  ey_cb，按键用户回调函数，此函数有一个number类型参数，为按下的按键的按键代码
    -- 测试分别用 34,37,36
    tm1650.init(32,31,tm1650.MODE_KEY_INPUT,18,tm1650_kcb)
    while 1 do
        sys.wait(2000)
    end
end)
sys.run()
