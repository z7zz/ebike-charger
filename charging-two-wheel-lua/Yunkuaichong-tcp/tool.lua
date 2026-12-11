

-- CRC-16/MODBUS 正确实现
 function crc16_modbus(data)
    local crc = 0xFFFF
    for i = 1, #data do
        crc = crc ~ data:byte(i)
        for _ = 1, 8 do
            local bit = crc & 0x0001
            crc = crc >> 1
            if bit ~= 0 then
                crc = crc ~ 0xA001
            end
        end
    end
    return crc
end

-- #region Hxe 转换 计算 反转大小端

    -- BIN码转为Hex
    -- @param hexStr hex字符串
    -- @return
    function binToHex(hexStr)
        -- hex长度
        local binStr = ""
        for i = #hexStr, 1, -2 do
            binStr = binStr .. string.sub(hexStr, i - 1, i)
        end
        return binStr
    end

    ---判断是否为0，为零直接返回0，不为零则将结果除以10000，
    -- @param val 数值
    -- @return
    function checkVal(val)
        -- val 为字符类型，需要转换为数字，大小点转换，用binToHex 函数
        if type(val) == "string" then
            val = tonumber(binToHex(val), 16)
        end
        if val == 0 then
            return 0
        else
            return val / 100000.0
        end
    end

-- #endregion

-- #region 时间 日期 处理

    -- 将当前日期转换为 CP56Time2a 时间戳的函数 不计算星期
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
        -- 假设时区偏移量为 0（可根据实际情况调整）
        local offset = 8
        -- 应用时区偏移量
        startTime = startTime - (offset * 3600)
        -- 输出年-月-日 时:分:秒 格式
        print("currentTime =", os.date("%Y-%m-%d %H:%M:%S", currentTime))
        print("偏移后 startTime   =", os.date("%Y-%m-%d %H:%M:%S", startTime))
        -- 计算时间差（秒）
        local elapsedSeconds = currentTime - startTime
        -- 将秒转换为分钟
        local elapsedMinutes = math.floor(elapsedSeconds / 60)
        print("充电时间Elapsed minutes:", elapsedMinutes)
        return elapsedMinutes
    end


        -- 将日期字符串转换为时间戳的函数
    -- @param date_str 日期字符串，格式为 "YYYY-MM-DD HH:MM:SS"
    -- @return 时间戳，单位为秒
    function dateStringToTimestamp(date_str)
        --local date_str = "2025-03-04 16:39:49.758"
        -- 解析日期字符串
        local pattern = "(%d+)-(%d+)-(%d+) (%d+):(%d+):(%d+)"
        local year, month, day, hour, minute, second = date_str:match(pattern)
        if not year then
            print("日期格式错误，正确格式应为 'YYYY-MM-DD HH:MM:SS'")
            return nil
        end
        -- 创建时间表格
        local time_table = {
            year = tonumber(year),
            month = tonumber(month),
            day = tonumber(day),
            hour = tonumber(hour),
            min = tonumber(minute),
            sec = tonumber(second)
        }
        -- 生成时间戳
        return os.time(time_table)
    end

    -- 获取当前时间段编号 48段
    function getCurrentTimeSegment()
        local now = os.date("*t")  -- 获取当前时间表
        local totalMinutes = now.hour * 60 + now.min
        return math.floor(totalMinutes / 30) + 1
    end

--#endregion


-- #region 消息队列

    local messageQueue = {}

    -- 向消息队列中添加消息
    function enqueue(message)
        -- 先判断消息队列是否已满
        if #messageQueue >= 50 then
            return false
        end
        -- 执行拆包分包的问题
        handle_packets(message)
        -- table.insert(messageQueue, message)
    end

    -- 从消息队列中取出消息
    function dequeue()
        if #messageQueue > 0 then
            return table.remove(messageQueue, 1)
        else
            return nil
        end
    end

    local buffer = ""
    -- 处理拆包分包的问题
    function handle_packets(new_data)
        new_data = new_data:toHex()
        -- 将新数据追加到缓冲区
        buffer = buffer .. new_data

        while true do
            -- 查找起始标志 "68"
            local start_pos = string.find(buffer, "68", 1, true)
            if not start_pos then
                break
            end
            -- 检查是否有足够的数据来读取长度信息
            if start_pos + 3 > #buffer then
                break
            end
            -- 读取数据长度（这里假设是十六进制表示的长度）
            local length_str = string.sub(buffer, start_pos + 2, start_pos + 3)
            local length = tonumber(length_str, 16)
            if not length then
                -- 跳过当前起始标志，继续查找下一个
                buffer = string.sub(buffer, start_pos + 1)
                goto continue
            end
            -- 计算完整报文的结束位置
            local end_pos = start_pos + 2 + 2 + length * 2 - 1+4
            if end_pos <= #buffer then
                -- 提取完整报文
                local packet = string.sub(buffer, start_pos, end_pos)
                print("Received complete packet:", packet)
                table.insert(messageQueue, string.fromHex(packet))
                -- 从缓冲区中移除已处理的报文
                buffer = string.sub(buffer, end_pos + 1)
            else
                break
            end
            ::continue::
        end
    end

-- #endregion



