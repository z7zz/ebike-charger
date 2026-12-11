
-- LuaTools需要PROJECT和VERSION这两个信息
PROJECT = "i2sdemo"
VERSION = "1.0.0"

--[[
本demo暂时只在air101/103/601测试过
对于EC618系列的模块,例如Air780E/Air700E,请使用audio库进行快捷播放

本demo需要外挂ES8311 codec芯片, 可使用海凌科的w800音频开发板进行测试

https://detail.tmall.com/item.htm?abbucket=2&id=670202333872
]]

-- sys库是标配
sys = require("sys")
--[[特别注意, 使用http库需要下列语句]]
_G.sysplus = require("sysplus")


-- Air780E的AT固件默认会为开机键防抖, 导致部分用户刷机很麻烦
if rtos.bsp() == "EC618" and pm and pm.PWK_MODE then
    pm.power(pm.PWK_MODE, false)
end

sys.taskInit(function()
    -----------------------------
    -- 统一联网函数, 可自行删减
    ----------------------------
    if mobile then
        -- Air780E/Air600E系列
        --mobile.simid(2)
        -- LED = gpio.setup(27, 0, gpio.PULLUP)
        device_id = mobile.imei()
        log.info("ipv6", mobile.ipv6(true))
        sys.waitUntil("IP_READY", 30000)
    elseif http then
        sys.waitUntil("IP_READY")
    else
        while 1 do
            sys.wait(1000)
            log.info("http", "当前固件未包含http库")
        end
    end
    log.info("已联网")
    sys.publish("net_ready")
end)


if wdt then
    --添加硬狗防止程序卡死，在支持的设备上启用这个功能
    wdt.init(9000)--初始化watchdog设置为9s
    sys.timerLoopStart(wdt.feed, 3000)--3s喂一次狗
end

sys.taskInit(function()

    sys.waitUntil("net_ready") -- 等联网

    sys.wait(500)
    local multimedia_id = 0
    local i2c_id = 0
    local i2s_id = 0
    local i2s_mode = 0
    local i2s_sample_rate = 44100
    local i2s_bits_per_sample = 16
    local i2s_channel_format = 0
    local i2s_communication_format = 0
    local i2s_channel_bits = 32

    local pa_pin = 20
    local pa_on_level = 1
    local pa_delay = 20
    local power_pin = 255
    local power_delay = 0

    local voice_vol = 70

    i2c.setup(i2c_id,i2c.FAST)
    i2s.setup(i2s_id, i2s_mode, i2s_sample_rate, i2s_bits_per_sample, i2s_channel_format, i2s_communication_format,i2s_channel_bits)

    audio.config(multimedia_id, pa_pin, pa_on_level, power_delay, pa_delay, power_pin)
    audio.setBus(multimedia_id, audio.BUS_I2S,{chip = "es8311",i2cid = i2c_id , i2sid = i2s_id})	--通道0的硬件输出通道设置为I2S

    -- 播放参数设置
    audio.start(multimedia_id, audio.PCM, 1, 16000, 16)
    -- 音量设置
  --  audio.pm(multimedia_id,audio.RESUME)


    -- PCM播放演示, 16k采样率, 16bit采样深度
    local file_size = fs.fsize("/luadb/test.pcm")
    print("/luadb/test.pcm size",file_size)

    local f = io.open("/luadb/test.pcm", "rb")
    if f then
        local xx =1
        while 1 do
            local data = f:read(4096)
            print("1-"..xx)
            xx = xx + 1
            -- print("-------------")
            if not data or #data == 0 then
                break
            end
            audio.write(0, data)
            sys.wait(100)
        end
        f:close()
        audio.pause(multimedia_id, true)
    end
    --播放参数设置

    -- mp3测试
    -- 推荐使用ffmpeg对mp3文件进行预处理, 必须转成单声道
    --  ffmpeg -i abc.mp3 -ac 1 -map_metadata -1 -y out.mp3
    -- Air101/Air103/Air601支持采样率 8~44.1k, 深度8-16bit, 以下是转成16k采样率
    --  ffmpeg -i abc.mp3 -ac 1 -map_metadata -1 -ar 16000 -y out.mp3
    -- GET请求,但下载到文件
    print("开始播放mp3")

    audio.start(multimedia_id, audio.PCM, 1, sample_rate, bits_per_sample)
    audio.pause(multimedia_id, false)

    local path = "/luadb/test_16k.mp3"

    local decoder = codec.create(codec.MP3)     -- 创建编解码用的codec
    log.info("decoder", decoder)

    -- print("13")
    --audio.play(0, path)

    -- sys.wait(3000)
    -- path = "/luadb/test_16k.mp3"
    -- audio.play(0, path)
    -- decoder从文件中解析出音频信息
    local result, audio_format, num_channels, sample_rate, bits_per_sample, is_signed= codec.info(decoder, path)
    log.info("info", result, audio_format, num_channels, sample_rate, bits_per_sample, is_signed)
    if result then
        print("音频格式:", audio_format, "声道数:", num_channels, "采样率:", sample_rate, "位深:", bits_per_sample)
        -- 按mp3实际情况切换采样率和采样深度

        -- audio.start(multimedia_id, audio.MP3, num_channels, sample_rate, bits_per_sample)
        -- audio.pm(multimedia_id,audio.RESUME)
        -- 音频数据缓存区大小
        local buff = zbuff.create(8*1024)
        print("buff", buff)
        -- log.info("sys", rtos.meminfo("sys"))
        log.info("buff", buff)
        while 1 do
            log.info("尝试解码")
            local result = codec.data(decoder, buff, 4096)
            log.info("解析结果", result)
            if result then
                while 1 do
                    -- 判断底层缓冲区是否空闲, 不空闲就需要等待
                    local max, remain = i2s.txStat(0)
                    print("max", max, "remain", remain)
                    if max == 0 then
                        sys.wait(120)
                        break
                    end
                    if remain > (max / 2) then
                        sys.wait(10) -- sys.waitUntil("AUDIO_INC", 10)
                    else
                        break -- 已经足够空闲,写入数据就好
                    end
                end
                audio.write(0, buff)
                -- sys.wait(100)
                log.info("音频数据已写s入")
                --log.info("音频数据已写s入", buff:used())
            else
                print("播放结束break")
                sys.wait(2000)
                break
            end
        end
        print("播放结束2")
    end
    -- 释放解码器资源
    codec.release(decoder)
end)
-- sys.taskInit(function()
--     while 1 do
--         -- 打印内存状态, 调试用
--         sys.wait(1000)
--         log.info("lua", rtos.meminfo())
--         log.info("sys", rtos.meminfo("sys"))
--     end
-- end)

-- 用户代码已结束---------------------------------------------
-- 结尾总是这一句
sys.run()
-- sys.run()之后后面不要加任何语句!!!!!
