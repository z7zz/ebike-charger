require "config"
require "im12b1b"


-- 高电平导通 蜂鸣器
-- local buzzer= gpio.setup(12, 0, gpio.PULLDOWN)
 local buzzer= gpio.setup(29, 0, gpio.PULLDOWN)

 -- swith_num = {37,34}
 swith_num = {34}

-- 1 到 2 号引脚为开关，分别对应 1 号和 3 号引脚
 -- swith_num = {15,7}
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

--  ADC  测量
 adc.setRange(adc.ADC_RANGE_MAX)
 adc.open(1)
 -- PWM 控制
 local PWM_ID = 4     -- GPIO 25


switch = {
    ds18b20 = 0, -- 读取开关状态
     -- 读取继电器状态
}
-- 正式
-- local gpio_num= {
--     -- 读取继电器状态
--     btn_state = 14,
--     -- 读取急停按钮状态
--     stop = 23,
--     -- 读取接地状态
--     ground = 28,
--     -- 读取接地状态
-- }

-- 测试
local gpio_num= {
    -- 读取继电器状态
    btn_state = 37,
    -- 读取急停按钮状态
    stop_state = 36,
    -- 读取接地状态
    ground_state = 38,
}


-- #region 开关控制 读取 控制

    -- 继电器状态 中断, 默认双向触发
    gpio.setup(gpio_num.btn_state, function(val)
        print("继电器状态变化了",val) -- 0 代表已经接通， 1 代表已经断开
        relay_state = val
    end, gpio.PULLUP)

    -- 急停按钮 默认低电平，拉高的时候，急停按钮按下 高电平gpio.HIGH, 低电平gpio.LOW, 对应数值1和0
    gpio.setup(gpio_num.stop_state, function(val)
        print("按下了急停按钮",val) -- 0 代表已经接通， 1 代表已经断开
        if val  ==  1  then
            is_emergency_stop = true
        else
            is_emergency_stop = false
        end
    end, gpio.PULLUP)

    -- 检测接地
    gpio.setup(gpio_num.ground_state, function(val)
        -- 低电平接地
        print("判断是否接地",val) -- 0 代表已经接通， 1 代表已经断开
            if val  ==  1  then
                is_grounded = true
               -- setSwitch(1, false)
            else
                is_grounded = false
            end
    end, gpio.PULLUP)

    -- 继电器 开 / 关
    function setSwitch(switch, state)
        log.info("setSwitch",switch)
        if type(switch) ~= "number"  then
            switch =  tonumber(switch,16)
        end
        if #swith_num <switch then
            log.error("setSwitch", "switch 超出范围")
            return
        end

        log.info("setSwitch", "swith_num[switch] = "..swith_num[switch])
        if state == true then
            log.info("1 setSwitch", "开灯…… ",state)
            gpio.set(swith_num[switch], 1)
            sys.wait(1000)
            buzz(2,2) -- 开启充电蜂鸣器响一下
        else
            log.info("2 setSwitch", "关灯…… ",state)
            gpio.set(swith_num[switch], 0)
            buzz(2,1) -- 停止充电蜂鸣器响一下
        end
    end

-- #endregion


-- #region 判断是否插枪逻辑
    function isPlugged()
        log.debug("adc", "adc 0 =" ..adc.get(1))
        local is_plugged = false
        local condition = adc.get(1)
        --  是未插枪
        if condition >=  2800 then
            log.info("isPlugged", "未插枪")
            is_plugged = false
        else
            -- 是插枪
            log.info("isPlugged", "已插枪")
            is_plugged = true
        end
        -- 插枪 启动pwm 波
        if is_plugged then
            pwm.open(PWM_ID, 100, 20)
        else
          print("关闭pwm  ",pwm.close(PWM_ID))
        end
        return is_plugged
    end
    -- 一个循环判断抢状态的功能， 如抢在线了，就要发消息给服务器， 然后等待服务器返回结果， 然后根据结果决定是否继续抢， 直到抢到为止。
-- #endregion

-- #region 音频模块


    function delay_us(value)
        local us_h, us_l = mcu.ticks2(0)
        local us_h2, us_2 = mcu.ticks2(0)
        while (us_2-us_l) < value  do
            us_h2, us_2 = mcu.ticks2(0)
        end
    end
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


    -- 控制蜂鸣器 传入1 为短响 传入2 为长响 2次 ,传入3 三短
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

-- #endregion




-- 读取ds18b20温度传感器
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


-- #region 读取卡片信息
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
-- #endregion

return switch
