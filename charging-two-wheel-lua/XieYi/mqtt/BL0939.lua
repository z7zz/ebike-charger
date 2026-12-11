require "config"

bl0939 = {}

-- 串口2等待时间
bl0939.wait_time = 10000

-- 寄存器定义
local Registers = {
    IA_FAST_RMS = 0x00,  -- A 通道快速有效值，无符号  0x000000
    IA_WAVE     = 0x01,  -- A 通道电流波形寄存器，有符号  0x000000
    IB_WAVE     = 0x02,  -- B 通道电流波形寄存器，有符号  0x000000
    V_WAVE      = 0x03,  -- 电压波形寄存器，有符号      0x000000
    IA_RMS      = 0x04,  -- A 通道电流有效值寄存器，无符号  0x000000
    IB_RMS      = 0x05,  -- B 通道电流有效值寄存器，无符号  0x000000
    V_RMS       = 0x06,  -- 电压有效值寄存器，无符号      0x000000
    IB_FAST_RMS = 0x07,  -- B 通道快速有效值，无符号      0x000000
    A_WATT      = 0x08,  -- A 通道有功功率寄存器，有符号  0x000000
    B_WATT      = 0x09,  -- B 通道有功功率寄存器，有符号  0x000000
    CFA_CNT     = 0x0A,  -- A 通道有功电能脉冲计数，无符号  0x000000
    CFB_CNT     = 0x0B,  -- B 通道有功电能脉冲计数，无符号  0x000000
    A_CORNER    = 0x0C,  -- A 通道电流电压波形相角寄存器  0x0000
    B_CORNER    = 0x0D,  -- B 通道电流电压波形相角寄存器  0x0000
    TPS1        = 0x0E,  -- B 通道电流电压波形相角寄存器  0x000
    TPS2        = 0x0F,  -- 外部温度检测寄存器，无符号    0x000
    -- 读写寄存器
    A_F_RMS_CTL = 0x10,  -- A 通道快速有效值控制寄存器    0xFFFF
    IA_RMSOS    = 0x13,  -- 电流 A 通道有效值小信号校正寄存器 0x00
    IB_RMSOS    = 0x14,  -- 电流 B 通道有效值小信号校正寄存器 0x00
    A_WATTOS    = 0x15,  -- A 通道有功功率小信号校正寄存器  0x00
    B_WATTOS    = 0x16,  -- B 通道有功功率小信号校正寄存器  0x00
    WA_CREEP    = 0x17,  -- 有功功率防潜寄存器           0x0B
    MODE        = 0x18,  -- 用户模式选择寄存器         0x0000
    SOFT_RESET  = 0x19,  -- 写入 0x5A5A5A时用户区寄存器复位  0x000000
    USR_WRPROT  = 0x1A,  -- 写入 0x55后用户操作寄存器可以写入 0x00
    TPS_CTRL    = 0x1B,  -- 温度模式控制寄存器         0x07FF
    TPS2_A      = 0x1C,  -- 外部温度传感器增益系数校正寄存器 0x0000
    TPS2_B      = 0x1D,  -- 外部温度传感器偏移系数校正寄存器 0x0000
    B_F_RMS_CTL = 0x1E   -- B 通道快速有效值控制寄存器  0xFFFF
}

require "config"

-- 定义波特率和串口参数
local uartid = 2
--初始化
uart.setup(
    uartid,--串口id
    4800,--波特率
    8,--数据位
    1.5--停止位
)



sys.timerLoopStart(uart.write,3000, uartid, "test5555555555")

-- 设备地址
local device_addresses = {0x00, 0x01, 0x02, 0x03, 0x04}

