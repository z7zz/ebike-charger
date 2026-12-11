require "config"
local im12b1b = {}

-- 测试数据
akWh = 0

-- 串口配置
local uartid = 2
local WAIT_TIME = 6 * 1000  -- 等待响应超时时间(ms)

-- 命令定义
local CMD = {
    -- 读/写
    READ_WRITE = 0x03,      -- 读/写命令
    WRITE_WRITE = 0x10,     -- 写/写命令
    ADDR = 0x01,            -- 地址
}

-- 寄存器地址定义
local REGISTER_ADDRESSES = {
    voltage = "0048",       --电压
    current = "0049",       --电流
    active_power = "004A",  -- 功率
    active_energy = "004B",  -- 电能
    power_factor = "004C",  -- 功率因数
    co2_emission = "004D",  -- CO2排放
    temperature = "004E",   -- 温度
    frequency = "004F",     -- 频率
    address_baud_rate = "0004"  -- 地址和波特率
}

-- 初始化串口
uart.setup(
    uartid,
    4800,   -- IM12B1B使用9600波特率
    8,      -- 数据位
    1       -- 停止位
)

-- sys.timerLoopStart(uart.write,3000, uartid, "000000000000000000000000000000000000000")

-- 串口接收回调
uart.on(uartid, "receive", function(id, len)
    log.info(uartid.."收到数据了")
    log.info(uartid.."收到数据了" .. id .. " " .. len)
    sys.publish("uart_recv",  len)
end)

uart.on(uartid, "sent", function(id)
    log.info("发送数据了………… 11")
    log.info("uart", "sent", id)
end)

-- 计算校验和
local function calculateCRC(data)
    print("计算校验和")
    print("data:", data)
    print("data:toHex() =",data:toHex())

    local crc = 0xFFFF
    for i = 1, #data do
        crc = crc ~ data:byte(i)
        for j = 1, 8 do
            if (crc & 0x01) ~= 0 then
                crc = (crc >> 1) ~ 0xA001
            else
                crc = crc >> 1
            end
        end
    end
    print("计算校验和end")
    return crc
end

-- 构建命令帧
local function buildFrame(addr, cmd, jcq,data)
    -- 读取  地址 命令 起始地址(高位在前 48 - 4F) 寄存器数(高位在前)  8
    --       01   03    0048
     local frame = string.char(addr)      -- 地址
     frame = frame..string.char(cmd)      -- 命令字
     frame = frame..string.fromHex(jcq..data) -- 寄存器地址 和 数据
     print(" frame:toHex() =",frame:toHex())
    local crc = calculateCRC(frame)
    frame = frame .. string.char(crc & 0xFF, (crc >> 8) & 0xFF)  -- CRC校验
    return frame
end

-- 解析返回数据
local function parseResponse(data)
    -- 例子 data =  01H 03H 20H 00 21 8D D8 00 01 38 75 01 0C 63 08 00 00 00 5A 00 00 03 E8 00 00 00 59 00 00 0C CB 00 00 13 88  1BH,C2H
    -- 举例：电压实际值计算= HEX2DEC(00 21 8D D8)十六进制转十进制 x 0.0001V单位 = 219.9000V
    if #data < 25 then
        return false,  "data length error"
    end
    -- 检查CRC
    local received_crc = (data:byte(-1) << 8) | data:byte(-2)
    local calculated_crc = calculateCRC(data:sub(1, -3))
    if received_crc ~= calculated_crc then
        print("CRC校验失败")
        return false, "crc error"
    end
    -- 解析数据
    local result = {
        V =  math.floor((data:byte(4*1+0) * 256 * 256 * 256 +  -- 高位在前
                  data:byte(4*1+1) * 256 * 256 +
                  data:byte(4*1+2) * 256 +
                  data:byte(4*1+3)) * 0.001),            -- 电压，单位V  0.0001 精确到小数点后一位；待机置零 2,199,000 * 0.001 = 2199V

        I = math.floor((data:byte(8) * 256 * 256 * 256 +  -- 高位在前
                  data:byte(9) * 256 * 256 +
                  data:byte(10) * 256 +
                  data:byte(11)) * 0.001) ,           -- 电流，单位A

        W = math.floor((data:byte(12) * 256 * 256 * 256 +   -- 高位在前
                data:byte(13) * 256 * 256 +
                data:byte(14) * 256 +
                data:byte(15)) * 0.001) ,             -- 功率，单位W

        kWh = math.floor((data:byte(16) * 256 * 256 * 256 +  -- 高位在前
                 data:byte(17) * 256 * 256 +
                 data:byte(18) * 256 +
                 data:byte(19))) ,            -- 电能，单位kWh 0.0001KWh   --  精确到4位小数 1200 = 0.12KWH

         C = math.floor((data:byte(16) * 256 * 256 * 256 +  -- 高位在前
                 data:byte(17) * 256 * 256 +
                 data:byte(18) * 256 +
                 data:byte(19)) * 0.01)            -- 摄氏度 °
    }

    math.randomseed(os.time())
    result.V =  2201
    result.I = math.random(0, 300)
    result.W = math.floor(2200*result.I*0.1)
    -- 计算 5 分钟的耗电量
    local time_in_hours = 2 / 60  -- 5 分钟转换为小时
    local linshikwh = math.floor(result.W * time_in_hours *10)  --"kWh":1200= 0.12
    result.kWh =linshikwh + akWh
    akWh=result.kWh

    return true,result
