    -- 将当前日期转换为 CP56Time2a 时间戳的函数 不计算星期

    function isPlugged()
        -- log.debug("adc", "adc 0 =" ..adc.get(1))
        local is_plugged = false
        local condition = 1500
        --  是未插枪
        if condition >=  2800 then
            is_plugged = false
            print("7777777")
        else
            -- 是插枪
            is_plugged = true
            print("444444444")
        end
        return is_plugged
    end
    local hah = isPlugged()
    hah = true and "01" or "00"
print("hah =".. hah )
print(true and "01" or "00"  )
print(true and "01" or "00"  )
   -- 假设这是一个函数，第二个参数可传可不传
function someFunction(arg1, arg2)
    if arg2 == nil then
        -- 处理第二个参数未传入的情况
        arg2 = "默认值"
    end
    -- 继续函数的逻辑
    print("第一个参数: ", arg1)
    print("第二个参数: ", arg2)
end

-- 调用函数，只传第一个参数
someFunction("只传第一个参数")

-- 调用函数，传入两个参数
someFunction("传入两个参数", "这是第二个参数")



    function convertToCP56Time2a()
        -- 获取当前时间
        local now = os.time()
        local timeTable = os.date("*t", now)
        -- 毫秒部分，将秒转换为毫秒
        local milliseconds = timeTable.sec * 1000
        -- 分钟部分
        local minutes = timeTable.min
        -- 小时部分
        local hours = timeTable.hour
        -- 天部分
        local days = timeTable.day
        -- 月部分
        local months = timeTable.month
        -- 年部分，取后两位
        local years = tonumber(os.date("%y", now))
        --输出时间 YYYY-MM-DD HH:MM:SS
        print("输出开始时间"..string.format("%04d-%02d-%02d %02d:%02d:%06.3f", years, months, days, hours, minutes, milliseconds / 1000))


        -- 组装 CP56Time2a 各部分
        -- 毫秒（16 位）
        local msBytes = string.pack(">I2", milliseconds)
        -- 分钟（6 位有效 + 1 位无效标志，设为 0 表示有效）
        local minByte = string.char((minutes & 0x3F) | 0x00)
        -- 小时（5 位）
        local hourByte = string.char(hours & 0x1F)
        -- 天（5 位 + 1 位工作日标志，设为 0 表示非工作日）
        local dayByte = string.char((days & 0x1F) | 0x00)
        -- 月（4 位）
        local monthByte = string.char(months & 0x0F)
        -- 年（7 位）
        local yearByte = string.char(years & 0x7F)

        -- 组合成 7 字节的 CP56Time2a 时间戳
        local cp56Time2a = msBytes .. minByte .. hourByte .. dayByte .. monthByte .. yearByte

        -- 将字节转换为十六进制字符串
        local hexString = ""
        for i = 1, #cp56Time2a do
            local byte = string.byte(cp56Time2a, i)
            hexString = hexString .. string.format("%02X", byte)
        end

        return hexString
    end

    -- 将 CP56Time2a 时间戳转换为时间的函数
    function stringtoCP56Time2a(cp56Time2aHex)
        -- 示例 CP56Time2a 时间戳（十六进制字符串）
        -- local cp56Time2aHex = "13B70602730219"  -- 请替换为实际的时间戳
        -- 将十六进制字符串转换为字节序列
        local bytes = {}
        for i = 1, #cp56Time2aHex, 2 do
            local byteHex = string.sub(cp56Time2aHex, i, i + 1)
            local byte = tonumber(byteHex, 16)
            table.insert(bytes, byte)
        end

        -- 解析毫秒（16 位）
        local milliseconds = (bytes[1] * 256) + bytes[2]

        -- 解析分钟（6 位有效，忽略无效标志位）
        local minutes = bytes[3] & 0x3F

        -- 解析小时（5 位）
        local hours = bytes[4] & 0x1F

        -- 解析天（取低 5 位）
        local days = bytes[5] & 0x1F

        -- 解析月（4 位）
        local months = bytes[6] & 0x0F

        -- 解析年（7 位）
        local years = bytes[7] & 0x7F

        -- 年份处理，这里默认是 2000 年之后
        local fullYear = 2000 + years

        -- 组装时间字符串
        local timeString = string.format("%04d-%02d-%02d %02d:%02d:%06.3f", fullYear, months, days, hours, minutes, milliseconds / 1000)

        return timeString
    end


    -- 计算从指定开始日期到当前系统时间经过的分钟数
    function calculateElapsedMinutes(startDateStr)
        -- 将输入的日期字符串解析为时间表
        local pattern = "(%d+)-(%d+)-(%d+) (%d+):(%d+):(%d+)"
        local year, month, day, hour, minute, second = startDateStr:match(pattern)
        if not year then
            print("日期格式错误，正确格式应为 'YYYY-MM-DD HH:MM:SS'")
            return nil
        end

        -- 创建开始日期的时间表
        local startTimeTable = {
            year = tonumber(year),
            month = tonumber(month),
            day = tonumber(day),
            hour = tonumber(hour),
            min = tonumber(minute),
            sec = tonumber(second)
        }

        -- 获取开始日期的时间戳
        local startTime = os.time(startTimeTable)

        -- 获取当前系统时间的时间戳
        local currentTime = os.time()

        print("startDateStr =", startDateStr)
        -- 输出年-月-日 时:分:秒 格式
        print("currentTime =", os.date("%Y-%m-%d %H:%M:%S", currentTime))
        print("startTime   =", os.date("%Y-%m-%d %H:%M:%S", startTime))
        -- 计算时间差（秒）
        local elapsedSeconds = currentTime - startTime
        -- 将秒转换为分钟
        local elapsedMinutes =math.floor( elapsedSeconds / 60)
        print("充电时间Elapsed minutes:", elapsedMinutes)
        return elapsedMinutes
    end





    start_time ="98581A0A0B0319"--  98581A0A0B0319  convertToCP56Time2a()

    local startDate = stringtoCP56Time2a(start_time)
    bb = string.format("%04X", calculateElapsedMinutes(startDate))   --累计充电时间分钟


