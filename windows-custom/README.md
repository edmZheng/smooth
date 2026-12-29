# 在另一台 Windows 11 x64 电脑安装

1. [下载定制版源码及预编译程序](https://github.com/edmZheng/smooth/archive/refs/heads/custom.zip) 并全部解压，或运行 `git clone --branch custom --single-branch https://github.com/edmZheng/smooth.git`。
2. 退出已有的 Smooth，双击仓库根目录的 **Install.cmd**。请以普通用户运行。预编译程序未签名。安装脚本校验文件完整性，使用系统自带的 .NET Framework 编译桌面工具，无需 Rust。已有同名 HDR 工具或其他定制安装时会停止，避免覆盖。
3. 在开始菜单打开 **Smooth 定制版（试用）**，保留系统任务栏。退出后可打开 **Smooth 定制版** 使用完整模式。安装器不会自动启动或设置开机启动。原有 Smooth 设置与此版本共用，已有配置可在任务栏设置中启用电量组件。
4. 如需退出或恢复系统任务栏，在命令提示符中运行 `"%LOCALAPPDATA%\Programs\SmoothCustom\smooth.exe" --quit`，必要时使用 `--restore`。

## 包含的功能

- 快捷设置中的 HDR 替换辅助功能。桌面只放一个独立的「一键切换HDR（开）」或「一键切换HDR（关）」EXE。安装时读取状态，此后通过工具切换才更新名称、图标与提示。请保留桌面 EXE，快捷设置会调用它。设备和系统需支持 HDR，多屏时会切换每个支持的活动显示器。电池供电时系统可能限制切换。
- 独立电量组件支持拖动。接电时显示闪电圆环，使用电池时显示横向液体胶囊，无常驻百分比，颜色连续变化。含内边距、低振幅波浪、节能限帧和从组件位置展开的电源面板。
- 0.6.0 的悬停闪烁修复保留任务栏毛玻璃，提示和预览使用主题纯色背景。官方后续版本采用了其他实现。

## 更新与构建

`main` 跟随官方。此分支保留 0.6.0 定制版，独立维护。拉取此分支后再次执行安装脚本可重装同版本主程序。已有桌面 EXE 会保留。安装位置为当前用户的 `%LOCALAPPDATA%\Programs\SmoothCustom`，启动器与补丁工具位于 `%LOCALAPPDATA%\Smooth` 下的 HDR、HDRUpdater 子目录。

应用内“更新并保留 HDR”需要 Git、Rust 稳定版 MSVC 工具链、Visual Studio C++ 构建工具和 Windows SDK。更新器下载官方稳定版标签源码，检查并应用 Smooth-HDR.patch，再构建和验证候选程序。版本间可能有冲突，若补丁不兼容会停止并保留旧版。启动检查失败时尝试回滚。日志位于 `%LOCALAPPDATA%\Smooth\HDRUpdater\update.log`。直接覆盖官方 EXE 会丢失定制。

仓库中的 Rust 源码已经包含补丁。自行构建请在根目录运行 `cargo build --locked --profile fast -p smooth-shell --bin smooth`，生成 target/fast/smooth.exe。补丁仅供对官方原版源码应用，基线是 f8599a83c7216d11eca02cb884f4af203839281f。预编译版使用 Rust 1.94.0 x86_64-pc-windows-gnu。安装器的 `-CheckOnly` 参数将安装文件和快捷方式放到临时目录。许可证见仓库根目录 LICENSE。
