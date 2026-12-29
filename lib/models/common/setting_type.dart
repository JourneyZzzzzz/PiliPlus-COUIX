import 'package:PiliPlus/pages/setting/models/dm_settings.dart';
import 'package:PiliPlus/pages/setting/models/dyn_settings.dart';
import 'package:PiliPlus/pages/setting/models/extra_settings.dart';
import 'package:PiliPlus/pages/setting/models/model.dart';
import 'package:PiliPlus/pages/setting/models/play_settings.dart';
import 'package:PiliPlus/pages/setting/models/privacy_settings.dart';
import 'package:PiliPlus/pages/setting/models/recommend_settings.dart';
import 'package:PiliPlus/pages/setting/models/reply_settings.dart';
import 'package:PiliPlus/pages/setting/models/style_settings.dart';
import 'package:PiliPlus/pages/setting/models/video_settings.dart';

enum SettingType {
  styleSetting('外观与布局'),
  playSetting('播放与画质'),
  interactionSetting('弹幕与互动'),
  recommendSetting('推荐与搜索'),
  privacySetting('隐私与网络'),
  webdavSetting('WebDAV 与备份'),
  about('关于'),
  ;

  final String title;
  const SettingType(this.title);

  static const List<SettingType> searchableTypes = [
    SettingType.styleSetting,
    SettingType.playSetting,
    SettingType.interactionSetting,
    SettingType.recommendSetting,
    SettingType.privacySetting,
  ];

  List<SettingsModel> get settings => switch (this) {
    .styleSetting => styleSettings,
    .playSetting => [...playSettings, ...videoSettings],
    .interactionSetting => [
      ...dmSettings,
      ...replySettings,
      ...dynSettings,
      ...interactionExtraSettings,
    ],
    .recommendSetting => [...recommendSettings, ...searchSettings],
    .privacySetting => [...privacySettings, ...extraSettings],
    .webdavSetting || .about => throw UnimplementedError(),
  };
}
