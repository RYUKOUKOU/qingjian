# Windows 离线版联网审查

范围：安装包内后台、设置程序和两种位数 TSF DLL。构建脚本允许联网。

## 调用链与控制

- 设置 → 词库：只显示固定发布页 URL，复制按钮 → 本地剪贴板。无浏览器启动、索引刷新或下载动作。
- 设置旧消息 → 测试云服务 / 下载 / 检查更新 / 外部网页：Windows 消息入口拒绝处理。
- 下载队列 / 在线清单 → fetch：Windows 编译独立的拒绝实现，不编译 fetch.rs 和 http.rs。
- 更新检查 → index::fetch：Windows 编译独立的拒绝实现，不编译 HTTP 索引下载。
- 云联想 / 在线释义：Windows 不编译预测 crate 的客户端、工作线程、云联想、释义补全和连接测试模块，只保留旧配置与本地用量文件类型。设置的旧连接测试动作使用独立的拒绝实现。
- Server 装配与配置重载：不挂载云联想和在线释义，不启动更新器。
- 外部打开：Windows 仅允许绝对盘符路径，拒绝 HTTP URL 和 UNC 地址。盘符若被用户映射为网络驱动器仍由操作系统处理，未在本次审查中限制。
- 剪贴板同步进程与旧设置程序：不随安装包分发。TSF 使用本机命名管道。
- 本地 CPU 推理保持原样；ONNX Runtime 使用本地动态库加载，未启用模型下载功能。

## 验证与限制

CI 包含下载入口无回环 TCP 连接测试、云测试任务 / 更新入口拒绝测试、设置网络动作拒绝测试、本地核心功能测试，以及原有配置重载和安装回归。构建产物附 runtime-dependencies.txt，记录 Windows normal 依赖树。

HTTP 相关依赖已经限定到 `cfg(not(windows))`：reqwest、async-openai、Tokio 以及对应 TLS 依赖不属于 Windows 运行目标。后台不再直接依赖 qingjian-predict 和 qingjian-update；设置和平台层仍使用这些 crate 的本地配置、统计和状态类型，不包含网络客户端。

构建在下载产品数据之前和打包之后各运行 `tools/release/check-offline-deps.py`，分别检查 x64 三个发行目标和 x86 TSF 的 normal 依赖树；出现 HTTP/TLS/WebSocket 库或云语音、剪贴板同步依赖时立即失败。检查使用 `--locked`，不通过删除锁文件或默认关闭开关绕过。

源码 workspace 和 Cargo.lock 仍保留其他平台与构建工具需要的网络包；它们不等于 Windows 发行目标的运行依赖。构建联网继续允许。

本次没有完成用户 Windows 桌面上的长时间 TCP/UDP 抓包，测试通过不等于所有使用场景均已实测零连接。系统自己的剪贴板同步、映射驱动器、用户手动打开浏览器不属于应用内 HTTP 调用。