-- 获取当前系统时间的时间戳
local currentTime = os.time()

-- 输出年-月-日 时:分:秒 格式
-- 修正：使用 os.date 函数格式化时间戳
print("currentTime   =", os.date("%Y-%m-%d %H:%M:%S", currentTime))


orderinfo=  {
    old_electricity= 0,
    remaining_time= "0000",
    peak_amount= "00000000",
    hardware_fault= "0000",
    soc= "00",
    valley_electricity_with_loss= "00000000",
    gun_num= "01",
    gun_start= "03",
    peak_unit_price= 1.6999999,
    output_I= "000A",
    cumulative_charging_time= "FFFFFE32",
    flat_electricity= "00000000",
    peak_voltage_amount= "00000000",
    electric_meter_total_start_value= "0000000000",
    output_voltage= "0899",
    end_time= "7D001F080B0319",
    transaction_id= "612900786111130125031108121302D3",
    valley_unit_price= 1.2000000,
    flat_electricity_with_loss= "00000000",
    total_electricity_with_loss= "00000000",
    end_times= 1741653089,
    electric_meter_total_end_value= 1200,
    gun_cable_temperature= "00",
    charged_amount= "00000000",
    failure_reason= 0,
    physical_card= "0000000000000000",
    start_result= 1,
    switch_status= "01",
    end_number= 190,
    flat_unit_price= 1.4000000,
    start_time= "46500C080B0319",
    valley_electricity= "00000000",
    physical_card_number= "0000000000000000",
    flat_amount= "00000000",
    total_electricity= "00000000",
    peak_electricity= "00000000",
    is_gun_plugged= "01",
    peak_voltage_electricity= "00000000",
    battery_pack_max_temperature= "00",
    stop_reason= "00",
    balance= "D0070000",
    station_id= "61290078611113",
    Trade_mark= "01",
    valley_amount= "00000000",
    VIN= "0000000000000000000000000000000000",
    peak_voltage_electricity_with_loss= "00000000",
    peak_electricity_with_loss= "00000000",
    transaction_date_time= "00000000000000",
    is_gun_homing= "02",
    transaction_identifier= "01",
    gun_cable_code= "0000000000000000",
    loss_charged_degree= "00000000",
    peak_voltage_unit_price= 1.9000000,
    logic_card= "0000000000000000",
    charged_degree= "000004B0"
}

