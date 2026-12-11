-- 自动低功耗, 轻休眠模式
-- Air780E支持uart唤醒和网络数据下发唤醒, 但需要断开sub,或者pm.power(pm.USB, false) 但这样也看不到日志了
-- pm.request(pm.LIGHT)
-- 根据自己的服务器修改以下参数
local mqtt_host = ""
local mqtt_port = 1883
local mqtt_isssl = false
local client_id =  mcu.unique_id():toHex() --  mobile.iccid()
local user_name = ""
local password = ""


local switch = require("switch")
require "config"
require "BL0939"

-- 联网之后 注册mqtt 连接服务器
sys.taskInit(function()
    playVoice(1)
    -- 等待联网
    local ret = sys.waitUntil("net_ready")
    -- 初始化kv数据库
    fskv.init()
    log.info("联网了")
    log.info("bsp", mcu.unique_id():toHex())
    device_id = mcu.unique_id():toHex()
    local client_id = device_id
    log.info("bsp", device_id)
    -- 下面的是mqtt的参数均可自行修改
    pub_topic = "/v1/" .. device_id .. "/up" -- /v1/898608300923C0062914/up
    sub_topic = "/v1/" .. device_id .. "/down"

    -- 打印一下上报(pub)和下发(sub)的topic名称
    -- 上报: 设备 ---> 服务器
    -- 下发: 设备 <--- 服务器
    -- 可使用 mqtt.x 等客户端进行调试
    log.info("mqtt", "pub", pub_topic)
    log.info("mqtt", "sub", sub_topic)

    -- 打印一下支持的加密套件, 通常来说, 固件已包含常见的99%的加密套件
    -- if crypto.cipher_suites then
    --     log.info("cipher", "suites", json.encode(crypto.cipher_suites()))
    -- end

    if mqtt == nil then
        while 1 do
            sys.wait(1000)
            log.info("bsp", "本bsp未适配 mqtt 库, 请查证")
        end
    end

    -------------------------------------
    -------- MQTT  --------------
    -------------------------------------
    mqttc = mqtt.create(nil, mqtt_host, mqtt_port)
    mqttc:auth(client_id, user_name, password) -- client_id必填,其余选填
    -- mqttc:keepalive(240) -- 默认值240s
    mqttc:autoreconn(true, 3000) -- 自动重连机制

    mqttc:on(function(mqtt_client, event, data, payload)
        -- 用户自定义代码
        log.info("mqtt", "event", event, mqtt_client, data, payload)
        if event == "conack" then
            -- 联上了
            log.info("mqtt", "连上了")
            sys.publish("mqtt_conack")
            mqtt_client:subscribe(sub_topic) -- 单主题订阅
            -- mqtt_client:subscribe({[topic1]=1,[topic2]=1,[topic3]=1})--多主题订阅
        elseif event == "recv" then
            log.info("mqtt", "downlink", "topic", data, "payload", payload)
            sys.publish("mqtt_payload", data, payload)
        elseif event == "sent" then
            log.info("mqtt", "sent", "pkgid", data)
            -- elseif event == "disconnect" then
            -- 非自动重连时,按需重启mqttc
            -- mqtt_client:connect()
        end
    end)

    -- mqttc自动处理重连, 除非自行关闭
    mqttc:connect()
    sys.waitUntil("mqtt_conack")
    while true do
        -- 等待其他task发送过来的上报信息
        local ret, topic, data, qos = sys.waitUntil("mqtt_pub", 300000)
        if ret then
            -- 提供关闭本while循环的途径, 不需要可以注释掉
            if topic == "close" then
                break
            end
            mqttc:publish(topic, data, qos)
        end
        -- 如果没有其他task上报, 可以写个空等待
        -- sys.wait(60000000)
    end
    mqttc:close()
    mqttc = nil

end)




-- 0.1 mqtt 发送信息
function send_data(Content)
    log.info("Content=", Content)
    Agreement.dev_ID =mcu.unique_id():toHex()
    Agreement.msg_ID = math.random (1000,9999)
    -- 生成协议
    local s = string.format("%02x", Agreement.protocol_Ver) .. string.format("%02x", Agreement.comm_Flag) ..
                  Agreement.msg_ID .. string.format("%02x", Agreement.rewire_number) ..
                  string.format("%02x", Agreement.dev_ID_Len) .. Agreement.dev_ID .. Agreement.instruction_mark ..Content
    log.info("ssssss = ", s)
    -- 转成16进制，还然计算crc
    local data = string.fromHex(s)
    Agreement.check_Sum = crypto.crc16_modbus(data)
    -- 转换为16进制的字符串
    log.info("crc16_modbus = ", string.format("%04x", Agreement.check_Sum))
    Agreement.len = string.format("%04x", string.len(s)+4)
    log.info("Agreement = ", Agreement.header .. Agreement.len .. s .. string.format("%04x", Agreement.check_Sum))
    -- sys.wait(3000)
    local mqttready = true
    while mqttready do
        if mqttc and mqttc:ready() then
            mqttready = false
            log.info("mqtt7777777", "mqttc:输出")
            -- pub_topic
            local pkgid = mqttc:publish(pub_topic, string.fromHex(
                Agreement.header .. Agreement.len .. s .. string.format("%04x", Agreement.check_Sum)))
            log.info("mqtt7777777", "mqttc:发送完成")
            -- local pkgid = mqttc:publish(topic2, data, qos)
            -- local pkgid = mqttc:publish(topic3, data, qos)
            else
                log.info("111111 mqtt ready = false")
                sys.wait(3000)
        end
    end
end

