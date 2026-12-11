-- 是否插枪
is_gun_plugged = false
-- 急停按钮 -- 急停回复。
is_emergency_stop = false
-- 是否接地
is_grounded = false
-- 继电器状态  -- 0 代表已经接通， 1 代表已经断开
relay_state = 1


-- 测试数据（去掉起始标志、数据长度、序列号域、加密标志和帧校验域，只保留有效载荷部分）

--



-- 消息结构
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
    dev_ID = nul, -- 设备 ID  14位
    instruction_mark = "A001", -- 指令标识	 4位	 Instruction Mark
    cmd_Content = "", -- 指令内容
    check_Sum = "" -- 校验值 4位
}

-- //设备注册信息
DeviceRegistrationInfo = {
    socket_count = 0x01, -- 0A        插座数
    device_type = 0x00, -- 00        设备类型
    net_type = 0x00, -- 00        网络类型
    firmware_ver= "56342E312E353000", -- 固件版本
    ccid = mobile.imei(), -- 89860123801700552726 CCID号
    operator_type = 0x00 -- 02 运营商 0x00 移动 0x01 电信 0x02 联通 0x03 其他
}


-- 注册信息返回内容
StationProtocolResponse = {
    -- current_server_time = "", -- 当前服务器时间，Unix 时间戳，精度：秒
    login_result = "", -- 登陆结果，0x00：登陆成功，0x01：桩未注册，0x02：桩号重复，0x03：预留字段
    -- max_power = "",    -- 设备最大功率，单位W（瓦）
    -- min_power = "",    -- 设备最低功率，单位W（瓦）
    -- max_current = "",  -- 设备最大电流，单位A（安培）
    -- min_current = "",  -- 设备最小电流，单位A（安培）
    -- max_voltage = "",  -- 设备最大电压，单位V（伏特）
    -- min_voltage = ""   -- 设备最小电压，单位V（伏特）
}


-- 计费模型
Billingmodel = {
    modelType = "",      -- 模型类型  -- 计费方式 00:A. 功率段-分钟数     01:B. 分时段-电费服务费    02:C. 时间定长    03:D. 固定电量
    version= "",         -- 版本号0000
    powerSegmentCount = 0, -- 功率段数量 （开始功率--->每分钟费用）
    timeSegmentCount = 0,  -- 时间段数量 （循环 （开始时间----->标识））
    chargingDuration = 0,   -- 充电时长
    power = {}, -- 功率段
    time = {},-- 时间段
    rates = {}, -- 尖峰平谷电费+ 服务费
    time_slots={}, --  时段费率号 (48字节)
    loss_ratio = 0.00 -- 损耗率
}


rates = {
    peak = { elec = 1.30000, service = 0.40000 },    -- 尖费率
    mid_peak = { elec = 1.50000, service = 0.40000 },-- 峰费率
    flat = { elec = 1.00000, service = 0.40000 },    -- 平费率
    valley = { elec = 0.80000, service = 0.40000 }   -- 谷费率
}


