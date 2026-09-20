# HomeworkTimer for ESP32-S3-Touch-LCD-3.49B

面向儿童家庭作业管理的独立 ESP-IDF/LVGL 工程，适配微雪
`ESP32-S3-Touch-LCD-3.49B`（172 × 640，横屏逻辑分辨率 640 × 172）。

## 界面预览

预览图按照当前 LVGL 代码中的 640 × 172 坐标、色彩和卡片尺寸生成，并直接使用
固件内置图标。时间、学习统计、天气及 Wi-Fi 名称为展示布局使用的示例数据。

| 主页 | 周报 |
| --- | --- |
| ![主页](docs/screenshots/home.png) | ![周报](docs/screenshots/report.png) |
| 课程表 | 闹钟 |
| ![课程表](docs/screenshots/schedule.png) | ![闹钟](docs/screenshots/alarm.png) |
| Wi-Fi | 设置 |
| ![Wi-Fi](docs/screenshots/wifi.png) | ![设置](docs/screenshots/settings.png) |
| 三日天气 |  |
| ![三日天气](docs/screenshots/weather.png) |  |

## 真机实拍

以下照片为当前固件在微雪 `ESP32-S3-Touch-LCD-3.49B` 开发板上的实际运行效果。

| 主页与科目入口 | 单科计时 |
| --- | --- |
| ![真机主页](docs/hardware/home-screen.jpg) | ![真机单科计时](docs/hardware/subject-timer.jpg) |
| 三日天气 | 课程表 |
| ![真机三日天气](docs/hardware/weather-screen.jpg) | ![真机课程表](docs/hardware/schedule-screen.jpg) |
| 睡眠锁屏 |  |
| ![真机睡眠锁屏](docs/hardware/lock-screen.jpg) |  |

## 功能

- 语文、数学、英语分别开始、暂停、继续和完成计时
- 休息时间独立记录
- NVS 保存各科学习时间、休息时间和完成次数
- 每天记录三科完成状态，跨日自动更新
- 每周一自动换周，并保留上一周数据快照
- 周报显示各科累计、专注总时间及休息时间
- 使用板载 PCF85063 RTC；RTC 无有效时间时以固件编译时间初始化
- 深色星空、彩色渐变卡片风格，适配 640 × 172 长条触摸屏
- 周一至周五课程表，可切换日期查看 7 节课
- 屏幕内扫描 2.4 GHz Wi-Fi、选择网络并通过虚拟键盘输入密码
- 可设置学习闹钟、启用/关闭及切换“工作日/每天”重复模式
- 到点显示全屏提醒并通过板载 ES8311 和扬声器响铃，支持稍后 5 分钟
- Wi-Fi、闹钟和学习记录均保存到 Flash，重新上电后可继续使用
- 首页卡片可横向滑动，天气入口可查看青岛未来三天的天气与温度区间
- 内置仅包含界面文字的精简中文字库

已完成的计时段会立即写入 NVS。正在进行但尚未点击“完成”的计时段，断电后不会保留。

## 工程结构

```text
main/
├── app_main.c          启动入口
├── alarm_audio.*       ES8311、I2S 及闹钟提示音
├── alarm_store.*       闹钟设置的 NVS 持久化
├── board_display.*     QSPI 屏幕、触摸、背光及 LVGL 任务
├── rtc_pcf85063.*      RTC 驱动
├── study_store.*       周期计算及 NVS 数据持久化
├── study_ui.*          全部 LVGL 页面与交互
├── ui_font_16.c        精简中文字库
├── weather_manager.*   和风天气异步请求、缓存与状态管理
├── wifi_manager.*      Wi-Fi 扫描、连接与状态管理
└── board_config.h      引脚和显示参数
```

LVGL、AXS15231B 面板驱动和 `esp_codec_dev` 音频驱动由 ESP-IDF Component Manager
下载，未把第三方源码复制进仓库。

## 课程表

课程表已直接写入当前有效课表。其中周三第 2 节为语文，周五第 6 节为数学，
这是正式课表内容，界面不会显示临时变更标记。后续如需改课，可编辑
`main/study_ui.c` 中的 `s_schedule`。

## 天气配置