end

-- 获取电量信息
function get_electricity_data()
    print("获取电量信息")
    addr = addr or 0x01  -- 默认地址为1
    -- 读取  地址 命令 起始地址(高位在前 48 - 4F) 寄存器数(高位在前)  8
    --       01   03    0048
    -- 01 03 00 48 00 08 C4 1A
    -- 发送读取命令
    local Is_bool = false
    local results
    for k=1 , 4 do
        local frame = buildFrame(0x01, CMD.READ_WRITE,REGISTER_ADDRESSES.voltage, "0008")
        print("发送读取命令")
        print("frame:toHex() =",frame:toHex())
        uart.rxClear(uartid)
        uart.write(uartid, frame)
        print("等待响应")
        -- 等待响应
        local result,len = sys.waitUntil("uart_recv", WAIT_TIME)
        if not result then
            Is_bool = false
            results = "timeout"
        end
        local data = uart.read(uartid, len)
        print("获取电量信息 uart_recv:", result, data:toHex(), len)
        local Is_bool,result = parseResponse(data)
        if Is_bool== true then
            return Is_bool,result
        else
            print("第",k,"次获取电量信息失败")
            sys.wait(1000)
        end
    end
    return Is_bool,results
end

-- 清除电能计数
function clear_energy()
    akWh = 0
    print("清除电能计数")
    addr = addr or 0x01  -- 默认地址为1
    -- 地址001 命令10  起始地址004B  寄存器数 0002  字节数 04 数据段  0000 0000
   --  主机写数据帧：01 10 004B 00 0204 0000 0000 B62C
    -- 发送清除命令 00020400
    uart.rxClear(uartid)
    local frame = buildFrame(CMD.ADDR, CMD.WRITE_WRITE,REGISTER_ADDRESSES.active_energy,"00020400000000")
    uart.write(uartid, frame)
    log.info("等待响应")
    -- 等待响应
    local result,  len = sys.waitUntil("uart_recv", WAIT_TIME)
    print("uart_recv:", result,  len)
    if not result then
        print("11111uart_recv timeout")
        return false, "timeout"
    end
    local data = uart.read(uartid, len)
    print("uart_recv:", data:toHex())
    if #data >= 5 then
        return true, "success"
    end

    return false, "failed"
end



-- -- 获取通道的功率值
-- function get_electricity_Watt(number, IsnoLoadDetected)
--     log.info("获取通道的功率值", number)
--     local startTime = os.time()

--     for k = 1, 400 do
--         log.info("执行第", k, "次")
--         local data, result = im12b1b.get_electricity_data(number)

--         if not data then
--             log.info("获取数据失败:", result)
--             goto continue
--         end

--         log.info("获取到的数据:", json.encode(data))

--         -- 判断是否大于最小功率值
--         if data.power >= device_config.min_power or IsnoLoadDetected then
--             return true, data.power, data.current, data.voltage, data.energy
--         else
--             playVoice(5 + ((number-1) * 6))
--         end

--         ::continue::
--         if os.time() - startTime >= device_config.idle_wait_time * 50 then
--             log.info("超时退出")
--             return false, 0, 0, 0, 0
--         end

--         sys.wait(4000)
--     end

--     return false, 0, 0, 0, 0
-- end

return im12b1b
