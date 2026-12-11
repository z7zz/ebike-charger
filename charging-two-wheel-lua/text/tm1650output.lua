--注意:
--1、tm1640驱动的数码管应该选用共阴数码管
--2、tm1640也可以驱动LED，如果是LED，则应该将LED连接成共阴数码管内部相同的电路
--3、AIR101官方核心板，底层为LuatOS-SoC_V0017_AIR101.soc，经测试此脚本库的串行时钟频率为20KHz
-- 用法实例：
PROJECT = "fotademo"
VERSION = "1.0.9"

sys = require "sys"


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
    --tm1650.init(30,29,tm1650.MODE_LED_OUTPUT)  -- 定义了时钟线驱动引脚slc    定义了数据线驱动引脚
    tm1650.init(32,31,tm1650.MODE_LED_OUTPUT)  -- 定义了时钟线驱动引脚slc    定义了数据线驱动引脚

    sys.wait(500)
    tm1650.open()
    sys.wait(500)

    while 1 do
        tm1650.print(0,NUM_TABLE_AX[1])
        sys.wait(500)
        tm1650.print(1,NUM_TABLE_AX[2])
        sys.wait(500)
        tm1650.print(2,NUM_TABLE_AX[2])
        sys.wait(500)
        tm1650.print(3,NUM_TABLE_AX[4])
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
            for bb = 0, 9  do
                tm1650.print(i,NUM_TABLE_AX[bb])
                sys.wait(200)
            end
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
    end
end)
sys.run()
