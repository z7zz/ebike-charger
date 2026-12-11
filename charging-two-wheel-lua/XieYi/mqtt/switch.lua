require "config"
require "BL0939"


-- 高电平导通 蜂鸣器
-- local buzzer= gpio.setup(12, 0, gpio.PULLDOWN)
 local buzzer= gpio.setup(29, 0, gpio.PULLDOWN)
swith_num = {23,28,2,22,25,3,6,7,15,14}


-- 1 到 10 号引脚为开关，分别对应 1 号和 3 号引脚
-- swith_num = {30,31,17,6,13,24,22,15,26,29}
for i, value in ipairs(swith_num) do
    gpio.setup(value, 0, gpio.PULLDOWN)
end

-- 高电平导通 蜂鸣器
-- local buzzer= gpio.setup(12, 0, gpio.PULLDOWN)
-- local buzzer= gpio.setup(38, 1, gpio.PULLDOWN)

-- 音频控制器 -- U8-14   gpio 4
local sc_5180B= gpio.setup(4, 1, gpio.PULLUP)
-- 功放开关 0是开始，1是停止
 local amplifier= gpio.setup(5, 0, gpio.PULLDOWN)

-- local LED5=  gpio.setup( 8, 1, gpio.PULLDOWN)
-- local LED10= gpio.setup(10, 1, gpio.PULLDOWN)
-- local LED5= gpio.setup(8, 1, gpio.PULLUP)
-- local LED10= gpio.setup(10, 1, gpio.PULLUP)


switch = {
    ds18b20 = 0
}


-- 定义一个函数，用于读取开关状态
function readSwitch(switch)
    log.info("readSwitch", "用于读取开关状态 ",switch)
    log.info("readSwitch", "用于读取开关状态 ", tonumber(switch))
    log.info("readSwitch", "用于读取开关状态 ", swith_num[tonumber(switch)])
    if gpio.get(30) == 0 then
        return "02"
    else
        return "00"
    end
end


-- 定义一个函数，用于设置开关状态
function setSwitch(switch, state)
    log.info("setSwitch", "看灯…… ")
    log.info("setSwitch",switch)
    log.info("setSwitch", "swith_num[switch] = "..swith_num[switch])
    if state == true then
        log.info("1 setSwitch", "开灯…… ",state)

        gpio.set(swith_num[switch], 1)
        sys.wait(1000)
        buzz(2,2) -- 开启充电蜂鸣器响一下
        -- 查询功率并上报 WaitingForChargingPower
    else
        log.info("2 setSwitch", "关灯…… ",state)
        gpio.set(swith_num[switch], 0)
        buzz(2,1) -- 停止充电蜂鸣器响一下
    end
    -- 查询功率并上报 WaitingForChargingPower
end

uart.setup(
    1,--串口id
    115200,--波特率
    8,--数据位
    1--停止位
)
uart.on(1, "receive", function(id, len)
    log.info("收到数据了………… ")
    local data = uart.read(id, len)
    print("收到len 数据：", len)
    print("收到数据：", data:toHex())
    print("收到数据：", data:byte(1))
    print("开关状态：", data:byte(2))

    print("收到数据：", data:byte(1))
    print("开关状态：", data:byte(2))
    print("开关状态1swith_num[data:byte(1)] ：",swith_num[data:byte(1)])
    if data:byte(2) == 1 then
        print("开关状态1：", data:byte(2))
        -- setSwitch(data:byte(1), true)
        gpio.set(swith_num[data:byte(1)], 0)
    else
        print("开关状态2：", data:byte(2))
        gpio.set(swith_num[data:byte(1)], 1)
    end
end)


-- 定义一个函数，用于控制蜂鸣器 传入1 为短响 传入2 为长响 2次 ,传入3 三短
function buzz(times,number)
    log.info("buzz", "蜂鸣器响…… ")
    local gbuzz = 29
    if times == 1 then
        for i=1,number do
            gpio.set(gbuzz, 1)
            sys.wait(10)
            gpio.set(gbuzz, 0)
            sys.wait(10)
        end
    elseif times == 2 then
        for i=1,number do
            gpio.set(gbuzz, 1)
            sys.wait(500)
            gpio.set(gbuzz, 0)
            sys.wait(500)
        end
    elseif times == 3 then
        for i=1,number do
            gpio.set(gbuzz, 1)
            sys.wait(100)
            gpio.set(gbuzz, 0)
            sys.wait(100)
        end
    elseif times == 4 then
        local startDelay = 1000  -- 初始延迟为1秒
        local decrement = 80     -- 每次递减100毫秒
        number = 20         -- 响的次数
        for i = 1, number do
            gpio.set(gbuzz, 1)     -- 蜂鸣器开
            sys.wait(50)   -- 等待一段时间
            gpio.set(gbuzz, 0)     -- 蜂鸣器关
            sys.wait(startDelay)   -- 等待一段时间
            startDelay = startDelay - decrement  -- 减小延迟
            if startDelay < 100 then
                startDelay = 100   -- 确保延迟不小于100毫秒
            end
        end
    else
        for i=1,2 do
            gpio.set(gbuzz, 1)
            sys.wait(500)
            gpio.set(gbuzz, 0)
            sys.wait(500)
        end
    end
