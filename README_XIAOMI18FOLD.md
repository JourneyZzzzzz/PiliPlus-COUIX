# PiliPlus-Fold — 小米 18 Fold 折叠屏深度适配版

基于 `JourneyZzzzzz/PiliPlus-COUIX`（commit `bf2dbd978e66b04bb9cd43fc8fac3f164f904ac4`，对应 `PiliPlus-LiquidGlass-bf2dbd978.apk`），参照 **BILIDUO 1.0.0** 的小米 18 Fold（代号 `lhasa`，Android 17 / HyperOS 4.0）折叠屏适配机制完成源码级移植，**100% 保留 PiliPlus LiquidGlass 原有 UI 与交互风格**。

---

## 包名与共存信息

| 项目 | 值 |
| :--- | :--- |
| 应用包名 (`applicationId`) | `com.piliplus.liquidglass.fold` |
| 桌面显示名称 | `PiliPlus-Fold` |
| DocumentsProvider Authority | `${applicationId}.MTDataFilesProvider`（自动隔离，与原版无冲突） |
| 桌面快捷方式 Action | `com.piliplus.liquidglass.fold.SHORTCUT` |
| 与原版共存 | 可与 `com.piliplus.liquidglass` 同时安装使用 |

---

## 已移植的 BILIDUO 小米 18 Fold 折叠屏适配特性

### 1. Android 原生层（参考 BILIDUO `MainActivity` / `cl0` / `m30`）
- **HyperOS / Android 17 大屏兼容性声明**（`android/app/src/main/AndroidManifest.xml`）：
  - 添加 `android.window.PROPERTY_COMPAT_ALLOW_RESIZEABLE_ACTIVITY_OVERRIDES=false` 与 `android.window.PROPERTY_COMPAT_ALLOW_MIN_ASPECT_RATIO_OVERRIDE=false`，防止系统对展开态强行施加兼容信箱/比例限制。
- **全形态刘海/挖孔沉浸**（`styles.xml` & `Xiaomi18FoldHelper.applyCutoutMode`）：
  - API 30+ 统一使用 `LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS`，消除内屏旋转及挖孔边缘黑边。
- **小米 18 Fold (`lhasa`) 物理双屏精确识别**（`Xiaomi18FoldHelper.kt` & `AndroidHelper.java`）：
  - 直接识别 `Build.DEVICE == "lhasa"` 与物理分辨率（内屏 `2364×1672` vs 外屏 `1712×1168`），兼容其他折叠屏（`shortestSide >= 512dp` 回退）。
  - 修复 `AndroidHelper.maxScreenSize()`，改从当前活跃 `Activity` 的 `WindowManager` 实时读取边界与密度，折叠切换后不再停留在冷启动屏幕尺寸。
- **内外屏动态旋转策略**（`MainActivity.kt`）：
  - 展开至内屏自动解除竖屏锁定，支持自由横竖屏旋转；
  - 折叠至外屏浏览列表时默认锁定竖屏（可在设置中关闭），视频全屏播放仍可自由横屏；
  - 监听 `DisplayManager.DisplayListener` + `onConfigurationChanged`，并在 HyperOS 折叠动画结束后延迟 200ms 二次同步 insets 与屏幕指标。
- **LTPO / ARR 动态刷新率同步**（`Xiaomi18FoldHelper.syncDisplayRefreshRate`）：
  - 折叠切换时按当前物理分辨率重新匹配 `Display.Mode`，避免切换屏幕后刷新率锁死；
  - 开启“折叠屏动态刷新率”后按视频帧率（24/30/60/120Hz）与 Android 15+ ARR API（`setFrameRatePowerSavingsBalanced` / `setFrameRateBoostOnTouchEnabled` / `setRequestedFrameRate`）同步刷新率；关闭时自动释放给 HyperOS 原生 LTPO 调度。

