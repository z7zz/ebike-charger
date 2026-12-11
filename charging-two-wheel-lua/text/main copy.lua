--注意:
--1、tm1640驱动的数码管应该选用共阴数码管
--2、tm1640也可以驱动LED，如果是LED，则应该将LED连接成共阴数码管内部相同的电路
--3、AIR101官方核心板，底层为LuatOS-SoC_V0017_AIR101.soc，经测试此脚本库的串行时钟频率为20KHz
-- 用法实例：
PROJECT = "fotademo"
VERSION = "1.0.9"

sys = require "sys"


local tm1650 = require "tm1650"
sys.taskInit(function()
    --共阴段码表，0~9的数字
    local NUM_TABLE_AX = {
        [0]=0x3f,[1]=0x06,[2]=0x5b,[3]=0x4f,[4]=0x66,
        [5]=0x6d,[6]=0x7d,[7]=0x07,[8]=0x7f,[9]=0x6f
    };
    tm1650.init(30,29,tm1650.MODE_LED_OUTPUT)
    while 1 do
        for i = tm1650.DIG1, tm1650.DIG4, 1 do
            tm1650.print(i,NUM_TABLE_AX[6])
            sys.wait(500)
        end
        sys.wait(1000)
        for i = tm1650.BRIGHT1, tm1650.BRIGHT8, 1 do
            tm1650.setBright(i)
            sys.wait(500)
        end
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

-- local tm1637 = require "tm1637"
-- sys.taskInit(function()
--     count = 0
--     tm1637.init(30,29)

--     for k=0, 8   do
--         for i=0, 8   do
--             print(" 2^K= ", k)
--             print(" 2^i= ", k)
--             tm1637.singleShow(k,i)
--             sys.wait(1000)
--         end
--     end


--     tm1637.singleShow(1,1,true)
--     tm1637.singleShow(2,3)
--     tm1637.singleShow(3,6)
--     while 1 do
--         sys.wait(1000)
--         if count > 7 then
--             count = 0
--         end
--         log.info("调整亮度", count)
--         tm1637.setLight(count)
--         count = count + 1
--     end
-- end)

-- local tm1640 = require("tm1640")

-- sys.taskInit(function ()
--     --共阴段码表，0~9的数字
--     local NUM_TABLE_AX = {
--         [0]=0x3f,[1]=0x06,[2]=0x5b,[3]=0x4f,[4]=0x66,
--         [5]=0x6d,[6]=0x7d,[7]=0x07,[8]=0x7f,[9]=0x6f
--     };

--     tm1640.init(30,29)  --clk,dat

--     sys.wait(2000)

--         tm1640.setBright(tm1640.BRIGHT7)
--         aaa  = 0x00
--         while 1 do
--             -- tm1640.sendDisplayData(tm1640.GRID1,NUM_TABLE_AX[5])
--             -- tm1640.sendDisplayData(tm1640.GRID3,aaa)
--             -- tm1640.sendDisplayData(tm1640.GRID4,NUM_TABLE_AX[0])
--             -- tm1640.sendDisplayData(tm1640.GRID5,NUM_TABLE_AX[8])
--             -- tm1640.sendDisplayData(tm1640.GRID6,NUM_TABLE_AX[8])
--             -- tm1640.sendDisplayData(tm1640.GRID2,aaa)
--             -- aaa = aaa + 0x01
--             -- print(aaa)

--             for i=1, 8 do
--                 print(" 2^K= ", 2^i)
--                 tm1640.sendDisplayData(tm1640.GRID7,2^i)
--                 print("grid= ",tm1640.GRID7)
--                 sys.wait(2000)

--             end



--             -- tm1640.sendDisplayData(tm1640.GRID8,NUM_TABLE_AX[1])
--             -- print("grid= ",tm1640.GRID8)
--             -- sys.wait(2000)

--             -- tm1640.sendDisplayData(tm1640.GRID9,NUM_TABLE_AX[1])
--             -- print("grid= ",tm1640.GRID9)
--             -- sys.wait(2000)

--             -- tm1640.sendDisplayData(tm1640.GRID10,NUM_TABLE_AX[1])
--             -- print("grid= ",tm1640.GRID10)
--             -- sys.wait(2000)


--         -- for i = 8, 9, 1 do
--         --      tm1640.sendDisplayData(tm1640.GRID1,NUM_TABLE_AX[i])
--         --      sys.wait(300)

--             -- for grid = tm1640.GRID1, tm1640.GRID16, 1 do
--             --     tm1640.sendDisplayData(grid,NUM_TABLE_AX[i])
--             -- end

--             -- sys.wait(200)
--             -- tm1640.setBright(tm1640.BRIGHT3)
--             -- sys.wait(200)
--             -- tm1640.setBright(tm1640.BRIGHT5)
--             -- sys.wait(200)
--             -- tm1640.setBright(tm1640.BRIGHT8)
--             -- sys.wait(200)

--             -- for i = 0, 9, 1 do
--             --     -- tm1640.clear()
--             --     for grid = tm1640.GRID1, tm1640.GRID16, 1 do
--             --         tm1640.sendDisplayData(grid,NUM_TABLE_AX[i])
--             --         sys.wait(70)
--             --     end
--             -- end
--         -- end


--         -- sys.wait(1000)
--         -- -- tm1640.setBright(tm1640.BRIGHT5)
--         -- for i = 0, 9, 1 do
--         --     tm1640.clear()
--         --     for grid = tm1640.GRID1, tm1640.GRID16, 1 do
--         --         print("grid= ",grid)
--         --         print("NUM_TABLE_AX[i]= ",NUM_TABLE_AX[i])
--         --         tm1640.sendDisplayData(grid,NUM_TABLE_AX[i])
--         --         sys.wait(1000)
--         --     end
--         -- end
--     end




--     -- while 1 do
--     --     tm1640.setBright(tm1640.BRIGHT8)
--     --     for i = 0, 9, 1 do
--     --         tm1640.setBright(tm1640.BRIGHT1)
--     --         for grid = tm1640.GRID1, tm1640.GRID16, 1 do
--     --             tm1640.sendDisplayData(grid,NUM_TABLE_AX[i])
--     --         end
--     --         sys.wait(200)
--     --         tm1640.setBright(tm1640.BRIGHT3)
--     --         sys.wait(200)
--     --         tm1640.setBright(tm1640.BRIGHT5)
--     --         sys.wait(200)
--     --         tm1640.setBright(tm1640.BRIGHT8)
--     --         sys.wait(200)
--     --     end
--     --     sys.wait(1000)
--     --     tm1640.setBright(tm1640.BRIGHT5)
--     --     for i = 0, 9, 1 do
--     --         tm1640.clear()
--     --         for grid = tm1640.GRID1, tm1640.GRID16, 1 do
--     --             tm1640.sendDisplayData(grid,NUM_TABLE_AX[i])
--     --             sys.wait(100)
--     --         end
--     --     end
--     -- end



-- end)



sys.run()