Agreement = {
    header = "68", -- 帧头8位  666688880012010A777720 20位    22+20 = 42
    len = 0x0000, -- 帧长 4 位 Short
    seq = 0x0000, --序列号预
    encrypt = 0x00,    -- 加密 0x00 不加密 0x01 加密

    protocol_Ver = 0x01, -- 协议版本	0x01 2位
    comm_Flag = 0x0A, -- 通讯标识		0A  收到 0b 回复b0
    msg_ID = "7777", -- 消息ID 7777 随机数   --同一个交互请求相同
    rewire_number = 0x00, -- 重发次数 2位
    dev_ID_Len = 20, -- 设备 ID 长度	4位
    dev_ID = "444444", -- 设备 ID  14位
    instruction_mark = "A001", -- 指令标识	 4位	 Instruction Mark
    cmd_Content = "", -- 指令内容
    check_Sum = "" -- 校验值 4位
}



heh = orderinfo.transaction_id
..Agreement.dev_ID
..orderinfo.gun_num
..orderinfo.start_time
..orderinfo.end_time

..string.format("%04x",math.floor(orderinfo.peak_unit_price*1000))     -- 尖单价
..string.format("%04x",orderinfo.peak_electricity)    -- 尖电量
..orderinfo.peak_electricity_with_loss      -- 计损尖电量
..orderinfo.peak_amount      -- 尖金额

..string.format("%04x",math.floor(orderinfo.peak_voltage_unit_price*1000))      -- 峰单价
..string.format("%04x",orderinfo.peak_voltage_electricity)     -- 峰电量
..orderinfo.peak_voltage_electricity_with_loss     -- 计损峰电量
..orderinfo.peak_voltage_amount    -- 峰金额

..string.format("%04x",math.floor(orderinfo.flat_unit_price*1000))    -- 平单价
..string.format("%04x",orderinfo.flat_electricity)    -- 平电量
..orderinfo.flat_electricity_with_loss    -- 计损平电量
..orderinfo.flat_amount    -- 平金额

..string.format("%04x",math.floor(orderinfo.valley_unit_price*1000))    -- 谷单价

..string.format("%04x",orderinfo.valley_electricity)    -- 谷电量
..orderinfo.valley_electricity_with_loss    -- 计损谷电量
..orderinfo.valley_amount    -- 谷金额

..orderinfo.electric_meter_total_start_value     -- 电表总起值 10位
..string.format("%010x",orderinfo.electric_meter_total_end_value)     -- 电表总止值
..orderinfo.total_electricity    -- 总电量
..orderinfo.total_electricity_with_loss    -- 计损总电量
..orderinfo.charged_amount    -- 消费金额
..orderinfo.VIN    -- 电动汽车唯一标识
..orderinfo.transaction_identifier    -- 交易标识
..orderinfo.transaction_date_time   -- 交易日期、时间
..orderinfo.stop_reason    -- 停止原因
..orderinfo.physical_card_number    -- 物理卡号


heh = orderinfo.transaction_id
print("transaction_id: " .. orderinfo.transaction_id)
heh = heh .. Agreement.dev_ID
print("dev_ID: " .. Agreement.dev_ID)
heh = heh .. orderinfo.gun_num
print("gun_num: " .. orderinfo.gun_num)
heh = heh .. orderinfo.start_time
print("start_time: " .. orderinfo.start_time)
heh = heh .. orderinfo.end_time
print("end_time: " .. orderinfo.end_time)