### 2. Flutter 布局与播放体验（保留 PiliPlus 原生 LiquidGlass UI）
- **统一折叠态状态桥接**（`lib/utils/foldable_utils.dart`）：
  - 通过 `MethodChannel("com.example.piliplus/foldable")` 与 `EventChannel("com.example.piliplus/foldable_events")` 实时同步内外屏状态，并修正 `uiScale != 1.0` 时的 `MediaQuery.displayFeatures` 折痕坐标缩放（`lib/main.dart`）。
- **内外屏分屏独立推荐列数**（`lib/utils/grid.dart`、`lib/pages/rcmd/view.dart`）：
  - 默认：外屏 `2` 列、内屏竖屏 `3` 列、内屏横屏 `4` 列（也可设为“自动”沿用原有卡片宽度限制），折叠展开即时生效。
- **视频页内屏双栏 / 影院模式 + 可拖拽分割线**（`lib/pages/video/view.dart`、`video_layout*.dart`、`pl_player/controller.dart`）：
  - 内屏展开时自动启用 PiliPlus 原生双栏布局（可选“并行双栏”或“全屏影院”）；
  - 双栏中央提供极简可拖拽分隔条（按住左右拖调整 `24% ~ 56%` 比例并自动持久化，双击恢复默认比例）。
- **半折悬停观影（Tabletop & Book 模式）**：
  - **横屏半折悬停（Tabletop）**：上半屏固定播放视频（屏蔽重力感应误旋转），折痕带纯黑避让，下半屏完整展示 PiliPlus 原生简介/评论/播放列表；并在悬停栏右侧提供原生 Glasmio 风格 `铺满` / `原比` 一键切换按钮。
  - **竖屏书本半折（Book）**：沿竖直折痕左右分栏避让折痕区域。
  - 全程复用 `videoPlayerKey` 与 `childKey`，开合/半折切换不重载播放器。
- **原生样式设置入口**（`设置 -> 外观设置` / `lib/pages/setting/models/style_settings.dart`）：
  - `折叠屏适配（小米 18 Fold）`
  - `半折悬停观影`
  - `悬停上半屏画面铺满`
  - `内屏横屏打开视频模式`（并行双栏 / 全屏影院）
  - `外屏浏览锁定竖屏`
  - `折叠屏分屏推荐列数`（外屏 / 内屏竖屏 / 内屏横屏独立配置）
  - `折叠屏动态刷新率（LTPO/ARR）`

---

## 构建 APK 指南

### 方式一：GitHub Actions 一键云构建（推荐）
已内置工作流文件 [`.github/workflows/xiaomi18fold-android.yml`](.github/workflows/xiaomi18fold-android.yml)：
1. 将本仓库推送到你的 GitHub 仓库的 `xiaomi18fold`（或 `main`）分支；
2. 打开仓库的 **Actions -> PiliPlus Xiaomi 18 Fold Android**（推送后自动触发，也可点击 **Run workflow** 手动触发）；
3. 等待构建完成后，直接从工作流的 **Artifacts**（或 Releases）下载 `PiliPlus-Fold-arm64-v8a.apk` 安装即可；
4. *(可选)* 如需固定正式签名以便日后覆盖更新，可在仓库 `Settings -> Secrets and variables -> Actions` 中配置：
   - `FOLD_KEYSTORE_B64`（`.jks` 文件的 base64）
   - `FOLD_KEYSTORE_PASS`
   - `FOLD_KEYSTORE_ALIAS`
   - `FOLD_KEYSTORE_KEY_PASS`
   未配置时会自动使用 Gradle 默认签名正常出包。

### 方式二：电脑本地构建（需 Flutter 3.50.4 / JDK 21 / Android SDK 37 / PowerShell）
```bash
pwsh lib/scripts/patch.ps1 android
pwsh lib/scripts/build.ps1 android
flutter build apk --release --split-per-abi --target-platform android-arm64 --no-pub --dart-define-from-file=pili_release.json
```
产物位于 `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`。