-- 12设置设备配置信息
device_config = {
    allow_work = 0x00, -- 是否允许工作
    min_power = 5, -- 设备最低功率，单位W（瓦）
    max_power = 7500, -- 设备最大功率，单位W（瓦）
    max_allowed_output_power =7500, -- 设备最大允许输出功率，单位W（瓦）, -- 解析充电桩最大允许输出功率（1 字节，十六进制） 1BIN 表示 1%，最大 100%，最小30%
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
    is_debug_enabled = 0x00, -- 是否开启调试
    sn =string.sub(mobile.imei(), -14), -- 设备序列号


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


-- 获取到订单空值
function getOrderNull()
    local orderinfo = {}
    orderinfo.transaction_id="00000000000000000000000000000000" -- 订单编号
    orderinfo.gun_num = "01" -- 抢号
    orderinfo.is_gun_homing = "02" --枪是否归位
    orderinfo.is_gun_plugged = "01" --是否插枪 00否 01是
    orderinfo.output_voltage = "0000" --输出电压4位  220.5V  0x89D
    orderinfo.output_I = "0000" --输出电流 4位
    orderinfo.gun_cable_temperature = "00"  --枪线温度  偏移量-50度 不知道啥意思
    orderinfo.gun_cable_code = "0000000000000000" --枪线编码
    orderinfo.soc = "00"    --SOC
    orderinfo.battery_pack_max_temperature = "00"   --电池组最高温度
    orderinfo.cumulative_charging_time = "0000"   --累计充电时间
    orderinfo.remaining_time = "0000" --剩余时间
    orderinfo.charged_degree = "00000000" --充电度数
    orderinfo.loss_charged_degree = "00000000" --计损充电度数
    orderinfo.hardware_fault = "0000" --硬件故障
    orderinfo.start_result = 0x00 --启动结果  00 失败
    orderinfo.failure_reason = 0x00  -- 故障原因 枪已在充电
    -- 启动用到的
    orderinfo.Trade_mark = "01"  -- app启动
    orderinfo.balance = 0 --余额
    orderinfo.start_time = string.format("%014x",0)
    orderinfo.end_time = string.format("%014x",0)
    ---====================================================
    orderinfo.peak_unit_price = string.format("%08x",0)  -- 尖单价
    orderinfo.peak_electricity =  string.format("%08X",0)   -- 尖电量
    orderinfo.peak_electricity_with_loss =  string.format("%08x",0)   -- 计损尖电量
    orderinfo.peak_amount =  string.format("%08x",0)   -- 尖金额
    orderinfo.peak_voltage_unit_price =  string.format("%08x",0)   -- 峰单价
    orderinfo.peak_voltage_electricity =  string.format("%08x",0)  -- 峰电量
    orderinfo.peak_voltage_electricity_with_loss = string.format("%08x",0)   -- 计损峰电量
    orderinfo.peak_voltage_amount = string.format("%08x",0)  -- 峰金额
    orderinfo.flat_unit_price = string.format("%08x",0)  -- 平单价
    orderinfo.flat_electricity = string.format("%08x",0)  -- 平电量
    orderinfo.flat_electricity_with_loss = string.format("%08x",0)  -- 计损平电量
    orderinfo.flat_amount = string.format("%08x",0)  -- 平金额
    orderinfo.valley_unit_price = string.format("%08x",0)  -- 谷单价
    orderinfo.valley_electricity = string.format("%08x",0)  -- 谷电量
    orderinfo.valley_electricity_with_loss = string.format("%08x",0)  -- 计损谷电量
    orderinfo.valley_amount = string.format("%08x",0)  -- 谷金额
    orderinfo.electric_meter_total_start_value = string.format("%010x",0)   -- 电表总起值 10位
    orderinfo.electric_meter_total_end_value = 0  -- string.format("%010x",0)   -- 电表总止值
    orderinfo.total_electricity = string.format("%08x",0)  -- 总电量
    orderinfo.total_electricity_with_loss = string.format("%08x",0)  -- 计损总电量
    orderinfo.charged_amount = string.format("%08x",0)  -- 消费金额
    orderinfo.VIN = "0000000000000000000000000000000000"  -- 电动汽车唯一标识
    orderinfo.transaction_identifier = "01"  -- 交易标识
    orderinfo.transaction_date_time = string.format("%014x",0)  -- 交易日期、时间
    orderinfo.stop_reason = "00"  -- 停止原因
    orderinfo.physical_card_number = "0000000000000000"  -- 物理卡号
    ---====================================================
    -- 冗余字段
    orderinfo.end_up_times = 0     -- 结束上报次数
    orderinfo.end_up_number = 0    -- 结束上报时间
    -- orderinfo.old_Price_grade ="04"   -- 上次费率   -- 0x00：尖费率 0x01：峰费率 0x02：平费率 0x03：谷费率

    -- 上一次的电量值
    orderinfo.old_electricity = 0
    -- 开关状态 停止结果  00 关 01 开
    orderinfo.switch_status = "00" --  00 关 01 开 -- 0x00失败 0x01成功




    return orderinfo
end
