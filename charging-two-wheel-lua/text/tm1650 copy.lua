--注意:
--1、tm1640驱动的数码管应该选用共阴数码管
--2、tm1640也可以驱动LED，如果是LED，则应该将LED连接成共阴数码管内部相同的电路
--3、AIR101官方核心板，底层为LuatOS-SoC_V0017_AIR101.soc，经测试此脚本库的串行时钟频率为20KHz
-- 用法实例：
PROJECT = "fotademo"
VERSION = "1.0.9"

sys = require "sys"



--注意:因使用了sys.wait()所有api需要在协程中使用
-- 用法实例
-- local rc522 = require "rc522"
-- sys.taskInit(function()
--     spi_rc522 = spi.setup(0,nil,0,0,8,10*1000*1000,spi.MSB,1,0)
--     -- rc522.init(0,8,32)
--     wdata = {0x01,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00}
--     while 1 do
--         rc522.write_datablock(8,wdata)
--         for i=0,63 do
--             local a,b = rc522.read_datablock(i)
--             if a then
--                 print("read",i,b:toHex())
--             end
--         end
--         sys.wait(500)
--     end
-- end)

--注意:
--1、tm1650驱动的数码管应该选用共阴数码管
--2、tm1650也可以驱动LED，如果是LED，则应该将LED连接成共阴数码管内部相同的电路
--3、支持按键扫描，此模式下tm1650的DP/KP引脚为中断输出引脚
--=========按键扫描例子==========
-- local function tm1650_kcb(key_code)
--    log.info('tm1650 user cb,key code=',string.format("%02X",key_code))
-- end
-- sys.taskInit(function()
--     -- scl_pin，定义了时钟线驱动引脚
--     -- sda_pin，定义了数据线驱动引脚
--     -- mode，定义了工作模式，tm1650.MODE_LED_OUTPUT，数码管LED驱动模式；tm1650.MODE_KEY_INPUT，按键检测模式
--     -- irq_pin，定义按键中断引脚
--     -- function  ey_cb，按键用户回调函数，此函数有一个number类型参数，为按下的按键的按键代码
--     -- 测试分别用 34,37,36
--     tm1650.init(34,37,tm1650.MODE_KEY_INPUT,37,tm1650_kcb)
--     while 1 do
--         sys.wait(2000)
--     end
-- end)

-- local rc522 = require "rc522"
-- sys.taskInit(function()
--     spi_rc522 = spi.setup(0,nil,0,0,8,10*1000*1000,spi.MSB,1,0)
--     rc522.init(0,8,32)  --- spi_id spi端口号， cs cs引脚 ，rst rst引脚
--     -- wdata = {0x01,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00}
--     while 1 do
--         -- rc522.write_datablock(8,wdata)
--         for i=0,63 do
--             local a,b = rc522.read_datablock(0)
--             if a then
--                 print("read",i,b:toHex())
--                 print("read b ===",i,b)
--             end
--         end
--         sys.wait(2500)
--     end
-- end)

local tm1650 = require("tm1650")
--==========数码管显示例子===========
sys.taskInit(function()
    --共阴段码表，0~9的数字
    local NUM_TABLE_AX = {
        [0]=0x3f,[1]=0x06,[2]=0x5b,[3]=0x4f,[4]=0x66,
        [5]=0x6d,[6]=0x7d,[7]=0x07,[8]=0x7f,[9]=0x6f,[10]=0xff
    };
    sys.wait(1500)
    -- 测试分别用 34,37,36
    -- tm1650.init(30,29,tm1650.MODE_LED_OUTPUT)  -- 定义了时钟线驱动引脚slc    定义了数据线驱动引脚
    tm1650.init(30,29,tm1650.MODE_LED_OUTPUT)  -- 定义了时钟线驱动引脚slc    定义了数据线驱动引脚
    sys.wait(500)
    tm1650.open()
    sys.wait(500)

    while 1 do
        tm1650.print(0,NUM_TABLE_AX[8])
        sys.wait(500)
        tm1650.print(1,NUM_TABLE_AX[8])
        sys.wait(500)
        tm1650.print(2,NUM_TABLE_AX[8])
        sys.wait(500)
        tm1650.print(3,NUM_TABLE_AX[8])
        sys.wait(500)
        tm1650.setBright(7)
        sys.wait(1500)
        tm1650.setBright(6)
        sys.wait(1500)
        tm1650.setBright(7)
        sys.wait(1500)
        tm1650.setBright(5)
        sys.wait(1500)
        for i = tm1650.DIG1, tm1650.DIG4, 1 do
            print("输出中"..i)
            tm1650.print(i,NUM_TABLE_AX[i])
            sys.wait(1500)
        end
        -- sys.wait(1000)
        -- for i = tm1650.BRIGHT5, tm1650.BRIGHT8, 1 do
        --     tm1650.setBright(i)
        --     print("2   输出中"..i)
        --     sys.wait(500)
        -- end
        for i = 1, 8, 1 do
            sys.wait(500)
            tm1650.close()
            sys.wait(500)
            tm1650.open()
        end
        sys.wait(2000)
        tm1650.clear()


        tm1650_writeReg()



    end
end)

sys.run()


