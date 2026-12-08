larp-gpu-pack (v1.2.6-rc.1, 2026-12-08, commit b9cb396, Full LTO + PGO)
=======================================================================

直接解压覆盖到现有 `larp\` 根目录即可使用。
完全隔离，不会修改原版 `bin\larp.exe`、`series-x.cmd` 和 `cache\`，且完全兼容现有 `cache-gpu-pack\`（零着色器重建）。

包含内容
--------
- `bin\larp-gpu-pack.exe`   : Full LTO + PGO 编译的优化版可执行文件
                              (SHA256: 465653735553045BE2C909C52D7420B715F4A0783C5B69ED9774FBFF0135C370)
- `bin\launch-gpu-pack.ps1` : 隔离启动脚本（使用 `cache-gpu-pack\` 与 `logs\play-gpu-pack.log`）
- `bin\xess\libxess_fg.dll` : Intel XeSS SDK 3.0.2 Frame Generation 运行库
- `bin\xess\libxell.dll`    : Intel XeLL 运行库
- `series-x-gpu-pack.cmd`   : 一键启动入口

本次新增（合并上游 v1.2.6-rc.1）
--------------------------------
- 队列挂起的 fence wait/signal 正确持有 fence 引用（#3033）
- 视图堆中出现采样器记录时返回 null view，避免异常崩溃（#3196）
- 音频空间初始化 COM 失败自动诊断并回退到可用设备（#3179）
- RT 压缩索引缓冲长度全量扫描修复（#2282）、空元素 buffer view 静默处理（#2493）、
  DRED 48 位页错误符号扩展修复（#2484）、飞行按键/IJKL 输入隔离修复（#3212）等

核心优化项（保留）
------------------
1. 10-PR 着色器编译器 + NVIDIA Wave32 优化包（SM 6.2 Native FP16、DXIL LICM/屏障消除、
   向量化加载、有限乘法、Wave32 屏障/Mesh LocalSize=32 折叠等，默认全开）。
2. CPU + GPU 管线优化：64 路分片录制、copy-before-texture 重叠、RT BLAS 显存 slab +
   屏障合并、提交合并、AVX2 热点优化。
3. 独立异步 COMPUTE 队列 GPU heap scatter（移植上游 PR #2456 commit `1072769`）：
   - 默认开启：<=4 KiB 小拷贝走独立异步 COMPUTE `scatter_queue`，>4 KiB 大拷贝走硬件 COPY DMA；
     消除旧版 GRAPHICS<->COPY 往返等待，约降低 2 ms CPU `prep` 耗时。
   - 如需关闭并回退纯 COPY DMA，可传 `-NoScatter`（设置 `LARP_HEAP_SCATTER=0`）。
4. 集成 Intel XeSS 2x 帧生成（XeFG 3.0.2，支持原生 Windows 下的 NVIDIA/AMD/Intel 显卡，
   已修复 `UI_MODE_AUTO` 兼容性）。

首次使用必做（NVIDIA 显卡）
---------------------------
以【管理员身份】在 `larp\` 目录运行一次以下命令，把 `larp-gpu-pack.exe` 加入 NVIDIA 驱动
的 2048 MiB 着色器堆配置（否则驱动默认 512 MiB，编译新管线时可能出现 0x887A0005 崩溃）：

    .\bin\larp-gpu-pack.exe nv-profile --mb 2048

启动与选项
----------
- 正常启动（默认开启异步 COMPUTE heap scatter）：双击 `series-x-gpu-pack.cmd`
- 关闭 heap scatter（纯 COPY DMA）：`series-x-gpu-pack.cmd -NoScatter`
- 开启 GPU 耗时分解计时：`series-x-gpu-pack.cmd -CardTimes`
- 开启 XeSS 帧生成：在 `data\7952987A\settings.ini` 或游戏内菜单将帧生成器设为 `xefg`
  （如需更高基础帧率，可将 `upscaler_mode` 从 `native` 调整为 `quality`）。

说明
----
- 本二进制使用 `-C target-cpu=native`（Intel 12 代 Alder Lake / AVX2+FMA+BMI2+GFNI+VAES）
  与 PGO 编译。在不支持这些指令集的旧款 CPU 上运行可能会报非法指令错误。