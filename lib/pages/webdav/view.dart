import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/common/widgets/view_insets_safe_area.dart';
import 'package:PiliPlus/common/widgets/view_sliver_safe_area.dart';
import 'package:PiliPlus/glasmio/glasmio.dart';
import 'package:PiliPlus/pages/webdav/webdav.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:material_ui/material_ui.dart';

class WebDavSettingPage extends StatefulWidget {
  const WebDavSettingPage({
    super.key,
    this.showAppBar = true,
  });

  final bool showAppBar;

  @override
  State<WebDavSettingPage> createState() => _WebDavSettingPageState();
}

class _WebDavSettingPageState extends State<WebDavSettingPage> {
  final _uriCtr = TextEditingController(text: Pref.webdavUri);
  final _usernameCtr = TextEditingController(text: Pref.webdavUsername);
  final _passwordCtr = TextEditingController(text: Pref.webdavPassword);
  final _directoryCtr = TextEditingController(text: Pref.webdavDirectory);
  bool _obscureText = true;

  @override
  void dispose() {
    _uriCtr.dispose();
    _usernameCtr.dispose();
    _passwordCtr.dispose();
    _directoryCtr.dispose();
    super.dispose();
  }

  Future<void> _onSave() async {
    await GStorage.setting.putAll({
      SettingBoxKey.webdavUri: _uriCtr.text,
      SettingBoxKey.webdavUsername: _usernameCtr.text,
      SettingBoxKey.webdavPassword: _passwordCtr.text,
      SettingBoxKey.webdavDirectory: _directoryCtr.text,
    });
    if (_uriCtr.text.isEmpty) {
      return;
    }
    try {
      final res = await WebDav().init();
      if (res.first) {
        SmartDialog.showToast('配置成功');
      } else {
        SmartDialog.showToast('配置失败: ${res.second}');
      }
    } catch (e) {
      SmartDialog.showToast('配置失败: ${e.toString()}');
      return;
    }
  }

  Widget _buildFieldRow({
    required GlasmioColors glasmio,
    required String label,
    required TextEditingController controller,
    bool obscureText = false,
    Iterable<String>? autofillHints,
    Widget? suffix,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
      child: Row(
        children: [
          SizedBox(
            width: 58.0,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 15.0,
                fontWeight: FontWeight.w500,
                color: glasmio.content,
              ),
            ),
          ),
          Expanded(
            child: TextField(
              controller: controller,
              obscureText: obscureText,
              autofillHints: autofillHints,
              style: TextStyle(fontSize: 15.0, color: glasmio.content),
              decoration: InputDecoration(
                hintText: '输入$label',
                hintStyle: TextStyle(color: glasmio.tertiaryContent),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 12.0),
                suffixIcon: suffix,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final glasmio = GlasmioColors.of(context);
    final showAppBar = widget.showAppBar;
    final double topInset = MediaQuery.paddingOf(context).top;
    const double headerHeight = 56.0;
    final double totalHeaderHeight = topInset + headerHeight;

    final Widget scrollContent = ViewInsetsSafeArea(
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: SizedBox(height: totalHeaderHeight + 8.0)),
          ViewSliverSafeArea.bottom(
            left: showAppBar,
            right: showAppBar,
            sliver: SliverList.list(
              children: [
                const GlasmioSectionTitle('服务器配置'),
                GlasmioGroupedCard(
                  dividerIndent: 74.0,
                  children: [
                    _buildFieldRow(
                      glasmio: glasmio,
                      label: '地址',
                      controller: _uriCtr,
                    ),
                    _buildFieldRow(
                      glasmio: glasmio,
                      label: '用户',
                      controller: _usernameCtr,
                    ),
                    _buildFieldRow(
                      glasmio: glasmio,
                      label: '密码',
                      controller: _passwordCtr,
                      obscureText: _obscureText,
                      autofillHints: const [AutofillHints.password],
                      suffix: IconButton(
                        onPressed: () =>
                            setState(() => _obscureText = !_obscureText),
                        icon: Icon(
                          _obscureText
                              ? Icons.visibility_rounded
                              : Icons.visibility_off_rounded,
                          size: 20,
                          color: glasmio.secondaryContent,
                        ),
                      ),
                    ),
                    _buildFieldRow(
                      glasmio: glasmio,
                      label: '路径',
                      controller: _directoryCtr,
                    ),
                  ],
                ),
                const GlasmioSectionTitle('同步操作'),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 6.0,
                  ),
                  child: Column(
                    spacing: 10.0,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Material(
                        color: glasmio.accent,
                        shape: GlasmioShapes.continuous(18.0),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: _onSave,
                          child: const SizedBox(
                            height: 48.0,
                            child: Center(
                              child: Text(
                                '保存并测试连接',
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Row(
                        spacing: 12.0,
                        children: [
                          Expanded(
                            child: Material(
                              color: glasmio.elevatedBackground,
                              shape: RoundedSuperellipseBorder(
                                borderRadius: const BorderRadius.all(
                                  Radius.circular(18.0),
                                ),
                                side: BorderSide(
                                  color: glasmio.separator.withValues(
                                    alpha: 0.45,
                                  ),
                                  width: 0.5,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: WebDav().backup,
                                child: SizedBox(
                                  height: 46.0,
                                  child: Center(
                                    child: Text(
                                      '备份设置',
                                      style: TextStyle(
                                        fontSize: 15.0,
                                        fontWeight: FontWeight.w600,
                                        color: glasmio.accent,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Material(
                              color: glasmio.elevatedBackground,
                              shape: RoundedSuperellipseBorder(
                                borderRadius: const BorderRadius.all(
                                  Radius.circular(18.0),
                                ),
                                side: BorderSide(
                                  color: glasmio.separator.withValues(
                                    alpha: 0.45,
                                  ),
                                  width: 0.5,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: WebDav().restore,
                                child: SizedBox(
                                  height: 46.0,
                                  child: Center(
                                    child: Text(
                                      '恢复设置',
                                      style: TextStyle(
                                        fontSize: 15.0,
                                        fontWeight: FontWeight.w600,
                                        color: glasmio.content,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24.0),
              ],
            ),
          ),
        ],
      ),
    );

    if (!showAppBar) {
      return ColoredBox(
        color: glasmio.groupedBackground,
        child: scrollContent,
      );
    }

    return SimpleScaffold(
      backgroundColor: glasmio.groupedBackground,
      body: GlasmioBackdropHost(
        sampledContent: GlasmioProgressiveTopBlur(
          blurHeight: totalHeaderHeight + 28.0,
          child: scrollContent,
        ),
        overlayContent: Positioned(
          top: topInset + 6.0,
          left: 16.0,
          right: 16.0,
          child: SizedBox(
            height: GlasmioSpacing.headerButtonSize,
            child: Row(
              spacing: 10.0,
              children: [
                GlasmioGlassButton.icon(
                  size: GlasmioSpacing.headerButtonSize,
                  semanticLabel: '返回',
                  onTap: () => Navigator.of(context).maybePop(),
                  child: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 18,
                    color: glasmio.content,
                  ),
                ),
                Expanded(
                  child: Text(
                    'WebDAV 设置',
                    style: TextStyle(
                      fontSize: 22.0,
                      fontWeight: FontWeight.w700,
                      color: glasmio.content,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
