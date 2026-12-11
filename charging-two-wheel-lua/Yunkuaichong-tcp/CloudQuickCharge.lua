

require "tool"
libnet = require "libnet"
local switch = require "switch"
require "config"
require "im12b1b"

--=============================================================
-- 测试网站 https://netlab.luatos.com/ 点击 打开TCP 获取测试端口号
-- 要按实际情况修改
local host = "" -- 服务器ip或者域名, 都可以的
local port = 12001           -- 服务器端口号

-- local host = "" -- 服务器ip或者域名, 都可以的
-- local port = 45531           -- 服务器端口号

local is_udp = false        -- 如果是UDP, 要改成true, false就是TCP
local is_tls = false        -- 加密与否, 要看服务器的实际情况
--=============================================================



sys.taskInit(function()
    sys.publish("net_ready")
    print("联网成功")
    -- while true do
    --     local staaa = "2025-03-11 13:38:37.000"
    --     calculateElapsedMinutes(staaa)
    --     sys.wait(2000)
    -- end
    setSwitch(1, true)
    sys.wait(1000)
    print("继电器状态="..relay_state)
    setSwitch("01", false)
    sys.wait(1000)
    print("继电器状态="..relay_state)
    print("获取电量")
    local a,b = get_electricity_data()
    print( " get_electricity_data()= ",a)
    print("电能数据为"..json.encode(b))
    print("获取结束")

    print("是否接地？= ",is_grounded)
    print("is_emergency_stop = ",is_emergency_stop)

    -- print( " clear_energy()= ",clear_energy())
end)


-- #region  tcp网络连接
    -- 处理未识别的网络消息

    local function netCB(msg)
        log.info("未处理消息", msg[1], msg[2], msg[3], msg[4])
    end
    local function sockettest()
        playVoice(1)
        sys.waitUntil("net_ready")
        fskv.init()
        -- sntp时间同步
        socket.sntp()
        -- 开始正在的逻辑, 发起socket链接,等待数据/上报心跳
        local taskName = "sc"
        local topic = taskName .. "_txrx"
        log.info("topic", topic)
        -- 发送tcp 数据
        txqueue = {}
        -- 阻塞等待网卡的网络连接上，只能用于sysplus.taskInitEx创建的任务函数中
        sysplus.taskInitEx(sockettask, taskName, netCB, taskName, txqueue, topic)
    end

    function sockettask(d1Name, txqueue, rxtopic)
        Agreement.dev_ID =device_config.sn
        print("Agreement.dev_ID".. Agreement.dev_ID)
        -- 打印准备连接的服务器信息
        log.info("socket", host, port, is_udp and "UDP" or "TCP", is_tls and "TLS" or "RAW")
        -- 准备好所需要的接收缓冲区
        local rx_buff = zbuff.create(2048)
        local netc = socket.create(nil, d1Name)
        socket.config(netc, nil, is_udp, is_tls)
        log.info("任务id", d1Name)
        while true do
            -- 连接服务器, 15秒超时
            log.info("socket", "开始连接服务器")
            print(d1Name, 15000, netc, host, port)
            sysplus.cleanMsg(d1Name)
            local result = libnet.connect(d1Name, 15000, netc, host, port)
            if result then
                log.info("socket", "服务器连上了")
                --libnet.tx(d1Name, 0, netc, "helloworld")
                sys.publish("tcp_conack")
            else
                log.info("socket", "服务器没连上了!!!")
            end
            while result do
                -- 连接成功之后, 先尝试接收
                -- log.info("socket", "调用rx接收数据")
                local succ, param = socket.rx(netc, rx_buff)
                if not succ then
                    log.info("服务器断开了", succ, param, ip, port)
                    break
                end
                -- 如果服务器有下发数据, used()就必然大于0, 进行处理
                if rx_buff:used() > 0 then
                    log.info("socket", "收到服务器数据，长度", rx_buff:used())

                    local data = rx_buff:query() -- 获取数据
                    print("收到数据", data)
                    print("收到数据", data:toHex())
                    enqueue(data)
                    --sys.publish(rxtopic, "downlink", data)
                    sys.publish("mqtt_news")
                    print("sys.publish()")
                    rx_buff:del()
                end
                -- log.info("libnet", "调用wait开始等待消息")
                -- 等待事件, 例如: 服务器下发数据, 有数据准备上报, 服务器断开连接
                result, param, param2 = libnet.wait(d1Name, 15000, netc)
                log.info("libnet", "wait", result, param, param2)
                if not result then
                    -- 网络异常了, 那就断开了, 执行清理工作
                    log.info("socket", "服务器断开了", result, param)
                    break
                elseif #txqueue > 0 then
                    print("上报的数据,处理之")
                    print(json.encode(txqueue))
                    while #txqueue > 0 do
                        local data = table.remove(txqueue, 1)
                        print("发送数据", data)
                        if not data then
                            break
                        end
                        result,param = libnet.tx(d1Name, 15000, netc,data)
                        log.info("libnet", "发送数据的结果", result, param)
                        if not result then
                            log.info("socket", "数据发送异常", result, param)
                            break
                        end
                    end
                end
                -- 循环尾部, 继续下一轮循环
            end
            print("socket断开连接")
            -- 能到这里, 要么服务器断开连接, 要么上报(tx)失败, 或者是主动退出
            libnet.close(d1Name, 5000, netc)
            -- log.info(rtos.meminfo("sys"))
            sys.wait(30000) -- 这是重连时长, 自行调整
        end
    end

    sys.taskInit(sockettest)
-- #endregion