--循环发数据
--sys.timerLoopStart(uart.write,1000, uartid, "testtesttesttesttesttest")
-- 收取数据会触发回调, 这里的"receive" 是固定值
-- uart.on(uartid, "receive", function(id, len)
--     local s = ""
--     repeat
--         log.info("uart"..uartid, "receive", id, len)
--         s = uart.read(id, len)
--         if #s > 0 then -- #s 是取字符串的长度
--             -- 如果传输二进制/十六进制数据, 部分字符不可见, 不代表没收到
--             -- 关于收发hex值,请查阅 https://doc.openluat.com/article/583
--             log.info("uart", "receive", id, #s, s)
--             -- log.info("uart", "receive", id, #s, s:toHex())
--         end
--         -- 如使用2024.5.13之前编译的ESP32C3/ESP32S3固件, 恢复下面的代码可以正常工作
--         -- if #s == len then
--         --     break
--         -- end
--     until s == ""
-- end)

-- 并非所有设备都支持sent事件
-- uart.on(uartid, "sent", function(id)
--     log.info("uart", "sent", id)
-- end)


-- 发送读取 命令并接收数据  -- 没启用
-- local function send_command_and_receive(device_address,user_input)
--     local cmd = "5"..device_address.."AA"
--     log.info("cmd", cmd)
--     uart.write(uartid, string.fromHex(cmd))
--     -- 等待接收数据
--    --  uart.on(uartid, "receive", function(id, len)
--     log.info("这里的等待时间是",bl0939.wait_time)
--     -- 等待读取数据
--    local id, len  = sys.waitUntil("uart2read", bl0939.wait_time)
--     -- 确保接收到的数据长度足够
--     if len >= 34 then
--         local data = uart.read(uartid, len)
--         -- 解析数据包
--         local head = data:byte(1)
--         local ia_fast_rms_l = data:byte(2)
--         local ia_fast_rms_m = data:byte(3)
--         local ia_fast_rms_h = data:byte(4)
--         -- 根据需要解析其他数据...
--         print("IA_FAST_RMS:", ia_fast_rms_l, ia_fast_rms_m, ia_fast_rms_h)
--         -- 这里可以继续解析其他电参数数据
--     end
-- end


uart.on(uartid, "receive", function(id, len)
    log.info("收到数据了………… ")
    log.info("uart"..uartid, "receive", id, len)
    sys.publish("uart2read",id,len)
end)

uart.on(uartid, "sent", function(id)
    log.info("发送数据了………… ")
    log.info("uart", "sent", id)
end)

-- 校验数据是否正确
local function BLCheckSum(data, addr,len)
    -- addr = 0x53
    if len then
        log.info("校验数据   len ="..len,addr)
    else
        len = #data
    end
    log.info("校验数据是否正确")
    checksum =addr       --初始值包括命令的第二个字节和0x55
    for i=1 ,len do
    -- 跳过包头和校验和本身
        checksum =checksum + string.byte(data, i)
    end
    log.info("checksum",checksum)
    log.info(" (~checksum) & 0xFF = ", ~checksum & 0xFF)
    return (~checksum) & 0xFF; --  按位取反
end



-- 初始化所有的设备
-- init
local function init()
    for k=1, 5 do
        soft_reset(k)
    end
end




--命令复位
function soft_reset(user_input)
    local addr = 0x50 | device_addresses[(user_input + 1) // 2]
    static_reset_count = 0
    local t_data = {0x55, 0x00, 0x00}
    local reset = {0x5A, 0x5A, 0x5A}
    -- 写启用 用户写保护设置寄存器。写入0x55后，用户操作寄存器可以写入； 写入其他值，用户操作寄存器区域不可写入
    zzblwrite =  string.char(addr,Registers.USR_WRPROT,t_data[1],t_data[2])
    uart.write(uartid, zzblwrite..BLCheckSum(zzblwrite))
    -- 写入0x5A5A5A时，用户操作寄存器复位，电参数寄存器复位
    zzblreset =  string.char(addr,Registers.SOFT_RESET,reset[1],reset[2],reset[3])
    uart.write(uartid, zzblreset..BLCheckSum(zzblreset))

    uart.write(uartid,string.char(addr,Registers.MODE, 0x00))
    return RET_POW_SUC
end

-- b1 根据用户输入获取电量信息
local function get_electricity_data(user_input)
    log.info("crypto.hash_update(stream,data)", user_input)
    local addr = 0x50 | device_addresses[(user_input + 1) // 2] -- 假设device_addresses是之前定义的设备地址数组
    local cmd = string.char(addr,0xAA)
    log.info("cmd", cmd)
    uart.write(uartid, cmd)
    log.info("1根据用户输入获取电量信息",user_input)
    log.info("等待串口返回数据=",bl0939.wait_time)
    local result ,id, len  = sys.waitUntil("uart2read", bl0939.wait_time)
    log.info("2等待串口返回数据=")
    if result == true then -- 确保接收到的数据长度足够
        local data = uart.read(id, len)
        log.info("b1 data =  ",data:toHex())
        local is_valid =  BLCheckSum(data, addr,len-1)
        log.info("1. received_checksum", is_valid)
        log.info("2. received_checksum", string.format("%x", is_valid))
        log.info("3. received_checksum", data:byte(-1))
        if is_valid== data:byte(-1) then
            print("校验和正确")
            -- 校验和正确，解析数据
            local head = data:byte(1)
            log.info("head", head)
                -- 电压系数	17827.9801
                -- 电流系数	266013.1363
                -- 功率系数	740.9100477
                -- 电能系数	6359.281949
            data = {string.byte(data, 1, #data)}
            log.info("4. 电流系数")
            log.info("4. 电流系数",((data[7] <<16)+ (data[6] <<8) +data[5])/266013.1363)
            power_info.IA_RMS = 0
            log.info("4. 电流系数")
            power_info.IA_RMS= ((data[7] <<16)+ (data[6] <<8) +data[5])/266013.1363   -- A 通道电流有效值寄存器，无符号  0x000000
            power_info.IB_RMS= ((data[10]<<16)+ (data[9] <<8) +data[8])/266013.1363   -- B 通道电流有效值寄存器，无符号  0x000000
            -- 电压等于  V_RMS/电压系数
                -- 电压系数 = 51229
            log.info("电压系数",((data[13]<<16)+ (data[12] <<8) +data[11])/17827.9801)
            power_info.V_RMS=((data[13]<<16)+ (data[12] <<8) +data[11])/17827.9801  -- 电压有效值寄存器，无符号      0x000000
            --  Registers.IB_FAST_RMS= (data:byte(14) << 16) + (data:byte(15) << 8) + data:byte(16) -- B 通道快速有效值，无符号      0x000000
            -- 当前功率 = A_WATT/功率系数
            -- 功率系数 =  740.9100477
            power_info.A_WATT= ((data[19]<<16)+ (data[18] <<8) +data[17])/740.9100477
            -- A 通道有功功率寄存器，有符号  0x000000
            power_info.B_WATT= ((data[20]<<16)+ (data[21] <<8) +data[22])/740.9100477
            -- B 通道有功功率寄存器，有符号  0x000000

            power_info.CFA_CNT= ((data[25]<<16)+ (data[24] <<8) +data[23])       -- A 通道有功电能脉冲计数，无符号  0x000000
            power_info.CFB_CNT= ((data[28]<<16)+ (data[27] <<8) +data[26])       -- B 通道有功电能脉冲计数，无符号  0x000000
            -- Registers.A_CORNER=   -- A 通道电流电压波形相角寄存器  0x0000
            -- Registers.B_CORNER=   -- B 通道电流电压波形相角寄存器  0x0000
            --Registers.TPS1= (data:byte(29) << 8) + data:byte(30) -- B 通道电流电压波形相角寄存器  0x000
            --Registers.TPS2= (data:byte(32) << 8) + data:byte(33)  -- 外部温度检测寄存器，无符号    0x000
            --  local checksum = data:byte(34)

            return power_info, true
        else
            print("Checksum error")
            return nil, false
        end
    else
        print("没等到串口数据返回")
        return nil, false
    end
end

-- 获取通道的功率值     -- 是否检测空载
function get_electricity_Watt(number,IsnoLoadDetected)
    log.info("获取通道的功率值",number)
    -- 这里应该是一直查询的，在空载等待时间内。
    local startTime = os.time() -- 记录开始时间
    log.info("开始时间".. startTime)
    for k=1, 400 do
        log.info("执行第",k,"次")
        print("记录开始时间", os.time() - startTime)
        local data,result =  get_electricity_data(number)
        if result == false then
            log.info("获取数据失败")
             goto continue
        end
        log.info("get_electricity_data(number) = ",json.encode(data))


        -- 电压系数	17827.9801
        -- 电流系数	266013.1363
        -- 功率系数	740.9100477
        -- 电能系数	6359.281949
        -- 电压等于  V_RMS/电压系数
                -- 电压系数 = 17827.9801

        -- 电流等于  IA_RMS/电流系数
                -- 电流系数 = 266013.1363

        -- 当前功率 = A_WATT/功率系数
                -- 功率系数 =  740.9100477
        -- 上电后累计电量
            -- 累计电量  CFA_CNT/每个电能脉冲对应的电量(KW.h)
            -- 	6359.281949 度
            -- 每个电能脉冲对应的电量 =0.000157
        -- 问题 CFA_CNT  如何清零，没有清零， 最多能报错13度电，断电脉冲清零。
        log.info("A通道的功率值")
        log.info("系统配置的值",device_config.min_power)

        if number % 2 == 1  then
            log.info("A通道的功率值",data.A_WATT)
            -- 判断是否大于最小功率值
            if data.A_WATT >= device_config.min_power or IsnoLoadDetected  then
                log.info("A通道的功率值",data.A_WATT)
                return true,data.A_WATT,data.IA_RMS,data.V_RMS, data.CFA_CNT
            else
                --playVoice(5+((tonumber(orderInfo.socket_number,16)-1)*6))
                playVoice(5+((number-1)*6))
            end
        else
            if data.A_WATT >= device_config.min_power or IsnoLoadDetected then
                -- sys.publish("WaitingForChargingPower",data.B_WATT, data.IB_RMS, data.V_RMS, data.CFB_CNT)
                return true,data.B_WATT, data.IB_RMS, data.V_RMS, data.CFB_CNT
            else
                --playVoice(5+((tonumber(orderInfo.socket_number,16)-1)*6))
                playVoice(5+((number-1)*6))
            end
        end
        ::continue::
        if os.time()-startTime >= device_config.idle_wait_time*50 then
             -- 超时退出
            log.info("超时退出")
            return false, 0,0,0,0
        end
        sys.wait(4000)  -- 等待5秒后，获取功率值 或者写一个循环获取功率值。
    end

end

--sys.timerLoopStart(uart.write,1000, uartid, "testtesttesttesttesttest")
-- 示例：获取地址为0x50的A通道的电量数据
-- hh = 1
-- sys.timerLoopStart(function()
--     get_electricity_data(hh)
--     hh = hh + 1
--     if hh == 11 then
--         hh = 1
--     end
-- end,6000)
return  bl0939
