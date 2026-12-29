<h1 align="center">Boring Notch Plus · 刘海黑猫</h1>

<p align="center">让 MacBook 的刘海变成一只会眨眼的黑猫。</p>

<p align="center"><img src="docs/notch.gif" width="540" alt="刘海左边的尾尖轻轻摆动，右边的猫眼慢慢眨动并移开视线"></p>

这是 [sunpb-debug](https://github.com/sunpb-debug) 基于 [TheBoredTeam 的 Boring Notch v2.7.3](https://github.com/TheBoredTeam/boring.notch/tree/v2.7.3) 做的独立二次开发。感谢原作者和社区贡献者提供的刘海窗口、媒体控制、日历、文件暂存和系统提示等功能。Plus 沿用这些功能，在此基础上加入了黑猫动画、计时和消息提醒，也调整了鼠标交互。

## 这次改了什么

**让刘海本身成为黑猫。** 黑色区域就是猫的身体，眼睛和尾尖分居摄像头两侧。闲时它会眨眼、摆尾，鼠标靠近时视线会跟随指针。眨眼时上下眼睑遮住瞳孔，闭合时留下一对金色弧线。启用系统的“减少动态效果”后，黑猫会保持静止。

<p align="center"><img src="docs/blink.png" width="640" alt="眨眼分解图，从睁眼、半闭、闭合到重新睁眼"></p>

**把计时放到屏幕顶端。** 点计时器图标，可以选择 5、15、25 或 45 分钟，也可以用加减键设置时长，或指定下一次提醒时刻。收起后能看到剩余时间，展开后可以暂停、继续、加一分钟或提前结束。到时可以再等 5 分钟。

<p align="center"><img src="docs/timer.png" width="620" alt="倒计时与定点提醒面板"></p>

**看一眼消息来源。** 点铃铛后选择“试一下”，无需授权就能预览提醒。打开消息提醒后，程序坞里支持的应用角标增加时，刘海会短暂显示应用名。

**让鼠标更容易操作。** 悬停约 0.2 秒或单击展开，默认移开 0.65 秒后收起。点图钉可固定面板，点向上箭头收起。右键可直达计时和消息页。点铃铛能调整延迟，关闭悬停展开或黑猫动画。

<p align="center"><img src="docs/messages.png" width="620" alt="消息提醒、刘海黑猫和鼠标设置"></p>

## 从源码运行

目标平台为 Apple 芯片 Mac，项目最低部署版本为 macOS 14。已在 macOS 27.2.1 与 Xcode 27.3 上构建。需要完整的 Xcode、Python 3.9 或更高版本，以及能访问 GitHub 的网络。

```bash
git clone https://github.com/sunpb-debug/Boring-Notch-Plus.git
cd Boring-Notch-Plus
bash build.sh
open ".build/Build/Products/Release/Boring Notch Plus.app"
```

构建脚本先测试计时和角标变化逻辑，再按 [上游版本锁定记录](Upstream-Package.resolved) 下载依赖并[校验文件](scripts/checksums.json)。首次下载后，依赖保存在本地 Vendor 目录。应用使用本地临时签名，未做 Apple 公证。此构建关闭应用的 Hardened Runtime，主程序保留 App Sandbox。

可将构建出的应用拖入“应用程序”。Plus 采用独立的应用标识和偏好设置，停用原版自动更新。请避免同时启动两个版本。如果原版装在 /Applications/boringNotch.app，可从菜单栏猫头图标选择“切回原版 Boring Notch”。

## 权限与限制

- **消息提醒默认关闭。** 可按需为辅助进程授予 macOS 辅助功能权限。此功能约每 3 秒检查一次程序坞中微信、QQ、信息、邮件、飞书等应用的角标，首次只记录基准。它不读取聊天正文，不保存消息历史，锁屏时暂停检查。
- **角标不等于每一条通知。** 无角标、角标不变、显示为圆点或程序坞应用名称未匹配时，提醒可能遗漏。已用模拟数据测试增量判断，尚未对各聊天应用逐一实测。
- **一次只运行一个计时。** 退出应用或电脑睡眠时不会主动唤醒电脑。重新打开应用或唤醒电脑后会检查截止时间。

## 来源与许可

本项目沿用 [GPL-3.0](LICENSE)，保留[原项目说明](README-Upstream.md)和[第三方许可声明](THIRD_PARTY_LICENSES)。上游基线为 [16b0f11](https://github.com/TheBoredTeam/boring.notch/commit/16b0f11f51c79d42e27c10d77fd9e53c11410fdb)。本次修改于 2026 年 12 月 29 日完成。主要改动可查看 [IslandPlus.swift](boringNotch/IslandPlus.swift)、[ContentView.swift](boringNotch/ContentView.swift) 和 [XPC 辅助进程](BoringNotchXPCHelper/BoringNotchXPCHelper.swift)。