--#region 发送and接收 数据
    -- 0.1 发送信息
    function send_data(Content)
        -- 生成协议
        --  序列号域即为数据包的发送顺序号，从 0 开始顺序增加，如是应答数据包，则与询问数据包序号保持一致，当桩与平台网络断开重新建立连接或者溢出后归0。
        -- 68（起始标志）22（数据长度）0000（序列号域）00（加密标志）01（类型）
            -- Agreement.instruction_mark = "01"
        -- 这里的S 是协议
        print("Content==".. Content)
        Agreement.seq = Agreement.seq+1
        local s =  string.format("%04x",Agreement.seq) .. string.format("%02x",Agreement.encrypt)..Agreement.instruction_mark..Content

        print("s==".. s)
        print("指令 => ".. Agreement.instruction_mark)
        -- Agreement.instruction_mark = "01"
        local data = string.fromHex(s)
        Agreement.check_Sum =crc16_modbus(data)
        -- 转换为16进制的字符串
        log.info("crc16_modbus = ", string.format("%04x", Agreement.check_Sum))
        print("string.len(s)".. string.len(s))
        Agreement.len = string.format("%02x", (string.len(s)/2))
        log.info("Agreement = ", Agreement.header..Agreement.len..s..string.format("%04x",Agreement.check_Sum))
        -- sys.wait(3000)
        table.insert(txqueue, string.fromHex(
            Agreement.header.. Agreement.len..s..string.format("%04x", Agreement.check_Sum)))
    end

    -- 0.2 等待获取到响应数据并进行解析
    function get_mqttinfo()
        -- 等待这个消息，这个任务阻塞在这里了
        local data= dequeue()
        if  data == nil then
            local result  = sys.waitUntil("mqtt_news",1000) -- 等待超时时间500ms，超过就返回false而且不等了
            data= dequeue()
        end
        if  data ~= nil then
            -- 解析服务器返回的数据
            local data_hex = data:toHex()
            log.info("data_hex = ", data_hex)
            log.info("1.1 len = ", #data_hex)
            if data_hex:sub(1, 2) == Agreement.header then
                log.info("2/header = ", data_hex:sub(1, 2))
                log.info("3/数据长度 = ", data_hex:sub(3, 4))
                log.info("4 序列号域 = ", data_hex:sub(5, 8))
                -- 获取到长度
                local strb = data_hex:sub(3, 4)
                log.info("6.5 len = ", strb)
                -- 判断桩编码是否一致     data_hex:sub(25,44)
                if Agreement.dev_ID == data_hex:sub(13, 26) then
                    log.info("设备号一致")
                else
                    log.info("设备号不一致", data_hex:sub(13, 26))
                end
                -- 获取到值进行crc校验
                local strss = data_hex:sub(5, -5)
                print("strss = ", strss)
                local data = string.fromHex(strss)
                local crc =crc16_modbus(data)
                log.info("crc = ", string.format("%04x", crc))
                local check_sum = data_hex:sub(-4)
                print("check_sum =".. check_sum:gsub("(..)(..)", "%2%1" ))
                -- 大小端
                if string.lower(string.format("%04x", crc)) == string.lower(check_sum)  or
                    string.lower(string.format("%04x", crc)) == string.lower(check_sum:gsub("(..)(..)", "%2%1"))  then
                    log.info("crc = ", "正确")
                else
                    return nil
                end
                local content = data_hex:sub(13, -5)
                log.info("neirong = ", content)
                -- 指令 判断
                local strss = data_hex:sub(11, 12)
                print("接收到数据 strss = ", strss)
                print("content = ", content)
                -- 注册心跳帧类型码数据
                log.info("strss = ", strss)
                if (strss == "02") then
                    log.info("指令 02", "注册") -- 注册    0A01    心跳
                    getRegistratInfo(content)
                elseif (strss == "04") then
                    log.info("指令 04", "心跳包应答") -- 0A02    心跳
                    getHeartbeatReturn(content)
                    -- 4.计费模型下发/响应 平台 → 设备 04
                elseif (strss == "06") then
                    log.info("指令 06", "计费模型验证请求应答 ") -- 计费模型下发/响应
                    GetBillingModelV(content)
                elseif (strss == "0A") then
                    log.info("指令 0A", "计费模型请求应答") -- 计费模型下发/响应
                    GetBillingModel(content)
                -- 实时数据帧类型码数据
                elseif strss == "34" then
                    log.info("指令 "..strss, "平台远程控制启动充电")
                    remote_start_command(content)
                elseif strss == "36" then
                    log.info("指令 "..strss, "平台远程控制停止充电")
                    remote_stop_command(content)
                elseif strss == "05" then
                    log.info("指令 05", "3.平台下发开启充电指令 ")
                    sendCharge(content)
                elseif strss == "40" then
                    log.info("指令 40", "交易记录确认回复")
                    parse_transaction_confirm(content)
                elseif strss == "42" then
                    log.info("指令 42", "余额更新")
                    remote_account_balance_update(content)
                -- 电桩远程维护帧类型码数据
                elseif strss == "91" then
                    log.info("指令 91", "14.设备重启") --     0A17
                    devRestart(content)
                elseif strss == "52" then
                    log.info("指令 52", "充电桩工作参数设置")
                    remote_work_parameter_setting(content)
                elseif strss == "56" then
                    log.info("指令 56", "56，对时间") --  对时间
                    devTimeSync(content)
                elseif strss then
                else
                    log.info("指令 4", "其他")
                end
            else
                log.info("出错了header  ~= ", Agreement.header)
            end
            -- 判断头文件，确认是正确的数据 66668888 ,校验数据
        else
            log.info("没有消息", "get_mqttinfo")
        end
    end

    -- 不断的调用
    sys.taskInit(function()
        while true do
            sys.wait(500)
            get_mqttinfo()
           --  get_gun_status()
        end
    end)




--#endregion

-- #region 设备注册
    -- 1.设备注册发送  0A01
    function DevRegistrat()
        Agreement.dev_ID = "20141234561112"  -- string.sub(mobile.imei(), -14)
        print("Agreement.dev_ID".. Agreement.dev_ID)
        local condition = true
        local count = 0
        -- 停止启动循环上报设备信息。
        -- sys.timerStop(devSendTimeLoop)
        while condition do
            buzz(1,2)
            log.info("StationProtocolResponse.login_result = ", StationProtocolResponse.login_result)
            -- 生产数据
            -- 类型 01（桩编码）00（桩类型）02（充电枪数量）0A（通信协议版本：V1.4）56342E312E353000（程序版本：v4.1.50）01（网络链接类型） 01010101010101010101 （sim卡）04（运营商）
            print(" 等 tcp 1.1 设备注册发送  01")
            print("1---"..string.format("%02x", DeviceRegistrationInfo.socket_count))   -- 充电枪
            print("2---"..string.format("%02x", 10))
            print("3"..string.format("%-8s", DeviceRegistrationInfo.firmware_ver):gsub(" ", "0"))
            print("4.1"..DeviceRegistrationInfo.firmware_ver)
            print("4.2----"..DeviceRegistrationInfo.net_type)
            print("4.21---"..string.format("%02x", DeviceRegistrationInfo.net_type))
            print("5.2---"..mobile.imsi())
            print("5.5".. string.sub(mobile.imsi(), -14))
            print("6.2---"..string.format("%02x", DeviceRegistrationInfo.operator_type))

            Content = Agreement.dev_ID..
                    string.format("%02x", DeviceRegistrationInfo.device_type)..
                    string.format("%02x", DeviceRegistrationInfo.socket_count)..   -- 充电枪数量
                    "0A".. -- 协议版本（V1.5=0x0F）
                    string.format("%-8s", DeviceRegistrationInfo.firmware_ver):gsub(" ", "0") ..
                    string.format("%02x", DeviceRegistrationInfo.net_type)..
                    string.format("%-20s",mobile.imsi()):gsub(" ", "0")..
                    string.format("%02x", DeviceRegistrationInfo.operator_type)
            log.info("Content =", Content)
            log.info("Content len =", #Content)
            Agreement.instruction_mark = "01"
            send_data(Content)
            -- 获取到服务器返回的设备信息
            log.info("1.设备注册等待数据")

            -- 等待这个消息，这个任务阻塞在这里了
            if sys.waitUntil("RegistratInfo", 12000) then
                condition = false
                log.info("开始心跳", "开始心跳")
                -- return true ,nil
            else
                count = count + 1
                if count>5 then
                     log.debug("出错了", "发送注册命令12次都没有回复")
                    --10 次都没回应
                    rtos.reboot()
                end
            end
        end
    end

    -- 1.1 注册信息-接收
    function getRegistratInfo(content)
        -- 等待服务器返回数据
        -- 666688880064 01A07172000014 898604F81623D1456485 A001 66A9E5A400000000000000000000000000000000000000000000000000 339E
        log.info("开始心跳retcondition=", content)
        StationProtocolResponse.login_result = content:sub(15, 16) -- 登陆结果，0x00：登陆成功，0x01：桩未注册，0x02：桩号重复，0x03：预留字段
        if StationProtocolResponse.login_result == "00" then
            -- 返回注册结果、
            sys.publish("RegistratInfo")
        else
            log.info("出错了", "等待12秒之后再次进行注册 ")
        end
    end

    -- 1.3 通信主流程  注册+ 心跳 0A02
    sys.taskInit(function()
        -- 等待设备联网之后的消息发过来之后运行
        sys.waitUntil("tcp_conack")
        print("tcp 链接上了")
        local count = 0
        -- 注册
        DevRegistrat()
        playVoice(2)
        log.info("1", "注册结束")
        -- --12.1 读取配置信息，并加载到内存中
        -- loadDevConfigInfo()
        log.info("3", "读取配置信息，并加载到内存中")
        StartUpReportCharging()
        log.info("4", "获取费模型")
        -- 获取费模型
        readBillingModel()
        count = 0
        is_New_one = true
        -- 心跳循环
        while true do
            buzz(1,1)
            -- 66668888 0062 01a0 7172 0014 8986 0123 8017 0055 2726 a001 66a9 e5a4 0000 0000 0000 0000 0000 0000 0000 0000 0000 0000 0000 0000 00 ce61
            -- 8+4+2+2+4+4+20+4
            if StationProtocolResponse.login_result == "00" then
                -- 开始心跳发送
                Agreement.instruction_mark = "03"
                send_data(Agreement.dev_ID.."0100")
                -- 等待这个消息，这个任务阻塞在这里了
                log.info("等待数据 = ")
                local result, data = sys.waitUntil("HeartbeatReturn", 11000)
                log.info("等待数据 结束 result = ", result)
                if result then
                    -- 查询抢状态，10秒检查一次抢状态
                    get_gun_status()

                    --1.在心跳之后，开始查询之前还有没有订单，如果有订单，则进行结束订单，或者继续充电
                    log.info("2", "注册完了之后，查询正在执行的订单, 进行结束订单，或者继续充电")
                    -- devSendRealTimeChargeData()  -- 开启上报充电
                    if is_New_one== true then
                        -- 每五分钟执行一次的命令
                        task_every_5_minutes()
                        is_New_one = false
                    else
                        count = 4
                    end
                else
                    count= count + 1
                    if count%3 == 0 then
                        StationProtocolResponse.login_result = "01"
                        if count == 15 then
                            log.debug("出错了", "发送注册命令15次都没有回复")
                            -- 设备重启
                            rtos.reboot()
                        end

                    end
                end
            else
                -- 注册
                DevRegistrat()
            end
            sys.wait(device_config.heartbeat_interval)
        end
    end)

    --1.5 心跳--获取
    function getHeartbeatReturn(content)
        log.info("getHeartbeatReturn", content)
        -- 等待服务器返回数据
        -- 返回收到心跳
        sys.publish("HeartbeatReturn")
    end
-- #endregion

-- #region 计费相关
    --4.2 计费模型验证请求
    function SendBillingModelV()
        local iswhile = true
        while iswhile do
            local Billing_model = fskv.get("Billingmodel")
            Agreement.instruction_mark = "05"

            print("计费模型验证请求")
            print("计费模型验证请求", json.encode(Billing_model))
            if Billing_model ~= nil then
                send_data(Agreement.dev_ID..string.format("%04X", Billing_model.version))
            else
                send_data(Agreement.dev_ID.."0000")
            end
            -- 这里判断是否收计费模型请求应答
            local retur,data =  sys.waitUntil("versionIsOk", 15*1000)
            print("retur=",retur)
            print("data=",json.encode(data))
            if retur == true then
                iswhile = false
                print("收到计费模型请求应答")
                -- 版本号不是最新
                if data == false then
                    local iswhile = true
                    while iswhile do
                        -- 充电桩计费模型请求
                        Agreement.instruction_mark = "09"
                        send_data(Agreement.dev_ID)
                        local retur =  sys.waitUntil("BillingModelIsOk",12000)
                        if retur == true then
                            iswhile = false
                        -- 这里判断是否收计费模型请求应答
                        end
                    end
                elseif data == true then
                    print("计费模型版本号是最新")
                    Billingmodel = Billing_model
                end
            end
        end
    end

    --4.2.1 计费模型验证请求应答
    function GetBillingModelV(content)
        local len = 19
       -- Billingmodel.version =  content:sub(len, len+1) -- 计费模型编号

        if content:sub(len,len+1) == "00" then  -- 00 为 最新，不需要再获取新的。
            sys.publish("versionIsOk",true)
        else
            sys.publish("versionIsOk",false)
        end
    end

    -- 4.4 计费模型请求应答
    function GetBillingModel(data)
        --Billingmodel = {}
        print("计费模型请求应答", data)
        -- 指针初始化
        local pos = 15  -- 解析起始位置
        -- 2. 计费模型编号 (2字节BCD)
        Billingmodel.version = data:sub(pos, pos+3)
        pos = pos + 4
        print("模型编号 Billingmodel.version",  Billingmodel.version)

        -- 3. 尖费率电费 (4字节BIN，小端序)
        rates.peak.elec =  checkVal(data:sub(pos, pos+7))
        pos = pos + 8
        print("尖费率电费 Billingmodel.rates.peak.elec",  rates.peak.elec)

        -- 4. 尖费率服务费
        rates.peak.service =  checkVal(data:sub(pos, pos+7))
        pos = pos + 8
        print("尖费率服务费 Billingmodel.rates.peak.service",  rates.peak.service)

        -- 5. 峰费率电费
        rates.mid_peak.elec = checkVal(data:sub(pos, pos+7))
        pos = pos + 8
        print("峰费率电费 rates.standard.elec",  rates.mid_peak.elec)

        -- 6. 峰费率服务费
        rates.mid_peak.service =  checkVal(data:sub(pos, pos+7))
        pos = pos + 8
        print("峰费率服务费 rates.standard.service",  rates.mid_peak.service)

        -- 7. 平费率电费
        rates.flat.elec =  checkVal(data:sub(pos, pos+7))
        pos = pos + 8
        print("平费率电费 rates.flat.elec",  rates.flat.elec)

        -- 8. 平费率服务费
        rates.flat.service = checkVal(data:sub(pos, pos+7) )
        pos = pos + 8
        -- 9. 谷费率电费
        rates.valley.elec = checkVal(data:sub(pos, pos+7))
        pos = pos + 8
        -- 10. 谷费率服务费
        rates.valley.service = checkVal(data:sub(pos, pos+7))
        pos = pos + 8
        -- 11. 计损比例 (1字节)
        Billingmodel.loss_ratio = tonumber(data:sub(pos, pos+1),16) -- 假设百分比精度为2位小数
        pos = pos + 2
        -- 12. 时段费率号 (48字节)
        Billingmodel.time_slots = {}
        for i = 1, 48 do
            local slot_type = tonumber(data:sub(pos, pos+1),16)
            print("slot_type", slot_type)
            print("time = ", math.floor((i-1)*0.5), ((i-1)%2)*30,
            math.floor(i*0.5), (i%2)*30)
            table.insert(Billingmodel.time_slots,  slot_type)
            -- table.insert(Billingmodel.time_slots, {
            --     time = string.format("%02d:%02d-%02d:%02",
            --         math.floor((i-1)*0.5), ((i-1)%2)*30,
            --         math.floor(i*0.5), (i%2)*30),
            --     type = ({[0]="尖",[1]="峰",[2]="平",[3]="谷"})[slot_type] or "未知"
            -- })
            pos = pos + 2
        end
        fskv.set("Billingmodel", Billingmodel)
        -- 返回计费模型获取成功
        sys.publish("BillingModelIsOk")
    end

    -- 4.1 计费模型读取， 和校验
    function readBillingModel()
        SendBillingModelV()
    end

-- #endregion

--#region  运营平台设置


    -- 充电桩工作参数设置应答
    function working_parameter_setting(data)
        Agreement.instruction_mark = "51"
        send_data(Agreement.dev_ID.."00") -- 00成功  01 失败
    end

    -- 远程重启命令（帧类型码 0x92）
    function devRestart(data)
        local result = {}
        local len = 1  -- 初始化偏移量

        -- 桩编号（7 字节，BCD 码，对应 14 个字符）
        result.station_id = data:sub(len, len + 13)
        len = len + 14

        -- 执行控制（1 字节，BIN 码，对应 2 个字符）
        local control_hex = data:sub(len, len + 1)
        result.control = tonumber(control_hex, 16)
        len = len + 2

        -- 将执行控制转换为描述
        local control_desc = {
            [0x01] = "立即执行",
            [0x02] = "空闲时执行"
        }
        result.control_desc = control_desc[result.control] or "未知控制命令"
        print("桩编号:", result.control_desc)

        -- 远程重启应答
        print("桩编号:", Agreement.dev_ID)
        -- 进行回复
        Agreement.instruction_mark = "91"
        send_data(Agreement.dev_ID.."00") -- 00成功  01 失败
        -- 设备重启
        rtos.reboot()
    end
    -- 远程设置充电桩工作参数命令（帧类型码 0x52）
    function remote_work_parameter_setting(data)
        local result = {}
        local len = 1  -- 初始化偏移量
        -- 解析桩编号（7 字节，BCD 码，对应 14 个字符）
        result.station_id = data:sub(len, len + 13)
        len = len + 14

        -- 解析是否允许工作（1 字节，BIN 码，对应 2 个字符）
        local allow_work_hex = data:sub(len, len + 1)
        device_config.allow_work = tonumber(allow_work_hex, 16)
        len = len + 2

        -- 解析充电桩最大允许输出功率（1 字节，BIN 码，对应 2 个字符）
        local max_power_hex = data:sub(len, len + 1)
        device_config.max_allowed_output_power = tonumber(max_power_hex, 16)*device_config.max_power*0.01
        len = len + 2

        -- 将是否允许工作的结果转换为描述
        local allow_work_desc = {
            [0x00] = "允许正常工作",
            [0x01] = "停止使用，锁定充电桩"
        }
        result.allow_work_desc = allow_work_desc[device_config.allow_work] or "未知状态"
        -- 输出结果
        print("桩编号:", result.station_id)
        print("是否允许工作（代码）:", string.format("%02X", device_config.allow_work))
        print("是否允许工作（描述）:", result.allow_work_desc)
        print("最大允许输出功率（描述）:",  max_power_hex .. "%")
        print("最大允许输出功率:",  device_config.max_allowed_output_power)
        -- 进行回复
        Agreement.instruction_mark = "51"
        send_data(Agreement.dev_ID.."01") -- 00成功  01 失败
    end
    -- -- 测试数据（去掉起始标志、数据长度、序列号域、加密标志和帧校验域，只保留有效载荷部分）
    -- local data = "320102000000010100"
    --校对时间
    function  devTimeSync(content)
        -- neirong = 	61290078611113 B8521A10440319

        local HexserverTime =  content:sub(15)
        print("HexserverTime", HexserverTime)
        -- 字符串转时间戳 这里获取到的是时间字符串
        local target_time =  dateStringToTimestamp(stringtoCP56Time2a(HexserverTime))
        -- 计算 Unix 时间戳（从 1970-01-01 00:00:00 UTC 开始的秒数）
        local unix_timestamp = target_time
        print("serverTime= ", serverTime)
        print("target_time =", target_time)
        local time_difference=  math.abs(os.time()- unix_timestamp)
        if time_difference > 10 then
            log.info("校对时间", "时间差", time_difference)
            log.info("校对时间", "服务器时间", serverTime)
            log.info("校对时间", "本地时间", os.time())
            else
                log.info("校对时间通过", "时间差", time_difference)
            -- 00成功  01 失败
        end
        Agreement.instruction_mark = "55"
        send_data(Agreement.dev_ID..
            content:sub(15)
            --string.format("%014x", os.time()
            )

    end

-- #endregion

-- #region  启动充电

    -- 运营平台远程控制启机命令（帧类型码 0x34） 下发充电1
    function remote_start_command(data)
        local orderinfo = getOrderNull()
        orderinfo.start_time =convertToCP56Time2a()

        local len = 1  -- 初始化偏移量
        -- 6129007861111301250305161440009E 61290078611113 010000000000000000000000000000000064000000
        -- 解析交易流水号（16 字节，BCD 码，对应 32 个字符）
        orderinfo.transaction_id = data:sub(len, len + 31)
        len = len + 32  -- 更新偏移量

        -- 解析桩编号（7 字节，BCD 码，对应 14 个字符）
        orderinfo.station_id = data:sub(len, len + 13)
        len = len + 14  -- 更新偏移量

        -- 解析枪号（1 字节，BCD 码，对应 2 个字符）
        orderinfo.gun_num = data:sub(len, len + 1)
        len = len + 2  -- 更新偏移量

        -- 解析逻辑卡号（8 字节，BCD 码，对应 16 个字符）
        orderinfo.logic_card = data:sub(len, len + 15)
        len = len + 16  -- 更新偏移量

        -- 解析物理卡号（8 字节，BIN 码，对应 16 个字符）
        orderinfo.physical_card = data:sub(len, len + 15)
        len = len + 16  -- 更新偏移量

        -- 解析账户余额（4 字节，BIN 码，对应 8 个字符）
        local balance_hex = data:sub(len, len + 7)
        --local balance = tonumber(binToHex(balance_hex), 16) / 100  -- 转换为十进制并保留两位小数
        local balance = tonumber(binToHex(balance_hex), 16)  -- 转换为十进制并保留两位小数
        orderinfo.balance =tonumber(binToHex(balance_hex), 16) * 0.01
        len = len + 8  -- 更新偏移量
        -- 输出结果
        print("交易流水号:", orderinfo.transaction_id)  -- 55031412782305012018061914444680
        print("桩编号:", orderinfo.station_id)          -- 55031412782305
        print("枪号:", orderinfo.gun_num)               -- 1
        print("逻辑卡号:", orderinfo.logic_card)        -- 0000001000000573
        print("物理卡号:", orderinfo.physical_card)     -- 00000000D14B0A54
        print("账户余额:", orderinfo.balance)      -- 1000.00

        -- 交易标识
        orderinfo.Trade_mark = "01"  -- app启动
        ------------- 这里查询是否可以打开充电。
        ------------- 可以充电
        local kv_orderinfo = fskv.get("orderinfo" .. orderinfo.gun_num)
        orderinfo =Check_before_starting_charging(orderinfo)
        if orderinfo.failure_reason == 0x00  then
            if kv_orderinfo == nil  then
                log.info("查询是否占用，没有可以充电= ", orderinfo.gun_num)
                orderinfo.start_result = 0x01  -- 成功 默认00 就是失败
            else
                if kv_orderinfo.transaction_id == orderinfo.transaction_id then
                    print("重复交易")
                end
                orderinfo.failure_reason = 0x02  -- 枪已在充电
            end
        end
        remote_start_reply(orderinfo)
    end
    -- 启动充电 前的检查工作
    function Check_before_starting_charging(orderinfo)
        -- 0x00无
        -- 0x01设备编号不匹配
        -- 0x02枪已在充电
        -- 0x05未插枪
        -- 1.判断是否插枪。
        if orderinfo.station_id ~= Agreement.dev_ID then
            orderinfo.failure_reason = 0x01 -- 01设备编号不匹配
        elseif is_emergency_stop == true then
            orderinfo.failure_reason = 0x06 -- 失败 急停
        elseif not is_gun_plugged  then
            orderinfo.failure_reason = 0x05 -- 0x05未插枪
        elseif  device_config.allow_work == 0x01 then -- 0x01表示停止使用，锁定充电桩
            orderinfo.failure_reason = 0x6A -- 成功
        end
        return orderinfo
    end

    -- 启机命令回复（帧类型码 0x33）  下发充2
    function remote_start_reply(orderinfo)
        print("交易流水号:", orderinfo.transaction_id)
        print("枪号:", orderinfo.gun_num)
        print("启动结果:", orderinfo.start_result == 0x01 and " 成功" or "失败")
        print("失败原因（代码）:", string.format("%02X", orderinfo.failure_reason))

        if orderinfo.start_result == 0x01 then
            local isClear=  clear_energy()
            if isClear == false then
                -- 上报结束
                orderinfo.stop_reason = "4D"
            else
                -- 启动充电
                setSwitch(orderinfo.gun_num, true)
            end
            print("这里是计算后的数值:")
            --这里是计算后的数值
            orderinfo.peak_unit_price = (rates.peak.elec+rates.peak.service)   -- 尖单价
            orderinfo.peak_voltage_unit_price = (rates.mid_peak.elec+rates.mid_peak.service)    -- 峰单价
            orderinfo.flat_unit_price = (rates.flat.elec+rates.flat.service)     -- 平单价
            orderinfo.valley_unit_price =(rates.valley.elec+rates.valley.service)       -- 谷单价

            orderinfo.electric_meter_total_start_value = string.format("%010x",0)   -- 电表总起值
            if relay_state == 0 then
                print("启动充电失败")
                -- 继电器 启动失败
                orderinfo.stop_reason = "4D"
            else
                print("启动充电成功")
                orderinfo.stop_reason = "00"  -- 成功
            end

            local baocunOK = fskv.set("orderinfo" ..orderinfo.gun_num , orderinfo)
            if baocunOK == true then
                log.info("保存订单成功")
                fskv.sett("orderinfo"..orderinfo.gun_num,"switch_status", "01")
            else
                log.info("保存订单失败")
                -- 断开充电
                setSwitch(orderinfo.gun_num, false)
                orderinfo.stop_reason = "58"  -- 保存失败

            end
            -- 启动15秒之后执行的内容
            sys.timerStart(function()
                sys.taskInit(function()
                    print("15秒 上报数据")
                    realtime_data_upload(orderinfo)
                end)
            end,500)  -- 发现平台等不到 15秒 他会再发,不然他都说启电失败.
        else
            orderinfo.stop_reason = string.format("%02X", orderinfo.failure_reason)
        end

        if  orderinfo.stop_reason ~= "00" and  orderinfo.failure_reason ~= 0x02  then
            -- 上报结束
            start_dead_save_info(orderinfo)
        end
        -- 交易流水号）32010200000001（桩编码）01（枪号：1枪）01（启动结果：成功）00（失败原因：无）
        -- 发送内容
       -- 6129007861111301250307174207028F 61290078611113 01 10
        Agreement.instruction_mark = "33"
        send_data(orderinfo.transaction_id..Agreement.dev_ID.. orderinfo.gun_num..string.format("%02x", orderinfo.start_result)
        ..string.format("%02x", orderinfo.failure_reason))
    end

    -- 启动失败，保存上报3B 指令
    function start_dead_save_info(orderinfo)
        -- 断开充电
        for k=10, 20 do
            if fskv.get("orderinfo"..string.format("%02x",k)) == nil then
                local baocunOK = fskv.set("orderinfo"..string.format("%02x",k), orderinfo)
            end
        end
        sys.timerStart(End_of_charging(orderinfo),15000)
    end

    -- 1. 开机上报充电信息  2. 心跳为01  全部停止的时候，上报停止充电数据
    function StartUpReportCharging()
        log.info("断电续充")

        -- 1.查询出来，当前的所以订单
        for i = 1, 20 do
            local orderinfo =  fskv.get("orderinfo"..string.format("%02x", i))
            if orderinfo ~= nil then
                log.info("断电续充", "订单", i)
                log.debug(json.encode(orderinfo))
                if orderinfo.stop_reason == "00"   then
                    orderinfo =Check_before_starting_charging(orderinfo)
                    if string.format("%02x", i)  == orderinfo.gun_num
                        and orderinfo.failure_reason == 0x00
                        and orderinfo.start_result == 0x00
                        then
                         print("订单", i, "可以续充")
                        setSwitch(i, true)
                    else
                        print("订单", i, "不能续充")
                        End_of_charging(orderinfo)
                    end

                else
                    End_of_charging(orderinfo)
                end
            else
                log.info("断电续充", "订单", i, "不存在")
            end
        end
    end
-- #endregion

-- #region  停止充电
    -- 远程停机命令（帧类型码 0x36）
    function remote_stop_command(data)
        -- -- 测试数据（去掉起始标志、数据长度、序列号域、加密标志和帧校验域，只保留有效载荷部分）
        -- local data = "3201020000000101"
        local orderinfo =getOrderNull()
        local len = 1  -- 初始化偏移量
        -- 解析桩编号（7 字节，BCD 码，对应 14 个字符）
        orderinfo.station_id = data:sub(len, len + 13)
        len = len + 14
        -- 解析枪号（1 字节，BCD 码，对应 2 个字符）
        orderinfo.gun_num = data:sub(len, len + 1)
        print("桩编号:", Agreement.dev_ID)  -- 32010200000001
        print("枪号:", orderinfo.gun_num)

        local order =fskv.get("orderinfo"..orderinfo.gun_num)

        if order == nil then
            setSwitch(orderinfo.gun_num , false)
            orderinfo.failure_reason = 0x02  -- 枪未处于充电状态
        else
            --断开充电
            setSwitch(orderinfo.gun_num , false)
            orderinfo = order
            fskv.sett("orderinfo"..orderinfo.gun_num,"switch_status", "00")
            fskv.sett("orderinfo"..orderinfo.gun_num,"end_time", convertToCP56Time2a())
            fskv.sett("orderinfo"..orderinfo.gun_num,"stop_reason", "40")
        end

        -- 安全起见这里不管成功与否都要执行，停止充电。
        -- 这里判断是否可以停止订单。
        remote_stop_reply(orderinfo)
    end

    -- 远程停机命令回复（帧类型码 0x35）
    function remote_stop_reply(result)
        -- 输出结果
        print("桩编号:", Agreement.dev_ID)  -- 32010200000001
        print("枪号:", result.gun_num)      -- 1
        print("停止结果:", result.switch_status == "01" and "成功" or "失败")
        print("失败原因（代码）:", string.format("%02X", result.failure_reason))
        Agreement.instruction_mark = "35"
        -- 解析桩编号（7 字节，BCD 码，对应 14 个字符）
        send_data(Agreement.dev_ID..result.gun_num..result.switch_status..string.format("%02X", result.failure_reason))
        -- 解析失败原因（1 字节，BIN 码，对应 2 个字符）
        -- 将失败原因转换为描述
        print("停止充电  APP 停止40 ")
        local order =fskv.get("orderinfo"..result.gun_num)
        if order ~= nil then
            End_of_charging(result)
        else
            print("订单不存在")
        end
    end

    --  是否停止充电
    function is_stop_charge(orderinfo,isStopChargeBool)

        local balance = math.floor(orderinfo.balance-orderinfo.peak_unit_price) --   余额减去尖的价格,就是安全值
        local charged_amount = tonumber(orderinfo.charged_amount, 16)*0.0001 -- 899040*0.0001= 89元
        local stop_reason = orderinfo.stop_reason
        if balance == nil or charged_amount == nil then
            print("无效的余额或充电金额")
        elseif balance <=  charged_amount then
            print("余额不足，停止充电")
            stop_reason = "43"
        elseif orderinfo.is_gun_plugged == "00" then
            print("已拔抢，停止充电")
            stop_reason = "6B"
        elseif is_emergency_stop then
            print("急停开入")
            stop_reason = "72"
        elseif  relay_state == 0 then -- 0x56 充电启动失败，合闸失败
            print("继电器未打开")
            stop_reason = "56"
        -- 0x7B 充电异常中止，单体充电电压异常
        -- elseif orderinfo.peak_voltage_unit_price == 0 then
        --     print("电压过低停止")
        --     stop_reason = "41"

        -- elseif true then -- 功率过低停止 x42
        --     print("功率过低停止")
        --     stop_reason = "42"
        end

        if stop_reason ~= "00" then
            fskv.sett("orderinfo"..orderinfo.gun_num, "stop_reason", stop_reason)
            if isStopChargeBool == true then
                setSwitch(orderinfo.gun_num , false)
            end
            -- 这里应该断开充电
            End_of_charging(orderinfo)
        end
    end

-- #endregion

-- #region  充电记录查询
    -- 交易记录 0x3B   设备=>平台
    function  End_of_charging(data)
        print("指令  结束充电           0x3B    ")
        print("订单号:", data.transaction_id)
        local orderinfo = {}
        for k=1, 20 do
            local info = fskv.get("orderinfo"..string.format("%02x",k))
            if  info ~= nil then
                if info.transaction_id == data.transaction_id then    -- 结束上报次数
                    fskv.sett("orderinfo"..string.format("%02x",k),"end_up_times",os.time())
                    fskv.sett("orderinfo"..string.format("%02x",k),"end_up_number",info.end_up_number+1)
                    print("结束加次数成功.")
                    orderinfo = info
                    break
                end
            end
        end

        if orderinfo == nil then
            return
        end
        print("orderinfo.valley_electricity = ", json.encode(orderinfo))
        -- fskv.sett("orderinfo"..orderinfo.gun_num,"switch_status", "00")
        -- -- 尖峰平谷分别的电量 精确到小数点后四位
        orderinfo.peak_amount =   string.format("%08x",math.modf((orderinfo.peak_electricity * orderinfo.peak_unit_price)))   -- 尖金额
        orderinfo.peak_voltage_amount = string.format("%08x", math.modf((orderinfo.peak_voltage_electricity * orderinfo.peak_voltage_unit_price)))  -- 峰金额
        orderinfo.flat_amount =string.format("%08x", math.modf((orderinfo.flat_electricity * orderinfo.flat_unit_price)))   -- 平金额
        orderinfo.valley_amount =   string.format("%08x",math.modf((orderinfo.valley_electricity * orderinfo.valley_unit_price)))   -- 谷金额
        -- 输出价格

        if orderinfo ~= nil then
            orderinfo.end_time = convertToCP56Time2a()
            Agreement.instruction_mark = "3B"
            print("orderinfo.valley_electricity = ",orderinfo.valley_electricity)

            print(" 0x3B  = ",json.encode(orderinfo))
            send_data(orderinfo.transaction_id
            ..Agreement.dev_ID
            ..orderinfo.gun_num
            ..orderinfo.start_time
            ..orderinfo.end_time

            ..string.format("%08x",math.floor(orderinfo.peak_unit_price*1000)):gsub("(..)(..)(..)(..)", "%4%3%2%1")     -- 尖单价
            ..string.format("%08x",orderinfo.peak_electricity):gsub("(..)(..)(..)(..)", "%4%3%2%1")    -- 尖电量
            ..orderinfo.peak_electricity_with_loss:gsub("(..)(..)(..)(..)", "%4%3%2%1")      -- 计损尖电量
            ..orderinfo.peak_amount:gsub("(..)(..)(..)(..)", "%4%3%2%1")      -- 尖金额

            ..string.format("%08x",math.floor(orderinfo.peak_voltage_unit_price*1000)):gsub("(..)(..)(..)(..)", "%4%3%2%1")      -- 峰单价
            ..string.format("%08x",orderinfo.peak_voltage_electricity):gsub("(..)(..)(..)(..)", "%4%3%2%1")     -- 峰电量
            ..orderinfo.peak_voltage_electricity_with_loss:gsub("(..)(..)(..)(..)", "%4%3%2%1")     -- 计损峰电量
            ..orderinfo.peak_voltage_amount:gsub("(..)(..)(..)(..)", "%4%3%2%1")    -- 峰金额

            ..string.format("%08x",math.floor(orderinfo.flat_unit_price*1000)):gsub("(..)(..)(..)(..)", "%4%3%2%1")    -- 平单价
            ..string.format("%08x",orderinfo.flat_electricity):gsub("(..)(..)(..)(..)", "%4%3%2%1")    -- 平电量
            ..orderinfo.flat_electricity_with_loss:gsub("(..)(..)(..)(..)", "%4%3%2%1")    -- 计损平电量
            ..orderinfo.flat_amount:gsub("(..)(..)(..)(..)", "%4%3%2%1")    -- 平金额

            ..string.format("%08x",math.floor(orderinfo.valley_unit_price*1000)):gsub("(..)(..)(..)(..)", "%4%3%2%1")     -- 谷单价
            ..string.format("%08x",orderinfo.valley_electricity):gsub("(..)(..)(..)(..)", "%4%3%2%1")     -- 谷电量
            ..orderinfo.valley_electricity_with_loss:gsub("(..)(..)(..)(..)", "%4%3%2%1")     -- 计损谷电量
            ..orderinfo.valley_amount:gsub("(..)(..)(..)(..)", "%4%3%2%1")     -- 谷金额

            ..orderinfo.electric_meter_total_start_value     -- 电表总起值 10位
            ..string.format("%010x",orderinfo.electric_meter_total_end_value):gsub("(..)(..)(..)(..)(..)", "%5%4%3%2%1")     -- 电表总止值
            ..orderinfo.total_electricity:gsub("(..)(..)(..)(..)", "%4%3%2%1")   -- 总电量
            ..orderinfo.total_electricity_with_loss:gsub("(..)(..)(..)(..)", "%4%3%2%1")    -- 计损总电量
            ..orderinfo.charged_amount:gsub("(..)(..)(..)(..)", "%4%3%2%1")    -- 消费金额
            ..orderinfo.VIN    -- 电动汽车唯一标识
            ..orderinfo.transaction_identifier    -- 交易标识
            ..orderinfo.transaction_date_time   -- 交易日期、时间
            ..orderinfo.stop_reason    -- 停止原因
            ..orderinfo.physical_card_number    -- 物理卡号
            )
        end
    end

    -- 收到 交易记录确认帧（帧类型码 0x40）
    function parse_transaction_confirm(data)
        local result = {}
        local len = 1  -- 初始化偏移量

        -- 解析交易流水号（16 字节，BCD 码，对应 32 个字符）
        result.transaction_id = data:sub(len, len + 31)
        len = len + 32
        -- 解析确认结果（1 字节，BIN 码，对应 2 个字符）
        local confirm_result_hex = data:sub(len, len + 1)
        result.confirm_result = tonumber(confirm_result_hex, 16)
        len = len + 2

        -- 将确认结果转换为描述
        local confirm_results = {
            [0x00] = "上传成功",
            [0x01] = "非法账单"
        }
        local isdelter = false
        for k=1,20 do
            local orderinfoDate =fskv.get("orderinfo"..string.format("%02X",k))
            if   orderinfoDate ~= nil then
               if orderinfoDate.transaction_id == result.transaction_id then
                   isdelter = fskv.del("orderinfo"..string.format("%02X",k))
                   print("删除订单：","orderinfo"..string.format("%02X",k))
               end
            end
        end

        result.confirm_result_desc = confirm_results[result.confirm_result] or "未知结果"

        -- 输出结果
        print("交易流水号:", result.transaction_id)
        print("确认结果（代码）:", string.format("%02X", result.confirm_result))
        print("确认结果（描述）:", result.confirm_result_desc)

        if isdelter == false then
            print("删除订单失败：","orderinfo 订单号为 = "..result.transaction_id)
        end
        --  这里发送给上报的选项吧

    end
-- #endregion

-- #region 实时数据

    -- 收到解析读取实时监测数据请求（帧类型码 0x12）
    function realtime_data_request(data)
        local result = {}
        local len = 1  -- 初始化偏移量

        -- 解析桩编号（7 字节，BCD 码，对应 14 个字符）
        result.station_id = data:sub(len, len + 13)
        len = len + 14

        -- 解析枪号（1 字节，BCD 码，对应 2 个字符）
        result.gun_num = tonumber(data:sub(len, len + 1), 16)
        len = len + 2
        -- 输出结果
        print("桩编号:", result.station_id)
        print("枪号:", result.gun_num)
        realtime_data_upload(result)
    end

    -- 封装发送实时数据的方法
    function send_realtime_data(orderinfo, isSend)
        -- 设置指令标识为 13
        Agreement.instruction_mark = "13"
        -- 应该是默认就能发送,当执行查询事件的时候,就不需要再发送了。 这个需要每分钟查一次,5分钟进行一次上报,初次之外别的地方调用这个方法的时候,都需要进行发送.
        if isSend == nil or isSend == true then
            send_data(orderinfo.transaction_id ..
                -- 桩编号
                Agreement.dev_ID ..
                -- 枪号
                orderinfo.gun_num ..
                -- 枪状态
                orderinfo.gun_start ..
                -- 枪是否归位
                orderinfo.is_gun_homing ..
                -- 是否插枪
                orderinfo.is_gun_plugged ..
                -- 输出电压
                orderinfo.output_voltage:gsub("(..)(..)", "%2%1")..
                -- 输出电流
                orderinfo.output_I:gsub("(..)(..)", "%2%1")..
                -- 枪线温度
                orderinfo.gun_cable_temperature ..
                -- 枪线编码
                orderinfo.gun_cable_code ..
                -- 电池电量
                orderinfo.soc ..
                -- 电池组最高温度
                orderinfo.battery_pack_max_temperature ..
                -- 累计充电时间
                orderinfo.cumulative_charging_time:gsub("(..)(..)", "%2%1") ..
                -- 剩余时间
                orderinfo.remaining_time..
                -- 充电度数
                orderinfo.charged_degree:gsub("(..)(..)(..)(..)", "%4%3%2%1") ..
                -- 计损充电度数
                orderinfo.loss_charged_degree ..
                -- 已充金额
                orderinfo.charged_amount:gsub("(..)(..)(..)(..)", "%4%3%2%1") ..
                -- 硬件故障
                orderinfo.hardware_fault
            )
        end
    end




    -- 记录上一次执行 realtime_data_upload 的时间
    local last_execution_time = 0
    -- 执行次数
    local up_execution_count = 0

    -- 上传实时监测数据
    -- 上送充电枪实时数据，周期上送时，待机5分钟、充电15秒
    -- 13（类型）  isSend 是否进行发送
    function realtime_data_upload(data,isSend)

        print("上传实时监测数据")
        -- 更新上一次执行时间
        last_execution_time = os.time()

        local orderinfo = getOrderNull()
        if fskv.get("orderinfo" .. data.gun_num) == nil then
            log.info("查询是否占用，没有可以充电= ", orderinfo.gun_num)
            orderinfo.gun_start = "02"  -- 状态 0x03：空闲
            orderinfo.is_gun_plugged = isPlugged() and "01" or "00"  -- 是否插枪 00否 01是
            print("上传实时监测数据,抢状态= ",orderinfo.is_gun_plugged)
            -- 发送实时数据
            send_realtime_data(orderinfo, isSend)
        else
            orderinfo = fskv.get("orderinfo" .. data.gun_num)
            print("上传实时监测数据= ", json.encode(orderinfo))
            orderinfo.gun_start = "03"  --枪状态 0x03：充电中
            -- 这里判断电量值不为 nui ,2500
            local electricity_Difference  =0
            local iselectr_info,elec_Data = get_electricity_data()
            if iselectr_info== true then
                print("elec_Data= ",json.encode(elec_Data))
                -- {"W":0,"I":0,"C":0,"kWh":1200= 0.12,"V":0}
                orderinfo.output_voltage =  string.format("%04X", elec_Data.V) --输出电压4位  220.5V  0x89D
                orderinfo.output_I = string.format("%04X", elec_Data.I) --输出电流 4位
                orderinfo.gun_cable_temperature = string.format("%02X", elec_Data.C)  --枪线温度  偏移量-50度 不知道啥意思
                -- 获取到最新的用电值
                local new_electric_value = elec_Data.kWh  --  这里已经是 * 1000 的结果了。
                print("电表总起值 10位= ",orderinfo.electric_meter_total_start_value)
                -- 计算充电度数 精确到4W位小数 这里也可以不计算，
                orderinfo.charged_degree =string.format("%08X", new_electric_value - tonumber(orderinfo.electric_meter_total_start_value,16))
                print("电表总end值 10位= ",orderinfo.electric_meter_total_end_value)
                -- 计算电量差值 电表总止值
                if new_electric_value > orderinfo.electric_meter_total_end_value then
                    electricity_Difference = new_electric_value-orderinfo.electric_meter_total_end_value
                end
                orderinfo.electric_meter_total_end_value = new_electric_value
                print("电量差值= ",electricity_Difference)
                print("elec_Data.w = ", elec_Data.W)
                print("device_config.max_allowed_output_power = ", device_config.max_allowed_output_power)
                if elec_Data.W*0.1> device_config.max_allowed_output_power then
                    print("交流保护动作")
                    stop_reason = "6F"
                end
            else
                orderinfo.stop_reason = "4D"
                print("获取电量失败")
            end

            --需要上传的内容。
            orderinfo.is_gun_plugged =isPlugged() and "01" or "00"  -- 是否插枪 00否 01是

            -- 累计充电时间
            local startDate = stringtoCP56Time2a(orderinfo.start_time)
            orderinfo.cumulative_charging_time = string.format("%04X", calculateElapsedMinutes(startDate))   --累计充电时间分钟

            -- 判断在那个阶段。
            local Price_grade=  Billingmodel.time_slots[getCurrentTimeSegment()]
            print("Price_grade= ",Price_grade)

            print("orderinfo.electricity_Difference= ",electricity_Difference)
            if Price_grade == 0 then  --  0x00：尖费率 0x01：峰费率 0x02：平费率 0x03：谷费率
                -- 这里电价加服务费的费用已经 精确到了4位小数的值。
                orderinfo.peak_electricity =  orderinfo.peak_electricity+ electricity_Difference -- 尖电量
            elseif  Price_grade == 1  then
                orderinfo.peak_voltage_electricity =  orderinfo.peak_voltage_electricity+ electricity_Difference -- 峰电量
            elseif  Price_grade == 2  then
                orderinfo.flat_electricity =  orderinfo.flat_electricity+ electricity_Difference -- 平电量
            elseif Price_grade == 3  then
                orderinfo.valley_electricity =  orderinfo.valley_electricity+ electricity_Difference -- 谷电量
            end
            print("orderinfo.charged_degree= ",orderinfo.charged_degree)
            -- 总金额
            orderinfo.charged_amount  =
                string.format("%08x",math.modf(
                    (orderinfo.peak_electricity * orderinfo.peak_unit_price  -- 尖单价*0.0001   0.56* 1 = 0.56   0.56* 0.0001 = 0.000056 0.56* 5600
                        + orderinfo.peak_voltage_electricity * orderinfo.peak_voltage_unit_price  -- 尖0x01：峰费率单价
                        + orderinfo.flat_electricity * orderinfo.flat_unit_price  -- 平单价
                        + orderinfo.valley_electricity * orderinfo.valley_unit_price     -- 谷单价
                    )))  -- *0.0001  精确到4位小数
            -- 一样的阶段就记录
            fskv.set("orderinfo".. data.gun_num,orderinfo)
            -- 电费价格
            print("尖 orderinfo.peak_unit_price= ",orderinfo.peak_unit_price)
            print("峰 orderinfo.peak_voltage_unit_price= ",orderinfo.peak_voltage_unit_price)
            print("平 orderinfo.flat_unit_price= ",orderinfo.flat_unit_price)
            print("谷 orderinfo.valley_unit_price= ",orderinfo.valley_unit_price)
            print("orderinfo.charged_amount= ", tonumber(orderinfo.charged_amount,16))

            send_realtime_data(orderinfo, isSend)
            -- 充电结束
            is_stop_charge(orderinfo,true)

        end

        print("上传实时监测数据= ",json.encode(orderinfo))
    end

    --  5分钟执行一次的任务
    function  task_every_5_minutes()
        -- 启动一个计时器，每5分钟检查一次
        sys.timerLoopStart(function()
            print("5分钟执行一次的任务1")
            sys.taskInit(function()
                local current_time = os.time()
                --  检查是否已经过了5分钟（300秒）
                if current_time - last_execution_time >= 60 then
                    up_execution_count = up_execution_count + 1
                    local rboor = false
                    print("up_execution_count = ",up_execution_count)
                    if up_execution_count >= 2 then
                        up_execution_count = 0
                        rboor = true
                    end

                    -- 调用 realtime_data_upload 方法
                    local info = fskv.get("orderinfo"..string.format("%02x",1))
                    if  info ~= nil then
                        print("rboor = ",rboor)
                        realtime_data_upload(info,rboor)
                    else
                        local info={gun_num = "01"}
                        realtime_data_upload(info)
                    end
                end

                -- 订单上报
                for k=1, 20 do
                    local info = fskv.get("orderinfo"..string.format("%02x",k))
                    if  info ~= nil then
                        -- 停止上报
                        if  info.stop_reason  ~= "00" then
                            -- 判断是否已经超过5分钟
                            if current_time - info.end_up_times >= 60 then
                                End_of_charging(info)
                                -- 判断错误代码，这个先预留着。
                            end
                            print("订单结束上报次数：",info.end_up_number)
                            if(info.end_up_number>3) then
                                fskv.del("orderinfo"..string.format("%02x",k))
                                print("删除订单：","orderinfo"..string.format("%02x",k))
                            end
                        end
                    end
                    sys.wait(3000)
                end
                print("5分钟执行一次的任务1 end")
            end)
        end, 60000)  -- 300000 5分钟  测试期间 调整为 1分钟
    end

    -- 查询抢状态循环上报  有心跳之后，开始上报
    function  get_gun_status()
       local temporary =  isPlugged()
        -- 获取插枪状态。
       if is_gun_plugged ~=  temporary  then
            -- 赋值最新的值
            is_gun_plugged = temporary
            -- 发送状态
            local data = {
                gun_num = "01"
            }
            realtime_data_upload(data)
            -- 判断抢是从插着的状态变为拔出， 就需要断开充电了，而且还需要上报数据。
            if not temporary  then
                -- 这里需要判断是否插电源
            end
       end
    end
-- #endregion

-- #region 余额更新

     -- 收到解析远程账户余额更新请求（帧类型码 0x42）
    function remote_account_balance_update(data)
        local result = {}
        local len = 1  -- 跳过起始标志（2 字节）和数据长度（1 字节）
        -- "320102000000010100000000D14B0A540000000072EA"
        -- 解析桩编码（7 字节，十六进制）
        result.station_code = data:sub(len, len + 13)
        len = len + 14

        -- 解析枪号（1 字节，十六进制）
        result.gun_num = tonumber(data:sub(len, len + 1), 16)
        len = len + 2

        -- 解析物理卡号（8 字节，十六进制）
        result.physical_card_number = data:sub(len, len + 15)
        len = len + 16

        -- 解析修改后账户金额（8 字节，十六进制）
        result.balance = tonumber(data:sub(len, len + 7), 16)
        len = len + 8

        -- 输出结果
        print("1 桩编码:", result.station_code)
        print("2 枪号:", result.gun_num)
        print("23 物理卡号:", result.physical_card_number)
        print("1 修改后账户金额:", result.balance)
        remote_account_balance_update_confirm(result)
    end

    -- 回复远程账户余额更新确认帧（帧类型码 0x41）
    -- 42（类型）32010200000001  （桩编码）01（枪号）00000000D14B0A54（物理卡号：D14B0A54）00000000（修改后账户金额：0）
    function remote_account_balance_update_confirm(data)
        local  orderinfo = fskv.get("orderinfo" .. data.gun_num)
        if  orderinfo ~= nil then
            print("1 修改后账户金额:", data.modified_account_amount)
            fskv.sett("orderinfo" .. data.gun_num,"balance",string.format("%08X",data.balance))
            -- 发送内容
            Agreement.instruction_mark = "41"
            send_data(orderinfo.transaction_id..Agreement.dev_ID..orderinfo.gun_num
            ..orderinfo.physical_card_number
            ..orderinfo.balance)

        end
    end

-- #endregion
