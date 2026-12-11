-- device_config = {
--     min_power=any, -- 设备最低功率，单位W（瓦）
--     max_power=any, -- 设备最大功率，单位W（瓦）
--     idle_wait_time=any, -- 空载等待时间
--     full_wait_time=any, -- 充满等待时间
--     heartbeat_interval=any, -- 心跳间隔
--     charging_data_interval=any, -- 充电数据汇报间隔时间
--     operating_voltage=any, -- 工作电压
--     device_info_reporting=any, -- 设备信息上报
--     temp_alarm_threshold=any, -- 温度报警阀值
--     smoke_alarm_status=any -- 烟雾报警状态
--     -- 问题点，两个字符串需要提前商定如何截取
--     -- connection_address = content:sub(31,-), -- 连接地址
--     -- port = content:sub(31+#connection_address,0), -- 端口
--     -- is_debug_enabled =content:sub(0,) -- 是否开启调试
-- }
-- 是否开始查询充电状态
isNotStartQueryChargeStatus = false


-- 消息结构
Agreement = {
    header = "66668888", -- 帧头8位  666688880012010A777720 20位    22+20 = 42
    len = 0x0000, -- 帧长 4 位 Short
    protocol_Ver = 0x01, -- 协议版本	0x01 2位
    comm_Flag = 0x0A, -- 通讯标识		0A  收到 0b 回复b0
    msg_ID = "7777", -- 消息ID 7777 随机数   --同一个交互请求相同
    rewire_number = 0x00, -- 重发次数 2位
    dev_ID_Len = 20, -- 设备 ID 长度	4位
    dev_ID = "", -- 设备 ID  20位   8+4+2+2+4+4 = 24
    instruction_mark = "A001", -- 指令标识	 4位	 Instruction Mark
    cmd_Content = "", -- 指令内容
    check_Sum = "" -- 校验值 4位
}

-- //设备注册信息
DeviceRegistrationInfo = {
    signal_value = 0x0F, -- 0F        信号值
    main_control_version = 0x0001, -- 0001      主控版本
    card_reader_version = 0x0001, -- 0001      刷卡板版本
    communication_module_version = 0x0001, -- 0001      通讯模块版本
    socket_count = 0x0A, -- 0A        插座数
    device_type = 0x00, -- 00        设备类型
    self_check_result = 0x00, -- 00  自检结果   00自检正常 01异常
    sim_card_number = mobile.imei(), -- 460014127508221  Sim卡号 卡号
    ccid = mobile.imei(), -- 89860123801700552726 CCID号
    operator_type = 0x00 -- 02 运营商 0x00 移动 0x01 电信 0x02 联通 0x03 其他
}

-- 注册信息返回内容
StationProtocolResponse = {
    current_server_time = "", -- 当前服务器时间，Unix 时间戳，精度：秒
    login_result = "", -- 登陆结果，0x00：登陆成功，0x01：桩未注册，0x02：桩号重复，0x03：预留字段
    max_power = "",    -- 设备最大功率，单位W（瓦）
    min_power = "",    -- 设备最低功率，单位W（瓦）
    max_current = "",  -- 设备最大电流，单位A（安培）
    min_current = "",  -- 设备最小电流，单位A（安培）
    max_voltage = "",  -- 设备最大电压，单位V（伏特）
    min_voltage = ""   -- 设备最小电压，单位V（伏特）
}

-- 心跳
HeartbeatPacket = {
    device_status = 0x00, -- uint8_t 设备状态  00 正常  01 故障 02 升级中 03 维护中
    device_current = 0x00000000, -- int32_t 设备电流，单位A  0x00000000
    device_voltage = 0x00000000, -- int32_t 设备电压，单位V	0x00000000
    device_power = 0x00000000, -- int32_t 设备功率，单位W	0x00000000
    device_temperature = 0x0000 -- int16_t 设备温度，保留两位小数 0x0000  	//心跳返回
}

-- 心跳返回 Heartbeat return
HeartbeatReturn = {
    server_time = "",       -- uint32_t 服务器时间 4位   当前服务器时间	Int	4	Unix 时间戳	精度 ：秒
    is_all_stop = 0x00,     -- uint8_t 全部通道停止充电	Byte	1	0x00	00 不停止，// 01 全部停电
    stop_reason = 0x0000    -- int16_t 停止充电原因	Short	2	0x0000	0000  不停止充电返回码 其他按照故障码，结束充电要上报
}


-- 计费模型
Billingmodel = {
    modelType = "",      -- 模型类型  -- 计费方式 00:A. 功率段-分钟数     01:B. 分时段-电费服务费    02:C. 时间定长    03:D. 固定电量
    powerSegmentCount = 0, -- 功率段数量 （开始功率--->每分钟费用）
    timeSegmentCount = 0,  -- 时间段数量 （循环 （开始时间----->标识））
    chargingDuration = 0,   -- 充电时长
    power = {}, -- 功率段
    time = {} -- 时间段
}

-- Billingmodel.power= {
--     -- startPower = 0.0, -- 开始功率
--     -- endPower = 0.0, -- 结束功率
--     -- minutes = 0, -- 分钟数
--     -- costPerMinute = 0.0, -- 每分钟费用
-- }

-- Billingmodel.time = {
--     startTime = "", -- 开始时间
--     endTime = "", -- 结束时间
--     electricityCost = 0.0, -- 电费
--     serviceFee = 0.0, -- 服务费
--     identifier = "", -- 标识  0 尖 1峰 2平 3谷 4 深谷5,深深谷......(最多四十八段)   循环 （开始时间----->标识）
-- }

-- 订单数据
order_data = {
    charge_start_result = "00", -- 启动充电结果 00：成功 01：失败
    not_start_reason = 0, -- 未成功启动原因-- 00：启动成功  -- 01：正常充电中，无法启动
    socket_number = any, -- 插座号
    charge_begin_type = any, -- 开启充电类型 00：本地启动 01：远程启动
    charge_start_mode = any, -- 启动充电方式 01：平台远程启动  02：电卡启动    03：密码启动
    order_number = any, -- 订单号
    is_new_order = "00", -- 是否新订单 (单号重复，累加订单） 00：否 01：是
    is_interruption_order = "00", -- 是否是断电续传订单 00：否 01：是
    billing_method = any, -- 计费方式00：A. 功率段-分钟数  01：B. 分时段-电费服务费 02：C. 时间定长 03：D. 固定电量
    charging_params = any, -- 开电参数 0：默认参数 1：自定义参数  "00000000"
    charge_mode = any, -- 自动充电方式，根据内容对应取值
    mini_power = any, -- 最低功率
    max_power = any, -- 最大功率
    idle_time = any, -- 空等时间
    full_time = any, -- 充满等待时间
    max_duration = any, -- 最大时长
    server_time = any, -- 服务器当时时间 4位 -- 开始充电时间
    batt_limit_SOC = any, -- 电池电量上限 2
    cont_after_int = any, -- 中途断电来电后是否继续充电
    accum_if_same_order = any, -- 订单号相同是否累加
    gun_mandatory = any,     -- 是否必须插枪
    reserved_time = any,     -- 预约充电时间

-- 5.0 查询需要上报的信息
    satart_P = any, -- 开始充电功率
    current_charge_power = any,   -- 当前功率
    cf_cnt = any, -- A 通道有功电能脉冲计数，无符号  0x000000
    total_charge_duration = any,     -- 总可以充电时间
    charged_time = any,         -- 已充电时间  分钟  8位,
    electric_current = any, -- 电流 0x00000000
    voltage = any,  -- 电压
    temperature = any, -- 温度
    current_battery_soc = any,  --当前电瓶电量 SOC百分比 4位 0000
    consumed_power = any  -- 已消耗电量
}
-- 停止充电数据
stopChargeData = {
    stopChargeType = "01", -- 停止充电类型  00：本地 01：远程
    stopResult = "00",      -- 停止结果  00：成功 01：失败
    stopReason = "0000", -- 停止原因 0001：充满自停    0002：充满结束    0003：手动结束  0004：功率过大    0005：空载结束    0006：中途异常拔掉插座    0007：计时结束    0008：温度过高    0009：设备故障    0100: 用户主动停止    0101：管理员停止
    billingMethod = "00", -- 计费方式 00:A. 功率段-分钟数     01:B. 分时段-电费服务费    02:C. 时间定长    03:D. 固定电量
    chargedCost = 0x00000000, -- 已充电费用  时间 Or 电量  8位  00001253
    chargedTime = 0x00000000, -- 已充电时间  分钟  8位
    chargedEnergy = 0x0000, -- 已充电电量  4位 0000
    currentSOC = 0x0000,    -- 当前SOC(电池电量) 0000
    endTimeStamp = HeartbeatReturn.server_time, -- 结束充电时间戳
    socket_number = any, -- 插座号
    order_num = any -- 订单号
}

-- 12设置设备配置信息
device_config = {
    min_power = 5, -- 设备最低功率，单位W（瓦）
    max_power = 750, -- 设备最大功率，单位W（瓦）
    idle_wait_time = 0.5, -- 空载等待时间
    full_wait_time = 1800, -- 充满等待时间
    heartbeat_interval = 12000, -- 心跳间隔
    charging_data_interval = 12000, -- 充电数据汇报间隔时间
    operating_voltage = 230, -- 工作电压
    device_info_reporting = "", -- 设备信息上报
    temp_alarm_threshold = 70, -- 温度报警阀值
    smoke_alarm_status = "", -- 烟雾报警状态
    connection_address = "81.70.104.245", -- 连接地址
    port = "8888", -- 端口
    is_debug_enabled = 0x00 -- 是否开启调试
}

-- 电能信息
power_info  = {
    IA_RMS      = 0.000001,  -- A 通道电流有效值寄存器，无符号  0x000000
    IB_RMS      = 0.000001,  -- B 通道电流有效值寄存器，无符号  0x000000
    V_RMS       = 0.000001,  -- 电压有效值寄存器，无符号      0x000000
    A_WATT      = 0.000001,  -- A 通道有功功率寄存器，有符号  0x000000
    B_WATT      = 0.000001,  -- B 通道有功功率寄存器，有符号  0x000000
    CFA_CNT     = 0.000001,  -- A 通道有功电能脉冲计数，无符号  0x000000
    CFB_CNT     = 0.000001,  -- B 通道有功电能脉冲计数，无符号  0x000000
}