-- 0.2  等待获取到响应数据并进行解析
function get_mqttinfo()
    -- 等待这个消息，这个任务阻塞在这里了
    local result, data = sys.waitUntil("mqtt_news") -- 等待超时时间500ms，超过就返回false而且不等了
    if result then
        log.info("task3", "wait result", result, data)
        -- 解析服务器返回的数据
        local data_hex = data:toHex()
        log.info("data_hex = ", data_hex)
        log.info("1.1 len = ", #data_hex)
        if data_hex:sub(1, 8) == "66668888" then
            log.info("2.2 len = ", data_hex:sub(1, 8))
            log.info("3.3 len = ", data_hex:sub(9, 12))
            log.info("4.4 len = ", data_hex:sub(13, -5))
            log.info("5.5 1 len = ", data_hex:sub(-4))
            -- 获取到长度
            local strb = data_hex:sub(9, 12)
            log.info("6.5 len = ", tonumber(strb))
            -- tonumber
            -- if tonumber(strb) > 50 then
            -- else
            --     log.info("mqtt 注册长度错误 ", strb)
            -- end
            -- 重发次数
            data_hex:sub(25, 26)
            -- 判断设备号是否一致     data_hex:sub(25,44)
            if Agreement.dev_ID == data_hex:sub(27, 46) then
                log.info("设备号一致")
            else
                log.info("设备号不一致", data_hex:sub(27, 46))
                return nil
            end
            -- 转成16进制，还然计算crc
            -- local data = string.fromHex(s)
            -- Agreement.check_Sum = crypto.crc16_modbus(data)
            -- 获取到值进行crc校验
            local strss = data_hex:sub(13, -4)
            local data = string.fromHex(strss)
            local crc = crypto.crc16_modbus(data)
            log.info("crc = ", crc)
            local check_sum = data_hex:sub(-4)
            log.info("check_sum = ", check_sum)
            if string.lower(check_sum) == string.format("%04x", crc) then
                log.info("crc = ", crc)
            else
                log.info("出错了", "crc")
            end

            local content = data_hex:sub(51, -5)
            log.info("neirong = ", content)
            -- 指令 判断
            local strss = data_hex:sub(47, 50)
            log.info("strss = ", strss)
            if (strss == "A001") then
                log.info("指令 1", "注册") -- 注册    0A01    心跳
                getRegistratInfo(content)
            elseif (strss == "A002") then
                log.info("指令 1.1", "心跳") -- 0A02    心跳
                getHeartbeatReturn(content)
            elseif strss == "0B05" then
                log.info("指令 05", "3.平台下发开启充电指令 ") -- 下发充电    0B05    充电数据
                sendCharge(content)
                -- 4.计费模型下发/响应 平台 → 设备 0B04
            elseif strss == "0B04" then
                log.info("指令 04", "4.计费模型下发/响应 ") -- 计费模型下发/响应
                billingWay(content)
                -- 6.查询充电状态
            elseif strss == "0B06" then
                log.info("指令 06", "查询充电状态")
                queryChargeStatus(content,"B006")
            elseif strss == "0B07" then
                log.info("指令 06", "6.平台下发设备停止充电")
                stopCharge(content)
            elseif strss == "0B11" then
                log.info("指令 11", "11.查询设备信息11 ")
                queryDevInfo()
            elseif strss == "0B12" then
                log.info("指令 9", "9.查询通讯模块信息")
                queryCommModuleInfo()
            elseif strss == "0B13" then
                log.info("指令 13", "11.查询设备配置信息")
                queryDevConfigInfo()
            elseif strss == "0B14" then
                log.info("指令 14", "12.设置设备配置信息")
                setDevConfigInfo(content)
            elseif strss == "A017" then
                log.info("指令 17", "14.设备重启") --     0A17
                devRestart()
            elseif strss then
            else
                log.info("指令 4", "其他")
            end
            -- condition = false
            -- 心跳
        else
            log.info("出错了", "66668888")
        end
        -- 判断头文件，确认是正确的数据 66668888 ,校验数据
    else
        log.info("没有消息", "get_mqttinfo")
    end
end

-- 不断的调用
sys.taskInit(function()
    while true do
        get_mqttinfo()
    end
end)

-- 1.设备注册发送  0A01
function DevRegistrat()
    local condition = true
    -- 停止启动循环上报设备信息。
    -- sys.timerStop(devSendTimeLoop)
    isNotStartQueryChargeStatus = false
    while condition do
         buzz(1,2)
         log.info("StationProtocolResponse.login_result = ", StationProtocolResponse.login_result)

         log.info("1计费类型", Billingmodel.modelType)
        -- 判断注册状态，看是否进行注册。-- 10A77772086129007861111310F0001000100010A00008612900786111138612900786111130
        -- 生产数据
        Content = string.format("%02x", DeviceRegistrationInfo.signal_value) ..
                      string.format("%04x", DeviceRegistrationInfo.main_control_version) ..
                      string.format("%04x", DeviceRegistrationInfo.card_reader_version) ..
                      string.format("%04x", DeviceRegistrationInfo.communication_module_version) ..
                      string.format("%02x", DeviceRegistrationInfo.socket_count) ..
                      string.format("%02x", DeviceRegistrationInfo.device_type) ..
                      string.format("%02x", DeviceRegistrationInfo.self_check_result) ..
                      DeviceRegistrationInfo.sim_card_number .. DeviceRegistrationInfo.ccid ..
                      string.format("%02x", DeviceRegistrationInfo.operator_type)
        log.info("Content = ", Content)
        Agreement.instruction_mark = "0A01"
        send_data(Content)

        -- 获取到服务器返回的设备信息
        log.info("1.设备注册等待数据")

        -- 等待这个消息，这个任务阻塞在这里了
        if sys.waitUntil("RegistratInfo", 12000) then
            condition = false
            log.info("开始心跳", "开始心跳")
            -- return true ,nil
        end
    end
end

-- 1.1 注册信息-接收
function getRegistratInfo(content)
    -- 等待服务器返回数据
    -- 666688880064 01A07172000014 898604F81623D1456485 A001 66A9E5A400000000000000000000000000000000000000000000000000 339E
    log.info("开始心跳retcondition=", content)
    StationProtocolResponse.current_server_time = content:sub(1, 8) -- 1-9 当前服务器时间，Unix 时间戳，精度：秒
    StationProtocolResponse.login_result = content:sub(9, 10) -- 登陆结果，0x00：登陆成功，0x01：桩未注册，0x02：桩号重复，0x03：预留字段
    StationProtocolResponse.max_power = content:sub(11, 18) -- 设备最大功率，单位W（瓦）
    StationProtocolResponse.min_power = content:sub(19, 26) -- 设备最低功率，单位W（瓦）
    StationProtocolResponse.max_current = content:sub(27, 35) -- 设备最大电流，单位A（安培）27+8=32
    StationProtocolResponse.min_current = content:sub(36, 44) -- 设备最小电流，单位A（安培）
    StationProtocolResponse.max_voltage = content:sub(45, 53) -- 设备最大电压，单位V（伏特）
    StationProtocolResponse.min_voltage = content:sub(54, 62) -- 设备最小电压，单位V（伏特）

    if StationProtocolResponse.login_result == "00" then
        fskv.del("StationProtocolResponse")
        -- 保持注册信息
        fskv.set("StationProtocolResponse" , StationProtocolResponse)
        -- 返回注册结果、
        sys.publish("RegistratInfo")
    else
        log.info("出错了", "等待12秒之后再次进行注册 ")
    end
end

-- 1.3 通信主流程  注册+ 心跳 0A02
sys.taskInit(function()
    -- 等待设备联网之后的消息发过来之后运行
    sys.waitUntil("mqtt_conack")
    -- 注册
    DevRegistrat()
    playVoice(2)
    log.info("1", "注册结束")
    --12.1 读取配置信息，并加载到内存中
    loadDevConfigInfo()
    log.info("3", "读取配置信息，并加载到内存中")
    -- 获取之前的计费模型
    readBillingModel()
    log.info("4", "获取之前的计费模型")
    -- 注册完了之后，查询正在执行的订单, 进行结束订单，或者继续充电
    StartUpReportCharging()
    log.info("2", "注册完了之后，查询正在执行的订单, 进行结束订单，或者继续充电")
    -- devSendRealTimeChargeData()  -- 开启上报充电
    isNotStartQueryChargeStatus = true

    local condition = true
    local count = 0
    while condition do
        buzz(1,1)
        -- 66668888 0062 01a0 7172 0014 8986 0123 8017 0055 2726 a001 66a9 e5a4 0000 0000 0000 0000 0000 0000 0000 0000 0000 0000 0000 0000 00 ce61
        -- 8+4+2+2+4+4+20+4
        if StationProtocolResponse.login_result == "00" then
            -- 开始心跳发送
            log.info("getds18b20", getds18b20())
            Content = string.format("%02x", HeartbeatPacket.device_status)..
                        string.format("%08x", HeartbeatPacket.device_current)..
                        string.format("%08x", HeartbeatPacket.device_voltage)..
                        string.format("%08x", HeartbeatPacket.device_power)..
                        string.format("%04x", getds18b20()* 10)
            log.info("Content = ", Content)
            Agreement.instruction_mark = "0A02"
            send_data(Content)
            -- 等待这个消息，这个任务阻塞在这里了
            log.info("等待数据 = ", "777777777"..device_config.idle_wait_time)
            local result, data = sys.waitUntil("HeartbeatReturn", 2000)
            log.info("等待数据 结束 result = ", result)
            if result then
                log.info("开启上报充电,查看循环是否打开", sys.timerIsActive(devSendTimeLoop))
                -- 判断
                -- if sys.timerIsActive(devSendTimeLoop) then
                --     else
                --         devSendRealTimeChargeData()  -- 开启上报充电
                -- end
            else
                count= count + 1
                if count > 3 then

                end
            end
        else
            -- 注册
          --  DevRegistrat()
        end
        --  这里设置心跳等待时间
        sys.wait(device_config.heartbeat_interval)
    end
end)



--1.5 心跳--获取
function getHeartbeatReturn(content)
    log.info("getHeartbeatReturn", content)
    -- 等待服务器返回数据
    HeartbeatReturn.server_time = content:sub( 1,  8) -- 1-9 当前服务器时间，Unix 时间戳，精度：秒
    HeartbeatReturn.is_all_stop = content:sub( 9, 10) -- 全部通道停止充电，0x00：否，0x01：是
    HeartbeatReturn.stop_reason = content:sub(11, 12) -- 停止充电原因，0x0000：正常充电，其他按照故障码

    if  HeartbeatReturn.is_all_stop  == "01" then
        -- 停止所有充电
        stopReason = "0101"
        stopAllcharge(stopReason)
    end
    -- 返回收到心跳
    sys.publish("HeartbeatReturn")
end

-- 3.平台下发开启充电指令 平台 → 设备  0B05
function sendCharge(content)
    log.info("0B05", content)
    -- 下发充电
    -- 00 01 00 01 00 00 00 00 00 00 00 00 00AF 00AF jk123456789012345678 0064 6704 9C81 0000 00 01 00000001 00 0000 0000
    -- 6666 8888 007E 010a 7777 0014 898604f81623d1456485 0B05   00 01 00 01 00 00 00 00 00 00 00 00 00AF 00AF 77123456789012345678 0064 6704 9C81 0000 00 01 00000001 00 0000 0000 374A
    order_data.charge_init_type = content:sub(1, 2) -- 开启充电类型 00：本地充电 01：远程启动
    order_data.charge_start_mode = content:sub(3, 4) -- 启动充电方式，根据内容对应取值
    order_data.billing_method = content:sub(5, 6) -- 计费方式，根据内容对应取值
    order_data.socket_number = content:sub(7, 8) -- 插座号 01
    order_data.mini_power = content:sub(9, 16) -- 最低功率 00 00 00 00
    order_data.max_power = content:sub(17, 24) -- 最大功率 00 00 00 00
    order_data.idle_time = content:sub(25, 28) -- 空等时间 00AF
    order_data.full_time = content:sub(29, 32) -- 充满等待时间 00AF
    order_data.order_number = content:sub(33, 52) -- 订单号 77123456789012345678
    order_data.max_duration = content:sub(53, 56) -- 最大时长 0064
    order_data.server_time = content:sub(57, 64) -- 服务器当时时间 4位 6704 9C81
    order_data.batt_limit_SOC = content:sub(65, 68)      -- 电池电量上限 0000
    order_data.cont_after_int = content:sub(69, 70)      -- 中途断电来电后是否继续充电 00
    order_data.accum_if_same_order = content:sub(71, 72) -- 订单号相同是否累加 01
    order_data.charging_params = content:sub(73, 80)     -- 开电参数    00000001  -- 这个有些复杂
    order_data.gun_mandatory = content:sub(81, 82)       -- 是否必须插枪 00
    order_data.reserved_time = content:sub(83, 90)        -- 预约充电时间 0000 0000
    log.info("平台下发开启充电指令  data= ", table.concat(order_data))
    -- 临时保存数据s
    -- fskv.del("sendCharge")
    -- 测试期间，先删除了。
    fskv.del("socket_number" ..order_data.socket_number)
    -- log.info("保存数据= ", fskv.set("sendCharge", order_data))
    -- 下发充电
    log.info("平台下发开启充电指令 = ", order_data)
    Agreement.instruction_mark = "B005";
    send_data("00")
    devSendchargBegin(order_data)
end

-- 3.1 设备主动上报启动充电 0A05    -- 参数是 订单数据
function devSendchargBegin(orderInfo)
    log.info("设备主动上报启动充电 0A05   = ", content)
    -- 订单数据保存  平台下发开启充电指令
    -- 查询当前充电状态
    log.info("socket_number= ", orderInfo.socket_number)
   --  fskv.del("socket_number" .. orderInfo.socket_number)  -- 测试期间，先删除了。
    orderInfo.not_start_reason = 0  --未成功启动原因
    -- 判断是否有订单数据
    if fskv.get("socket_number" .. orderInfo.socket_number) == nil then
        log.info("查询是否占用，没有可以充电= ", orderInfo.socket_number)
        setCharge(orderInfo)
    else
        -- 获取到数据 判断开始的是否和现在的一样
        log.info("已经有单子= ", orderInfo.socket_number)
        log.info("已经有单子= ", json.encode(fskv.get("socket_number" .. orderInfo.socket_number)))
        if fskv.get("socket_number" .. orderInfo.socket_number).order_number == orderInfo.order_number then
            orderInfo.is_new_order = "01"
            -- 订单号相同，累加订单  -- 累加后是否要
            setCharge(orderInfo)  -- 这里还需要考虑到，插座是否占用
        else
            -- 回复占用启动失败
            --  未成功启动原因
            orderInfo.charge_start_result = "01"
            orderInfo.not_start_reason = "01" -- 正常充电中，无法启动
            setCharge(orderInfo)
            info.log("插座占用")
        end
    end
    -- order_data
end


-- 3.2 设置开始充电
function setCharge(orderInfo)
    log.info("设置开始充电", json.encode(orderInfo))
    log.info("设置开始充电", orderInfo.socket_number)
    log.info("Content = 设置开始充电")
    -- 开启充电
    -- 这里应该是一个设置开关的逻辑
    local data = {
        charge_start_result = orderInfo.charge_start_result,    -- 启动充电结果 00：成功 01：失败
        not_start_reason = orderInfo.not_start_reason,          -- 未成功启动原因 --00：启动成功  --01：正常充电中，无法启动
        socket_number = orderInfo.socket_number,                -- 插座号
        charge_init_type = orderInfo.charge_init_type,          -- 开启充电类型 00：本地启动 01：远程启动
        charge_start_mode = orderInfo.charge_start_mode,        -- 启动充电方式 01：平台远程启动  02：电卡启动    03：密码启动
        order_number = orderInfo.order_number,                  -- 订单号
        is_new_order = orderInfo.is_new_order,                  -- 是否新订单 (单号重复，累加订单） 00：否 01：是
        is_interruption_order = orderInfo.is_interruption_order, -- 是否是断电续传订单 00：否 01：是
        billing_method = orderInfo.billing_method,               -- 计费方式 00：A. 功率段-分钟数  01：B. 分时段-电费服务费 02：C. 时间定长 03：D. 固定电量
        charging_params = orderInfo.charging_params,              -- 开电参数 0：默认参数 1：自定义参数  "00000000"
        server_time = os.time(),                                -- 服务器时间  这里看是用我的时间，还是 用服务器的时间。 但是我计算是按照设备的时间
        satart_P = 0,                                            -- 开始充电功率
        total_charge_duration = 0,                               -- 总可以充电时间
        cf_cnt = 0,                                              -- 充电次数
    }

    log.info("Content = ", json.encode(data))
    local Content = data.charge_start_result .. data.not_start_reason .. data.socket_number .. data.charge_init_type ..
            data.charge_start_mode .. data.order_number .. data.is_new_order .. data.is_interruption_order ..
            data.billing_method .. string.format("%08x", data.charging_params)
    log.info("Content = Content ")
    log.info("Content = ", json.encode(Content))
    Agreement.instruction_mark = "0A05"
    send_data(Content)

    if orderInfo.not_start_reason == 0  then  -- 0 未开始充电
        setSwitch(tonumber(orderInfo.socket_number,16), true)

        --这里开始了充电， 接下来需要进行等待获取到功率 如果没有等到，则需要进行超时处理
        log.info("等待获取到功率".. device_config.idle_wait_time)
        log.info("等待结束jinqula", hhh)
        local result,Watt,I,V,CFA_CNT =get_electricity_Watt(tonumber(orderInfo.socket_number,16),true)
        --  sys.waitUntil("WaitingForChargingPower", device_config.idle_wait_time*60000)
        mqttc:publish(pub_topic,"充电1功率 result,Watt,= ".. Watt.."I, = "..I.."V, = "..V.."CFA_CNT = ".. CFA_CNT)
        log.info("3.2 等待结束", result)
        log.info("3.2.1 等待结束 Watt = ", Watt)
        if result == true then
            orderInfo.satart_P = Watt -- 算好后，进行返回
            --总可以充电时间  如果功率为 185 w 那么可用时间，和费用，就应该提前算出来了
            orderInfo.total_charge_duration = calculateAvailableMinutes(Watt,orderInfo.charging_params)
            log.info("3.2.2  总可以充电时间 = ", orderInfo.total_charge_duration)
            data.satart_P=  Watt
            data.total_charge_duration=orderInfo.total_charge_duration
            data.cf_cnt= CFA_CNT
            log.info("3.2.2  结果填充 = ", json.encode(data))
            playVoice(4+((tonumber(orderInfo.socket_number,16)-1)*6))
        else
            orderInfo.charge_start_result = "01"
            orderInfo.not_start_reason = "05"
            log.info("3.2  执行停止逻辑")
            stopChargeData.stopChargeType = "00" -- 停止充电类型  00：本地 01：远程
            stopChargeData.stopResult = "00" -- 停止结果  00：成功 01：失败
            stopChargeData.stopReason = "0005" -- 停止原因
            stopChargeData.billingMethod = Billingmodel.modelType -- 计费方式 00:A. 功率段-分钟数     01:B. 分时段-电费服务费    02:C. 时间定长    03:D. 固定电量
            stopChargeData.chargedCost = 0 -- 已充电费用  时间 Or 电量  8位  00001253
            stopChargeData.chargedTime = 1   -- 已充电时间  分钟  8位, -- 已充电时间 server_time
            stopChargeData.chargedEnergy = 0x0000 -- 已充电电量  4位   0000
            stopChargeData.currentSOC = 0x0000    -- 当前SOC(电池电量) 0000
            stopChargeData.endTimeStamp =  string.format("%8x", os.time())  -- 结束充电时间戳 模式心跳  -- os.time()
            stopChargeData.socket_number = orderInfo.socket_number -- 插座号
            -- 执行停止充电逻辑
            devSendchargEnd(stopChargeData)
            playVoice(6+((tonumber(orderInfo.socket_number,16)-1)*6))
        end
    end
    log.info("Content = 下发充电完成")

    if orderInfo.charge_start_result == "00" then
        fskv.set("socket_number" ..data.socket_number , data)
    else
       -- fskv.del("socket_number" ..orderInfo.socket_number)  --  不能直接删除，因为还要考虑到，插座占用的情况
    end


    -- 订单数据保存  平台下发开启充电指令
    -- 7秒后，获取开电参数写入之后，返回数据。
    -- gateway.log("订单数据保存  平台下发开启充电指令",data)
    -- fskv.dle("socket_number" ..data.socket_number)
    -- fskv.set("socket_number" ..data.socket_number , data)

end

-- 4.计费模型下发/响应 平台 → 设备 0B04
function billingWay(content)
    log.info("计费模型下发/响应")
    log.info("计费模型下发/响应", content)

    Billingmodel.modelType = content:sub(1, 2) -- 模型类型
    -- 计费模型下发/响应
    -- 00.功率段-分钟数  01. 分时段-电费服务费   02. 时间定长 D. 固定电量
    if content:sub(1, 2) == "00" then
        -- 功率段-分钟数
        Billingmodel.powerSegmentCount = content:sub(3, 4)  -- 功率段数量
        log.info("功率段数量", Billingmodel.powerSegmentCount)
        Billingmodel.power = {}
        -- 这个位置会循环 保存数据
        local t = {}
        for k=1, tonumber(Billingmodel.powerSegmentCount)  do
            -- 0003
              -- 5-12      13-20      21-24
            -- 00000001  0000012c  0030
            -- 25
              -- 25-32      33-40      40-43
            local y = (k-1)*20
            t ={
                 startPower = tonumber(content:sub(5+y, 12+y),16),     -- 开始功率
                 endPower = tonumber(content:sub(13+y, 20+y),16),      -- 结束功率
                -- Billingmodel.power.minutes = content:sub(21, 24)       -- 分钟数
                 costPerMinute = tonumber(content:sub(21+y, 24+y),16) -- 每分钟费用
            }
            log.info("开始功率1", json.encode(t))
            table.insert(Billingmodel.power, k, t)
            log.info("保存上了")
        end
    elseif content:sub(1, 2) == "02" then
        -- 分时段-电费+服务费
        Billingmodel.timeSegmentCount = content:sub(3, 4) -- 时段数量
        for k=1, tonumber(Billingmodel.timeSegmentCount) do
            local y = (k-1)*20  --偏移量
            Billingmodel.time.startTime = content:sub(5, 8) -- 开始时间
            Billingmodel.time.endTime = content:sub(9, 12) -- 结束时间
            Billingmodel.time.electricityCost = content:sub(13, 16) -- 电费
            Billingmodel.time.serviceFee = content:sub(17, 20) -- 服务费
            Billingmodel.time.identifier = content:sub(21, 24) -- 标识
            table.insert("Billingmodel", k, Billingmodel.time)
        end
    elseif condition:sub(1, 2) == "03" then
        -- 时间定长
        Billingmodel.start_time = content:sub(3, 6) -- 开始时间
    elseif condition:sub(1, 2) == "04" then
        -- 固定电量
        Billingmodel.chargingDuration = content:sub(3, 6) -- 充电时长  电量值
    end

    log.info("计费模型777", json.encode(Billingmodel))
    fskv.del("Billingmodel")
    -- 持久化保存计费模型
    fskv.set("Billingmodel", Billingmodel)
    -- 进行回复
    Agreement.instruction_mark = "B004"
    send_data("00") -- 00成功  01 失败
end

-- 4.1 计费模型读取，从数据里面读取。
function readBillingModel()
    log.info("读取计费模型", json.encode(Billingmodel))
    log.info("01计费类型", Billingmodel.modelType)
    log.info("读取计费模型", json.encode(Billingmodel))
    if fskv.get("Billingmodel") ~= nil then     -- 第一次启动，没有配置信息，则加载默认配置
        Billingmodel = fskv.get("Billingmodel")
        log.info("读取计费模型", json.encode(Billingmodel))
    end

    -- local data = fskv.get("Billingmodel")
    -- if data then
    --     info.log("1计费类型", Billingmodel.modelType)
    --     log.info("读取计费模型", json.encode(data))
    --     log.info("读取计费模型", json.encode(Billingmodel))
    --     info.log("2计费类型", Billingmodel.modelType)
    --     Billingmodel.modelType = data.modelType
    --     info.log("3计费类型", Billingmodel.modelType)
    --     Billingmodel.power = data.power
    --     info.log("2计费内容", Billingmodel.power)
    --     -- json.encode(data) = {"powerSegmentCount":"03","power":[{"costPerMinute":"0030","endPower":"0000012C","startPower":"00000001"},{"costPerMinute":"0060","endPower":"000001F4","startPower":"0000012D"},{"costPerMinute":"0090","endPower":"000003E8","startPower":"000001F5"}],"chargingDuration":0,"timeSegmentCount":0,"modelType":"00","time":{}}
    --     -- Billingmodel = data
    --     -- info.log("111计费类型", data.modelType)
    --     -- info.log("212计费类型",Billingmodel.powerSegmentCount)
    --     -- info.log("21计费类型",Billingmodel.powerSegmentCount)
    -- else
    --     log.info("读取计费模型", "没有数据")
    -- end
end

-- 4.2 计算可用分钟数
function calculateAvailableMinutes(currentPower, openElectricityParam)  -- 功率，开电参数
    log.info("计算可用分钟数", currentPower, openElectricityParam)
    local availableMinutes = 0
    log.info("计费类型",json.encode(Billingmodel))
    log.info("111计费类型",Billingmodel.modelType)
    if Billingmodel.modelType == "00" then
        -- 功率段-分钟数
        for i, powerSegment in ipairs(Billingmodel.power) do
            log.info("1计算可用分钟数", powerSegment.startPower, powerSegment.endPower, powerSegment.costPerMinute)
            if currentPower >= powerSegment.startPower and currentPower <= powerSegment.endPower then
                availableMinutes = openElectricityParam / powerSegment.costPerMinute
                log.info("2计算可用分钟数", availableMinutes)
                break
            end
        end
    elseif Billingmodel.modelType == "01" then
        -- 分时段-电费+服务费
        local currentTime = os.date("%H")*60+os.date("%M")   -- 假设当前时间为中午12点，需要根据实际情况调整
        for i, timeSegment in ipairs(Billingmodel.time) do
            if currentTime >= Billingmodel.time.startTime and currentTime <= Billingmodel.time.endTime then
                availableMinutes = openElectricityParam - timeSegment.serviceFee / timeSegment.electricityCost
                break
            end
        end
    elseif Billingmodel.modelType == "02" then
        -- 时间定长
        availableMinutes = openElectricityParam
    elseif Billingmodel.modelType == "03" then
        -- 固定电量
        -- 这个模型下发的是电量，如果传入的条件不能计算就先不计算，所以这里不实现
    end
    return availableMinutes
end

--4.3 计算充电费用
function calculateChargeAmount(currentPower, chargeDuration, energy) -- 功率 -- 时间 --  电量
    local chargeAmount = 0
    if Billingmodel.modelType == "00" then
        -- 功率段-分钟数
        for i, powerSegment in ipairs(Billingmodel.power) do
            if currentPower >= powerSegment.startPower and currentPower <= powerSegment.endPower then
                chargeAmount = chargeDuration * powerSegment.costPerMinute
                break
            end
        end
    elseif  Billingmodel.modelType == "01" then
        -- 分时段-电费+服务费
        local currentMinutes = getCurrentTimeInMinutes()
        for i, timeSegment in ipairs(Billingmodel.time) do
            local startMinutes = timeToMinutes(timeSegment.startTime)
            local endMinutes = timeToMinutes(timeSegment.endTime)
            if currentMinutes >= startMinutes and currentMinutes <= endMinutes then
                chargeAmount = (energy * timeSegment.electricityCost) + timeSegment.serviceFee
                break
            end
        end
    elseif  Billingmodel.modelType == "02" then
        -- 时间定长
        -- 假设 chargeDuration 是以分钟为单位
        chargeAmount = chargeDuration * Billingmodel.chargingDuration
    elseif  Billingmodel.modelType == "03" then
        -- 固定电量
        -- 假设 energy 是以千瓦时为单位
        chargeAmount = Billingmodel.chargingDuration * energy
    end

    return chargeAmount
end


-- 5. 查询充电状态 平台 → 设备 0B06
function queryChargeStatus(content, mark)
    -- 查询充电状态
    log.info("5.0 查询充电状态 ")
    local devnumeber = content:sub(1, 2)
    local stateOfCharge = "00".."00"..devnumeber -- 结果00   失败说明  插座数

    if devnumeber == "00" then -- 查询全部
        -- 获取所有插座的充电状态
        stateOfCharge = getAllSocketsStatus()
    else
        for k = 1, tonumber(devnumeber) do
            stateOfCharge = stateOfCharge .. getOneSocketStatus(content:sub(2 + K, 3 + K))
            log.info("5.0 查询充电状态 stateOfCharge  = ", stateOfCharge)
        end
    end
    -- 进行回复
    Agreement.instruction_mark = mark
    send_data(stateOfCharge)
end

-- 5.1 查询全部插座的充值状态
function getAllSocketsStatus()
    -- 这里应该是一个查询数据库或其他数据源的逻辑
    -- 返回一个包含所有插座状态的表，例如：
    local stateOfCharge = ""
    for k = 1, 10 do
        stateOfCharge = stateOfCharge .. getOneSocketStatus(k)
        log.info("5.1 查询充电状态 k = "..k,  " stateOfCharge  = " ..stateOfCharge)
    end
    return stateOfCharge
end

-- 5.2获取单个插座的充电状态
function getOneSocketStatus(socket_number)
    socket_number= string.format("%02d", socket_number)
    log.debug("5.2获取单个插座的充电状态")
    local orderinfo =  fskv.get("socket_number" ..socket_number)
    -- local Returnvalue = ""
    local t = {}
    if orderinfo ~= nil then
        log.debug("5.2获取单个插座的充电状态 orderinfo = ", json.encode(orderinfo))
        log.debug("5.2获取单个插座的充电状态 输出完成")
        log.debug("5.2.1 readSwitch(socket_number)   = ",00)
        log.debug("5.2.2 orderinfo.server_time =  ",orderinfo.server_time)
        log.debug("5.2.4  os.time()= ", os.time())
        log.debug("5.2.5  os.difftime(os.time(), tonumber(orderinfo.server_time , 16)=  ", os.difftime(os.time(), orderinfo.server_time) )
        log.debug("5.2.4  switch.temperature= ", switch.temperature)
        log.debug("5.2.4  orderinfo.order_number= ", orderinfo.order_number)
        -- 获取功率电流等信息
        local result,Watt,I,V,CF_CNT =get_electricity_Watt(tonumber(orderinfo.socket_number,16),false)
        mqttc:publish(pub_topic,"充电5.2功率 result,Watt,= ".. Watt.."I, = "..I.."V, = "..V.."CFA_CNT = ".. CF_CNT)
        --local result,Watt,I,V,CF_CNT = sys.waitUntil("WaitingForChargingPower", 7000)
        log.info("3.2 等待结束", result)
        log.info("3.2.1 等待结束 Watt = ", Watt)
        if result == true then
        else
            log.info("3.2.2 等待超时-- 功率信息获取失败")
            Watt,I,V,CF_CNT = 0,0,0,0
        end
        print("3.2.1 os.time() = ", os.time())
        print("3.2.2 =  orderinfo.server_time", orderinfo.server_time)
        print("3.2.3 =  os.difftime(os.time(), orderinfo.server_time)", os.difftime(os.time(), orderinfo.server_time))
        print("3.2.4 =  orderinfo.total_charge_duration", orderinfo.total_charge_duration)

        -- 1判断时间是否到期
        if os.difftime(os.time(), orderinfo.server_time)/60>= orderinfo.total_charge_duration  then
            log.info("5.2.3  充电时间已到")
            print(json.encode(orderinfo))
           local modelType = Billingmodel.modelType -- 计费方式 00:A. 功率段-分钟数     01:B. 分时段-电费服务费    02:C. 时间定长    03:D. 固定电量
           local chargedCost = (CF_CNT-orderinfo.cf_cnt)* 0.000157-- 已充电费用  时间 Or 电量  8位  00001253
           local chargedTime = os.difftime(os.time(), orderinfo.server_time) //60   -- 已充电时间  分钟  8位, -- 已充电时间 server_time
           local socket_number = orderinfo.socket_number -- 插座号
           playVoice(7+((tonumber(orderinfo.socket_number,16)-1)*6))
           Fullstop(modelType,chargedCost,chargedTime,socket_number)
        end

        log.info("5.2.3  查询完成，返回数据。")
        local MultiplyCoefficient = 10000
        -- 这个位置需要用到t,因为要发空数据

        print("1-- Watt*MultiplyCoefficient ", string.format("%08x", math.floor(Watt*MultiplyCoefficient)))
        print("2-- server_time ", string.format("%08x", math.floor(os.difftime(os.time(), orderinfo.server_time) //60) ))
        print("3-- I*MultiplyCoef ", string.format("%08x", math.floor(math.floor(I*MultiplyCoefficient))))
        print("4-- MultiplyCoefficient*V ", string.format("%08x", math.floor(MultiplyCoefficient*V)))
        print("5-- math.floor(CF_CNT-orderinfo.cf_cnt*0.00005472*MultiplyCoefficient) ", string.format("%04x",   math.floor(CF_CNT-orderinfo.cf_cnt*0.00005472*MultiplyCoefficient)))
        print("6-1- math.floor(switch.temperature) ", getds18b20())
        print("6-2- math.floor(switch.temperature) ", math.floor(getds18b20()))
        print("6-3- math.floor(switch.temperature) ", string.format("%04x", math.floor(getds18b20())))

        t = {
            socket_number = socket_number, -- 插座编号
            socket_status = "01", -- 插座状态
            current_charge_power = string.format("%08x", math.floor(Watt*MultiplyCoefficient)),    "00000000",  -- 当前充电功率
            total_charge_duration = "0000", -- 总充电时长
            charged_time = string.format("%08x", math.floor(os.difftime(os.time(), orderinfo.server_time) //60) ),   -- 已充电时间  分钟  8位,          -- 已充电时间 server_time
            electric_current =string.format("%08x", math.floor(math.floor(I*MultiplyCoefficient))),      -- 电流
            voltage =  string.format("%08x", math.floor(MultiplyCoefficient*V)), -- 电压
            temperature = string.format("%04x", math.floor(getds18b20())), -- 温度
            current_battery_soc = "0000", -- 当前电瓶电量 SOC百分比 4位 0000
            order_number = orderinfo.order_number, -- 订单号
            consumed_power = string.format("%04x",   math.floor((CF_CNT-orderinfo.cf_cnt)*0.00005472*MultiplyCoefficient)),        --消耗电量
        }
        log.info("T 的值算好了。", json.encode(t))
        -- 判断是否要停止充电。
            --根据所查询上报的频次决定是否见去多少分钟 这个最好是后端来出来。
        --     if  t.charged_time-1 > orderinfo.total_charge_duration then
        --         log.info("1.即将到时间停止充电")
        --         -- 时间到，停止充电
        --     elseif t.charged_time-1 > orderinfo.max_duration then
        --         log.info("2.超过最低停止时间")
        -- --  elseif t.charged_time-1 > orderinfo.max_duration then
        --     -- log.info("3.订单金额耗尽停止")
        --     end
    else
        t = {
            socket_number = socket_number, -- 插座编号
            socket_status = "00", -- 插座状态
            current_charge_power =  "00000000",  -- 当前充电功率
            total_charge_duration = "0000", -- 总充电时长
            charged_time = "00000000",   -- 已充电时间  分钟  8位,          -- 已充电时间 server_time
            electric_current = "00000000",      -- 电流
            voltage = "00000000", -- 电压
            temperature = "0000", -- 温度
            current_battery_soc = "0000", --当前电瓶电量 SOC百分比 4位 0000
            order_number = "00000000000000000000", --订单号
            consumed_power = "0000" --消耗电量
        }
    end
    log.debug("5.2获取单个插座的充电状态 t = ", json.encode(t))
    local Returnvalue = t.socket_number.. t.socket_status.. t.current_charge_power.. t.total_charge_duration.. t.charged_time.. t.electric_current.. t.voltage.. t.temperature.. t.current_battery_soc.. t.order_number.. t.consumed_power
    return Returnvalue
end

-- 充满停止，或者其他停止。
function Fullstop(modelType,chargedCost,chargedTime,socket_number)
    log.info("5.2.3  充电时间已到Fullstop")
    stopChargeData.stopChargeType = "00" -- 停止充电类型  00：本地 01：远程
    stopChargeData.stopResult = "00" -- 停止结果  00：成功 01：失败
    stopChargeData.stopReason = "0007" -- 停止原因
    stopChargeData.billingMethod = Billingmodel.modelType -- 计费方式 00:A. 功率段-分钟数     01:B. 分时段-电费服务费    02:C. 时间定长    03:D. 固定电量
    stopChargeData.chargedCost = chargedCost -- (CF_CNT-orderinfo.cf_cnt)* 0.000157-- 已充电费用  时间 Or 电量  8位  00001253
    stopChargeData.chargedTime = chargedTime -- os.difftime(os.time(), orderinfo.server_time) /60   -- 已充电时间  分钟  8位, -- 已充电时间 server_time
    stopChargeData.chargedEnergy = 0x0000 -- 已充电电量  4位   0000
    stopChargeData.currentSOC = 0x0000    -- 当前SOC(电池电量) 0000
    stopChargeData.endTimeStamp =  string.format("%8x", os.time())  -- 结束充电时间戳 模式心跳  -- os.time()
    stopChargeData.socket_number = socket_number-- 插座号
    --stopChargeData.order_num = orderinfo.order_number -- 这个可以不要 订单号
    -- 执行停止充电逻辑
    devSendchargEnd(stopChargeData)
end

--每分钟执行，永久循环，返回定时器编号

-- 5.5 设备主动上报实时充电数据  响应数据（请求方：设备 → 平台）设备同步返回 B006 or 0A06
-- function devSendRealTimeChargeData()
--     log.info("5.5——  devSendRealTimeChargeData")
--     -- 心跳正常后，设备主动上报实时充电数据
--     devSendTimeLoop = sys.timerLoopStart(function()
--         queryChargeStatus("00", "0A06")
--     end,9000) -- 30秒一次
-- end
sys.taskInit(function()
    -- 是否开始查询充电状态
    while true  do
        log.info("5.5——  设备主动上报实时充电数据 外面")
        if isNotStartQueryChargeStatus then
            log.info("5.5——  设备主动上报实时充电数据 里面")
            queryChargeStatus("00", "0A06")
        end
        sys.wait(10000)
    end
end)


-- Long	8 个字节，高位在前,低位在后
-- Int	4 个字节，高位在前,低位在后
-- Short 2个字节，高位在前,低位在后
-- Byte	1 个字节，高位在前,低位在后
--  6.平台下发设备停止充电 平台 → 设备 0B07
function stopCharge(content)
    log.info("平台下发设备停止充电 0B07   = ")
    log.info("平台下发设备停止充电 0B07   = ", content)
    -- 平台下发设备停止充电
    stopCharge = {
        socket_number = content:sub(1, 2), -- 插座号
        order_number = content:sub(3, 22), -- 订单号
        is_end_immediately = content:sub(23, 24), -- 是否立即结束
        delay_duration = content:sub(25, 28) -- 延时时长
    }

    -- 1000 :  正在结束充电
    local stopReason = "1000"
    local orderinfo = fskv.get("socket_number" .. stopCharge.socket_number)
    if orderinfo == nui then
        log.info("停止充电","没订单")
        stopReason = "1001"
    -- or stopCharge.order_number == "00000000000000000000"
    elseif orderinfo.order_number ~= stopCharge.order_number  then
        stopReason= "1002"
        log.info("停止充电","订单号不对")
    else
        log.info("停止充电","订单一致")
        log.info("0 .Billingmodel.modelType = ", json.encode(Billingmodel))
        -- log.info("0 .Billingmodel.modelType = ", Billingmodel.modelType)

        log.info("1. orderinfo.startTime orderinfo = ", json.encode(orderinfo))
        log.info("2. orderinfo.server_time = ", orderinfo.server_time)
        log.info("3. tonumber(orderinfo.server_time , 16) = ",tonumber(orderinfo.server_time , 16))
        log.info("4. os.difftime(os.time() , tonumber(orderinfo.server_time,16)) = ", os.difftime(os.time(), tonumber(orderinfo.server_time , 16)))
        log.info("5. tonumber(os.time(),16) ", os.time())
        log.info("5.1  tonumber(os.time(),16) ",  string.format("%8x", os.time()))

        stopChargeData.stopChargeType = "01" -- 停止充电类型  00：本地 01：远程
        stopChargeData.stopResult = "00" -- 停止结果  00：成功 01：失败
        stopChargeData.stopReason = stopReason -- 停止原因 0001：充满自停    0002：充满.结束    0003：手动结束  0004：功率过大    0005：空载结束    0006：中途异常拔掉插座    0007：计时结束    0008：温度过高    0009：设备故障    0100: 用户主动停止    0101：管理员停止
        -- stopChargeData.billingMethod = Billingmodel.modelType -- 计费方式 00:A. 功率段-分钟数     01:B. 分时段-电费服务费    02:C. 时间定长    03:D. 固定电量
        stopChargeData.chargedCost = 0x00000000 -- 已充电费用  时间 Or 电量  8位  00001253
        stopChargeData.chargedTime = os.difftime(os.time(), orderinfo.server_time)//60 -- 已充电时间  分钟  8位
        stopChargeData.chargedEnergy = 0x0000 -- 已充电电量  4位   0000
        stopChargeData.currentSOC = 0x0000    -- 当前SOC(电池电量) 0000
        stopChargeData.endTimeStamp =  string.format("%8x", os.time())  -- 结束充电时间戳 模式心跳  -- os.time()
        stopChargeData.socket_number = orderinfo.socket_number -- 插座号
        stopChargeData.order_num = orderinfo.order_number -- 订单号

        log.info("6. stopChargeData = ", json.encode(stopChargeData))
        --  默认走定时器若时间没有就是0 立即执行，等1秒是为了先发送完数据。
            --之间写个function也行
        sys.timerStart(function()
            -- 6.5 设备主动上报停止充电数据  设备 → 平台 0A07
            devSendchargEnd(stopChargeData)
        end,(1000*stopCharge.delay_duration)+1000)
    end

    -- 设置停止充电
    -- 设备 → 平台 进行回复
    Agreement.instruction_mark = "B007"
    -- 1000 :  正在结束充电
    -- 1001 :  插座无在充电的订单
    -- 1002 :  插座中充电订单跟下发订单号不同
    send_data("00" .. stopReason) -- 00成功   01 失败
    -- 设备主动上报停止充电数据
end

-- 6.2 设备主动上报停止充电数据  响应数据（请求方：设备 → 平台）设备同步返回 0A07
-- 1. 开机上报充电信息  2. 心跳为01  全部停止的时候，上报停止充电数据
function StartUpReportCharging()
    log.info("6.2 设备主动上报开始充电数据 ")
    -- 1.查询出来，当前的所以订单
    for i = 1, 10 do
        if fskv.get("socket_number" ..string.format("%02d", i) ) ~= nil then
            setSwitch(tonumber(i), true)
        end
    end
end
-- 停止所有充电
local function  stopAllCharge(stopReason)
    for i = 1, 10 do
        if fskv.get("socket_number" ..string.format("%02d", i) ) ~= nil then
            local orderinfo =  fskv.get("socket_number" ..string.format("%02d", i) )
            if orderinfo then
                    log.info("停止充电")

                    log.info("1. orderinfo.startTime orderinfo = ", json.encode(orderinfo))
                    log.info("2. orderinfo.server_time = ", orderinfo.server_time)
                    log.info("3. tonumber(orderinfo.server_time , 16) = ",tonumber(orderinfo.server_time , 16))
                    log.info("4. os.difftime(os.time() , tonumber(orderinfo.server_time,16)) = ", os.difftime(os.time(), tonumber(orderinfo.server_time , 16)))
                    log.info("5. tonumber(os.time(),16) ", os.time())
                    log.info("5.1  tonumber(os.time(),16) ",  string.format("%8x", os.time()))
                    stopChargeData.stopChargeType = "00" -- 停止充电类型  00：本地 01：远程
                    stopChargeData.stopResult = "00" -- 停止结果  00：成功 01：失败
                    stopChargeData.stopReason = stopReason -- 停止原因 0001：充满自停    0002：充满.结束    0003：手动结束  0004：功率过大    0005：空载结束    0006：中途异常拔掉插座    0007：计时结束    0008：温度过高    0009：设备故障    0100: 用户主动停止    0101：管理员停止
                    stopChargeData.billingMethod = Billingmodel.modelType -- 计费方式 00:A. 功率段-分钟数     01:B. 分时段-电费服务费    02:C. 时间定长    03:D. 固定电量
                    --- 已充电费用在下面
                    stopChargeData.chargedTime = os.difftime(os.time(), orderinfo.server_time)//60 -- 已充电时间  分钟  8位
                    stopChargeData.chargedEnergy = 0x0000 -- 已充电电量  4位   0000
                    stopChargeData.currentSOC = 0x0000    -- 当前SOC(电池电量) 0000
                    stopChargeData.endTimeStamp =  string.format("%8x", os.time())  -- 结束充电时间戳 模式心跳  -- os.time()
                    stopChargeData.socket_number = orderinfo.socket_number -- 插座号
                    stopChargeData.order_num = orderinfo.order_number -- 订单号
                    log.info("6. stopChargeData = ", json.encode(stopChargeData))
                      -- 这个需要计算
                      stopChargeData.chargedCost = calculateChargeAmount(orderinfo.charging_params, stopChargeData.chargedTime, stopChargeData.chargedEnergy) --- 已充电费用  时间 Or 电量  8位  00001253

                    log.info("6. stopChargeData = ", json.encode(stopChargeData))

                    --  默认走定时器若时间没有就是0 立即执行，等1秒是为了先发送完数据。
                        --之间写个function也行
                    sys.timerStart(function()
                        -- 6.5 设备主动上报停止充电数据  设备 → 平台 0A07
                        devSendchargEnd(stopChargeData)
                    end,(1000*stopCharge.delay_duration)+1000)

                devSendchargEnd(order_info)
            else
                setSwitch(tonumber(stopinfo.socket_number), false)
            end


            -- stopChargeData.stopChargeType = "00" -- 停止充电类型  00：本地 01：远程
            -- stopChargeData.stopResult = "00" -- 停止结果  00：成功 01：失败
            -- local s = "0006"
            -- stopChargeData.stopReason = s -- 停止原因 0001：充满自停    0002：充满结束    0003：手动结束  0004：功率过大    0005：空载结束    0006：中途异常拔掉插座    0007：计时结束    0008：温度过高    0009：设备故障    0100: 用户主动停止    0101：管理员停止
            -- stopChargeData.billingMethod = Billingmodel.modelType -- 计费方式 00:A. 功率段-分钟数     01:B. 分时段-电费服务费    02:C. 时间定长    03:D. 固定电量
            -- -- 后期计算，电量
            -- stopChargeData.chargedCost = 0x00000000 -- 已充电费用  时间 Or 电量  8位  00001253
            -- stopChargeData.chargedTime = 0x00000000 -- 已充电时间  分钟  8位
            -- stopChargeData.chargedEnergy = 0x0000 -- 已充电电量  4位 0000
            -- stopChargeData.currentSOC = 0x0000 -- 当前SOC(电池电量) 0000
            -- stopChargeData.endTimeStamp = HeartbeatReturn.server_time -- 结束充电时间戳 模式心跳
            -- stopChargeData.socket_number = order_info.socket_number  -- 插座号
            -- stopChargeData.order_num = order_info.order_number -- 订单号
            -- devSendchargEnd(stopChargeData)
        end
    end
end

-- 6.4 充满停止，或者其他停止。
function Fullstop(modelType,chargedCost,chargedTime,socket_number)
    log.info("6.4 充电时间已到Fullstop")
    stopChargeData.stopChargeType = "00" -- 停止充电类型  00：本地 01：远程
    stopChargeData.stopResult = "00" -- 停止结果  00：成功 01：失败
    stopChargeData.stopReason = "0007" -- 停止原因
    stopChargeData.billingMethod = Billingmodel.modelType -- 计费方式 00:A. 功率段-分钟数     01:B. 分时段-电费服务费    02:C. 时间定长    03:D. 固定电量
    stopChargeData.chargedCost = chargedCost -- (CF_CNT-orderinfo.cf_cnt)* 0.000157-- 已充电费用  时间 Or 电量  8位  00001253
    stopChargeData.chargedTime = chargedTime -- os.difftime(os.time(), orderinfo.server_time) /60   -- 已充电时间  分钟  8位, -- 已充电时间 server_time
    stopChargeData.chargedEnergy = 0x0000 -- 已充电电量  4位   0000
    stopChargeData.currentSOC = 0x0000    -- 当前SOC(电池电量) 0000
    stopChargeData.endTimeStamp =  string.format("%8x", os.time())  -- 结束充电时间戳 模式心跳  -- os.time()
    stopChargeData.socket_number = socket_number-- 插座号
    --stopChargeData.order_num = orderinfo.order_number -- 这个可以不要 订单号
    -- 执行停止充电逻辑
    devSendchargEnd(stopChargeData)
end
-- 6.5 设备主动上报停止充电数据  设备 → 平台 0A07
function devSendchargEnd(stopinfo)

    log.info("设备主动上报停止充电数据 0A07 = ", json.encode(stopinfo))

    setSwitch(tonumber(stopinfo.socket_number), false)
    log.info("设置socket_number",json.encode(stopinfo))

    local Content = stopinfo.stopChargeType .. stopinfo.stopResult .. stopinfo.stopReason .. stopinfo.billingMethod
        ..string.format("%08x", math.floor(stopinfo.chargedCost*10000)) .. string.format("%08x", math.floor(stopinfo.chargedTime))
        ..string.format("%04x", stopinfo.chargedEnergy) .. string.format("%04x", stopinfo.currentSOC)
        ..stopinfo.endTimeStamp

    log.info("Content = ", Content)
    fskv.del("socket_number"..stopinfo.socket_number)
    -- 设置停止充电
    -- 设备 → 平台 进行回复
    Agreement.instruction_mark = "0A07"
    -- 1000 :  正在结束充电
    -- 1001 :  插座无在充电的订单
    -- 1002 :  插座中充电订单跟下发订单号不同
    send_data(Content) -- 00成功   01 失败
end

-- 8. 查询设备信息 平台 → 设备 0B11
function queryDevInfo()
    -- 查询设备信息
    -- 进行回复
    Agreement.instruction_mark = "B011"
    -- 结果
    -- 主控版本
    -- 刷卡板版本
    -- 通讯模块版本
    -- 插座数
    -- 温度读数
    local val, result = sensor.ds18b20(10, true) -- GPIO17且校验CRC值
    send_data("00" .. "0001" .. "0001" .. "0001" .. "0A" .. val) -- 00成功  01 失败
end

-- 9. 查询通讯模块信息 平台 → 设备 0B12
function queryCommModuleInfo()
    -- 查询通讯模块信息
    -- 进行回复
    Agreement.instruction_mark = "B012"
    -- 结果
    -- IMEI mobile.imei()
    -- ICCID  mobile.iccid(id)  --int SIM卡的编号, 例如0, 1, 默认0
    -- 物联卡号
    -- mobile.number(id) 获取手机卡号，注意，只有写入了手机号才能读出，因此有可能读出来是空的
    -- mobile.simid(id)   获取的是 0
    -- 信号值  mobile.rsrp()   -- 当前rsrp值,若失败返回0. 取值范围: -44 ~ -140 ，值越大越好
    local info = "00" .. mobile.imei() ..mcu.unique_id():toHex() .. mcu.unique_id():toHex()
    send_data("00") -- 00成功  01 失败
end

-- 11.查询设备配置信息  平台 → 设备 0B13
function queryDevConfigInfo()
    -- 查询设备配置信息

    -- 最小功率
    -- 最大功率
    -- 空载等待时间
    -- 充满等待时间
    -- 心跳间隔
    -- 充电数据汇报间隔时间
    -- 工作电压
    -- 温度报警阀值
    -- 烟雾报警状态
    -- 连接地址
    -- 端口
    -- 调试地址
    -- log.info("--3s喂一次狗=" , fskv.get("my_table").name)
    local device = fskv.get("device_config")
    -- fang
    lao = device.min_power .. device.max_power .. device.idle_wait_time .. device.full_wait_time ..
              device.heartbeat_interval .. device.charging_data_interval .. device.operating_voltage ..
              device.device_info_reporting .. device.temp_alarm_threshold .. device.smoke_alarm_status -- 进行回复
    Agreement.instruction_mark = "B013"
    send_data("00" .. lao) -- 00成功  01 失败
end

-- 12.设置设备配置信息  平台 → 设备 0B14
function setDevConfigInfo(content)
    -- 设置设备配置信息
    -- device_config.min_power = content:sub(1,8)  -- 最低功率
    -- device_config.max_power = content:sub(9,16) -- 最大功率
    device_config = {
        min_power = content:sub(1, 4), -- 设备最低功率，单位W（瓦）
        max_power = content:sub(5, 8), -- 设备最大功率，单位W（瓦）
        idle_wait_time = content:sub(9, 12), -- 空载等待时间
        full_wait_time = content:sub(13, 16), -- 充满等待时间
        heartbeat_interval = content:sub(17, 18), -- 心跳间隔
        charging_data_interval = content:sub(19, 22), -- 充电数据汇报间隔时间
        operating_voltage = content:sub(23, 24), -- 工作电压
        device_info_reporting = content:sub(25, 26), -- 设备信息上报
        temp_alarm_threshold = content:sub(27, 28), -- 温度报警阀值
        smoke_alarm_status = content:sub(29, 30) -- 烟雾报警状态
        -- 问题点，两个字符串需要提前商定如何截取
        -- connection_address = content:sub(31,-), -- 连接地址
        -- port = content:sub(31+#connection_address,0), -- 端口
        -- is_debug_enabled =content:sub(0,) -- 是否开启调试
    }
    -- 保存配置信息
    fskv.set("device_config", device_config)
    -- 进行回复
    Agreement.instruction_mark = "B014"
    send_data("00") -- 00成功  01 失败
end

--12.1 读取配置信息，并加载到内存中
function loadDevConfigInfo()
    if fskv.get("device_config") ~= nil then     -- 第一次启动，没有配置信息，则加载默认配置
        device_config = fskv.get("device_config")
    end
end



-- 14 设备重启 0A17
function devRestart()
    -- 进行回复
    Agreement.instruction_mark = "0A17"
    send_data("00") -- 00成功  01 失败
    -- 设备重启
    rtos.reboot()
end

-- 以下是演示与uart结合, 简单的mqtt-uart透传实现,不需要就注释掉
-- local uart_id = 1
-- uart.setup(uart_id, 115200)
-- uart.on(uart_id, "receive", function(id, len)
--     local data = ""
--     while 1 do
--         local tmp = uart.read(uart_id)
--         if not tmp or #tmp == 0 then
--             break
--         end
--         data = data .. tmp
--     end
--     log.info("uart", "uart收到数据长度", #data)
--     sys.publish("mqtt_pub", pub_topic, data)
-- end)

sys.subscribe("mqtt_payload", function(topic, payload)
    -- 6666 8888 0062 01a0 7172 0014 8986 0123 8017 0055 2726 a001 66a9 e5a4 0000 0000 0000 0000 0000 0000 0000 0000 0000 0000 0000 0000 00ce 61
    log.info("uart", "uart发送数据长度", #payload)

    sys.publish("mqtt_news", payload) -- 发布这个消息，并且带上一个数据

    uart.write(1, payload)
end)

sys.taskInit(function()
    while true do
        sys.wait(8000) -- 内存信息打印    1. 总内存大小,单位字节   2. 当前已使用的内存大小,单位字节  3.历史最高已使用的内存大小,单位字节
        log.info("lua", rtos.meminfo())
        log.info("sys", rtos.meminfo("sys"))
    end
end)

-- return single_mqtt
