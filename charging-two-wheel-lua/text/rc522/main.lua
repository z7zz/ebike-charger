
--注意:
--1、tm1640驱动的数码管应该选用共阴数码管
--2、tm1640也可以驱动LED，如果是LED，则应该将LED连接成共阴数码管内部相同的电路
--3、AIR101官方核心板，底层为LuatOS-SoC_V0017_AIR101.soc，经测试此脚本库的串行时钟频率为20KHz
-- 用法实例：
PROJECT = "fotademo"
VERSION = "1.0.9"

sys = require "sys"

local rc522 = require "rc522"
sys.taskInit(function()
    spi_rc522 = spi.setup(0,nil,0,0,8,10*1000*1000,spi.MSB,1,0)
    rc522.init(0,8,32)  --- spi_id spi端口号， cs cs引脚 ，rst rst引脚
    -- wdata = {0x01,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00}
    while 1 do
        -- rc522.write_datablock(8,wdata)
        for i=0,63 do
            local a,b = rc522.read_datablock(0)
            if a then
                print("read",i,b:toHex())
                print("read b ===",i,b)
            end
        end
        sys.wait(2500)
    end
end)

sys.run()