复制 `main/weather_private.example.h` 为 `main/weather_private.h`，然后填写和风天气
控制台中的专属 API Host、API Key，以及需要查询地点的经纬度。私有配置已加入
`.gitignore`，不会随仓库提交。天气在联网后自动获取，每 30 分钟刷新；失败后每
5 分钟重试。点击首页天气卡片可进入独立的三日预报页面。

固件使用和风天气 Daily Forecast v1 接口，展示三天的白天天气、最低/最高温度，
并在天气页面保留 `QWeather` 数据归因。

## Wi-Fi 与闹钟说明

- 目前支持 2.4 GHz Wi-Fi；网络名称和密码由 ESP-IDF Wi-Fi 驱动保存在 NVS。
- 配网页面会扫描附近网络，开放网络可直接连接，加密网络会弹出屏幕键盘。
- Wi-Fi 连通后会进行 SNTP 自动校时，并为三日天气预报提供网络连接。
- 闹钟使用板载 RTC 判断时间；请先确认设备时间正确。
- 闹钟设置会立即保存，默认时间为工作日 07:00，初始状态为关闭。
- 响铃时可直接关闭，或选择“稍后 5 分钟”。

## 环境

- ESP-IDF 5.4 或更新版本
- 已在 ESP-IDF 6.0.2 下进行构建验证
- 目标芯片：ESP32-S3
- Flash：16 MB
- PSRAM：8 MB OPI

## 构建

在 ESP-IDF 命令行中进入工程目录：

```powershell
idf.py set-target esp32s3
idf.py build
idf.py -p COM15 flash monitor
```

请将 `COM15` 改为设备实际串口。工程首次构建会通过组件管理器下载 LVGL 9.3.0、
`esp_lcd_axs15231b` 2.1.0 和兼容的 `esp_codec_dev` 1.x。

### 一键编译与分发

Windows 用户安装 ESP-IDF 5.4 或更新版本后，可以直接双击根目录下的
`build-release.cmd`，也可以在 PowerShell 中执行：

```powershell
.\tools\build-release.ps1
```

脚本会自动编译工程，在 `dist` 目录生成 ZIP 分发包，并生成一个可从 `0x0`
地址直接烧录的完整固件：

```text
dist/HomeworkTimer-版本/HomeworkTimer-版本-full.bin
```

如需在编译完成后直接烧录到设备：

```powershell
.\tools\build-release.ps1 -Flash -Port COM16
```

如果存在 `main/weather_private.h`，生成的固件会包含其中的和风天气凭据。此类固件
只适合私下分享，不应作为公开 Release 上传；公开构建前应移除私有天气配置。

### 不安装开发环境，使用浏览器烧录

不需要为本项目单独安装 VS Code 或 Arduino IDE。让使用者下载上述
`HomeworkTimer-版本-full.bin`，然后使用 Chrome 或 Edge 打开乐鑫官方
[ESP Launchpad](https://espressif.github.io/esp-launchpad/)：

1. 用 USB 连接设备并点击页面顶部的 **Connect**。
2. 在自定义固件区域选择 `HomeworkTimer-版本-full.bin`。
3. 将烧录地址设为 `0x0`，然后点击 **Program**。
4. 烧录完成后重启设备；如果连接失败，可按住 BOOT、短按 RESET 后重试。

ESP Launchpad 使用浏览器的 Web Serial 接口，因此应通过 HTTPS 页面在桌面版
Chrome 或 Edge 中使用。完整 BIN 已包含 bootloader、分区表和应用程序，使用者
不需要分别填写三个烧录地址。

本项目是 ESP-IDF/CMake 工程，不能作为 Arduino `.ino` 工程直接在 Arduino IDE
中编译；若只是安装和使用固件，浏览器烧录完整 BIN 比移植到 Arduino 更简单。

## 后续扩展建议

- 把课程表改为可在屏幕或局域网页面编辑
- 定时把统计数据导出为 JSON 或通过局域网页面查看

## 来源与许可证

硬件引脚、面板初始化方式和触摸读取协议参考微雪官方
[ESP32-S3-Touch-LCD-3.49](https://github.com/waveshareteam/ESP32-S3-Touch-LCD-3.49)
示例。应用代码以 MIT License 发布；通过组件管理器取得的第三方组件遵循各自许可证。