local peak_unit_price_hex = string.format("%04x", math.floor(orderinfo.peak_unit_price * 1000))
heh = heh .. peak_unit_price_hex
print("peak_unit_price: " .. peak_unit_price_hex)
local peak_electricity_hex = string.format("%04x", orderinfo.peak_electricity)
heh = heh .. peak_electricity_hex
print("peak_electricity: " .. peak_electricity_hex)
heh = heh .. orderinfo.peak_electricity_with_loss
print("peak_electricity_with_loss: " .. orderinfo.peak_electricity_with_loss)
heh = heh .. orderinfo.peak_amount
print("peak_amount: " .. orderinfo.peak_amount)

local peak_voltage_unit_price_hex = string.format("%04x", math.floor(orderinfo.peak_voltage_unit_price * 1000))
heh = heh .. peak_voltage_unit_price_hex
print("peak_voltage_unit_price: " .. peak_voltage_unit_price_hex)
local peak_voltage_electricity_hex = string.format("%04x", orderinfo.peak_voltage_electricity)
heh = heh .. peak_voltage_electricity_hex
print("peak_voltage_electricity: " .. peak_voltage_electricity_hex)
heh = heh .. orderinfo.peak_voltage_electricity_with_loss
print("peak_voltage_electricity_with_loss: " .. orderinfo.peak_voltage_electricity_with_loss)
heh = heh .. orderinfo.peak_voltage_amount
print("peak_voltage_amount: " .. orderinfo.peak_voltage_amount)

local flat_unit_price_hex = string.format("%04x", math.floor(orderinfo.flat_unit_price * 1000))
heh = heh .. flat_unit_price_hex
print("flat_unit_price: " .. flat_unit_price_hex)
local flat_electricity_hex = string.format("%04x", orderinfo.flat_electricity)
heh = heh .. flat_electricity_hex
print("flat_electricity: " .. flat_electricity_hex)
heh = heh .. orderinfo.flat_electricity_with_loss
print("flat_electricity_with_loss: " .. orderinfo.flat_electricity_with_loss)
heh = heh .. orderinfo.flat_amount
print("flat_amount: " .. orderinfo.flat_amount)

local valley_unit_price_hex = string.format("%04x", math.floor(orderinfo.valley_unit_price * 1000))
heh = heh .. valley_unit_price_hex
print("valley_unit_price: " .. valley_unit_price_hex)
local valley_electricity_hex = string.format("%04x", orderinfo.valley_electricity)
heh = heh .. valley_electricity_hex
print("valley_electricity: " .. valley_electricity_hex)
heh = heh .. orderinfo.valley_electricity_with_loss
print("valley_electricity_with_loss: " .. orderinfo.valley_electricity_with_loss)
heh = heh .. orderinfo.valley_amount
print("valley_amount: " .. orderinfo.valley_amount)

heh = heh .. orderinfo.electric_meter_total_start_value
print("electric_meter_total_start_value: " .. orderinfo.electric_meter_total_start_value)
local electric_meter_total_end_value_hex = string.format("%010x", orderinfo.electric_meter_total_end_value)
heh = heh .. electric_meter_total_end_value_hex
print("electric_meter_total_end_value: " .. electric_meter_total_end_value_hex)
heh = heh .. orderinfo.total_electricity
print("total_electricity: " .. orderinfo.total_electricity)
heh = heh .. orderinfo.total_electricity_with_loss
print("total_electricity_with_loss: " .. orderinfo.total_electricity_with_loss)
heh = heh .. orderinfo.charged_amount
print("charged_amount: " .. orderinfo.charged_amount)
heh = heh .. orderinfo.VIN
print("VIN: " .. orderinfo.VIN)
heh = heh .. orderinfo.transaction_identifier
print("transaction_identifier: " .. orderinfo.transaction_identifier)
heh = heh .. orderinfo.transaction_date_time
print("transaction_date_time: " .. orderinfo.transaction_date_time)
heh = heh .. orderinfo.stop_reason
print("stop_reason: " .. orderinfo.stop_reason)
heh = heh .. orderinfo.physical_card_number
print("physical_card_number: " .. orderinfo.physical_card_number)
print("heh: " .. heh)