end


function getds18b20()
    print("getds18b20")
    -- local val,result = sensor.ds18b20(10, true)
    -- if result == true then
    --     switch.temperature = val
    --     if val >device_config.temp_alarm_threshold then
    --         log.info("ds18b20", val/10, result)
    --     end
    --     log.info("ds18b20"," val = "..val)
    --     if val == nil then
    --         return 0
    --     end
    --         return val
    -- else
    --     log.info("ds18b20", "没有找到温度传感器", result)
    --     return 0
    -- end
end

---------------------------------- 音频模块

function delay_us(value)
    local us_h, us_l = mcu.ticks2(0)
    local us_h2, us_2 = mcu.ticks2(0)
    while (us_2-us_l) < value  do
        us_h2, us_2 = mcu.ticks2(0)
    end
end

--     local sm =  statem.create()
--     :gpio_set(7, 0) -- gpio设置为低电平
--     :usleep(10)     -- 休眠10us
--     :gpio_set(7, 1) -- gpio设置为高电平
--     :usleep(40)     -- 休眠40us
--     :gpio_set(12, 1) -- gpio设置为高电平
--     :gpio_set(13, 1) -- gpio设置为高电平
--     :gpio_set(14, 1) -- gpio设置为高电平
--     :usleep(40)      -- 休眠40us
--     :gpio_set(7, 0) -- gpio设置为低电平
--     :finish()
-- -- 执行之,后续会支持后台执行
-- sm:exec()

-- 板块播放声音
function SC50X0B_SDA(data)
    log.info("SC50X0B_SDA", "1板块播放声音 ",data)
    local sc_5180B = 4
    -- 初始化 SDA 为低电平
    gpio.set(sc_5180B, 0)
    sys.wait(5)
    for i = 1, 8 do
        -- 设置 SDA 为高电平
        gpio.set(sc_5180B, 1)
        local bit = data & 0x01
        if bit == 1 then
            delay_us(1500)
            gpio.set(sc_5180B, 0)
            delay_us(500)
        else
            delay_us(500)

            gpio.set(sc_5180B, 0)
            delay_us(1500)
        end
        data = data >> 1
    end
    gpio.set(sc_5180B, 1)
    sys.wait(5)
end




-- 播放声音
function playVoice(value)
    gpio.set(5, 0)
    log.info("playVoice", "播放声音 ",value)
    --设置语音 的输出
    SC50X0B_SDA(0xFC) -- FCH 打开功放
    sys.wait(1)
    SC50X0B_SDA(value)
    -- 延时关闭
    -- sys.timerStart(function()
    --     SC50X0B_SDA(0xFD)
    --     print("播放结束了,关闭功放")
    --     gpio.set(5, 1)
    --     print("播放结束了,关闭功放 gpio.set(5, 1) ")
    -- end,3000)
end

-- 音量的大小
function SetVolume(volume)
    log.info("SetVolume", "设置音量大小 ",volume)
    --  gpio  5
  -- 定义音量大小。
  -- 设置音量大小。
  SC50X0B_SDA( 0xE0 + volume)
end

-- 检查温度
-- sys.taskInit(function()
--     while 1 do
--         sys.wait(7000)
--         local val,result = sensor.ds18b20(10, true) -- GPIO17且校验CRC值
--         if result then
--             switch.temperature = val
--             if val >600 then
--                 -- val 301 == 30.1摄氏度
--                 -- result true 读取成功
--                 log.info("ds18b20", val/10, result)
--             end
--             -- val 301 == 30.1摄氏度
--             -- result true 读取成功
--             log.info("ds18b20", val/10, result)
--             switch.ds18b20 = val
--         end
--     end
-- end)


sys.taskInit(function()

    SetVolume(5)

    while 1 do
        getds18b20()
        sys.wait(3000)
    end


    -- playVoice(7+((tonumber(orderinfo.socket_number,16)-1)*6))
    -- for i = 0x01, 0X4E do
    --     -- print("开功放")
    --     -- playVoice(0xFC)
    --     -- print("1播放")
    --     playVoice(i)
    --     -- print("0x07")
    --      sys.wait(3000)
    --     -- print("播放结束了,关闭功放")
    --     -- playVoice(0xFD)
    --     sys.wait(3000)
    -- end

end)


local rc522 = require "rc522"
sys.taskInit(function()
    spi_rc522 = spi.setup(0,nil,0,0,8,10*1000*1000,spi.MSB,1,0)
    rc522.init(0,8,32)  --- spi_id spi端口号， cs cs引脚 ，rst rst引脚
    -- wdata = {0x01,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00}
    while 1 do
        print("开始扫描")
        -- rc522.write_datablock(8,wdata)
        for i=0,63 do
            local a,b = rc522.read_datablock(0)
            if a then
                print("read",i,b:toHex())
                print("read b ===",i,b)
            end
            sys.wait(50)
        end
        sys.wait(500)
    end
end)

return switch
