import 'dart:io' show File, HttpClient, Platform;
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:PiliPlus/utils/device_utils.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart' show consolidateHttpClientResponseBytes;
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

abstract final class ShareUtils {
  static bool? _isIpad;
  static Future<bool> get isIpad async {
    if (!Platform.isIOS) return false;
    return _isIpad ??= (await DeviceInfoPlugin().iosInfo).model
        .toLowerCase()
        .contains('ipad');
  }

  static Future<Rect?> get sharePositionOrigin async {
    if (await isIpad) {
      final screenSize = DeviceUtils.size;
      return Rect.fromLTRB(0, 0, screenSize.width, screenSize.height / 2);
    }
    return null;
  }

  static Future<void> shareText(String text) async {
    if (PlatformUtils.isDesktop) {
      Utils.copyText(text);
      return;
    }
    try {
      await SharePlus.instance.share(
        ShareParams(text: text, sharePositionOrigin: await sharePositionOrigin),
      );
    } catch (e) {
      SmartDialog.showToast(e.toString());
    }
  }

  /// Renders a crisp HD Bilibili-style WeChat video card PNG (title, UP name,
  /// view count, rounded cover with play icon overlay, brand footer) and
  /// opens the share sheet together with the video link.
  static Future<void> shareVideoCard({
    required String title,
    required String upName,
    required String viewText,
    required String videoUrl,
    String? coverUrl,
  }) async {
    if (PlatformUtils.isDesktop) {
      Utils.copyText('$title\nUP主：$upName\n$videoUrl');
      return;
    }

    SmartDialog.showLoading(msg: '正在生成视频卡片...');
    ui.Image? coverImage;
    ui.Image? cardImage;
    try {
      if (coverUrl != null && coverUrl.isNotEmpty) {
        coverImage = await _fetchUiImage(coverUrl);
      }

      cardImage = await _renderVideoCard(
        title: title,
        upName: upName,
        viewText: viewText,
        cover: coverImage,
      );
      final ByteData? byteData = await cardImage.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (byteData == null) {
        throw StateError('视频卡片编码失败');
      }

      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/pili_share_card_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(byteData.buffer.asUint8List(), flush: true);
      await Utils.copyText(videoUrl, needToast: false);
      SmartDialog.dismiss();

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text: '$title\nUP主：$upName\n$videoUrl',
          sharePositionOrigin: await sharePositionOrigin,
        ),
      );
    } catch (e) {
      SmartDialog.dismiss();
      SmartDialog.showToast('生成卡片失败，已切换链接分享');
      await shareText('$title UP主: $upName - $videoUrl');
    } finally {
      coverImage?.dispose();
      cardImage?.dispose();
    }
  }

  static Future<ui.Image?> _fetchUiImage(String rawUrl) async {
    final String url = rawUrl.startsWith('//')
        ? 'https:$rawUrl'
        : rawUrl.replaceFirst('http://', 'https://');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set('Referer', 'https://www.bilibili.com');
      final res = await req.close().timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;
      final bytes = await consolidateHttpClientResponseBytes(res);
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 320,
      );
      final frame = await codec.getNextFrame();
      codec.dispose();
      return frame.image;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static Future<ui.Image> _renderVideoCard({
    required String title,
    required String upName,
    required String viewText,
    ui.Image? cover,
  }) async {
    const double cardW = 900.0;
    const double pad = 42.0;
    const double titleTop = 38.0;
    const double thumbSize = 168.0;
    const double footerH = 74.0;

    // Layout title first so 1-line and 2-line cards size cleanly without overlap.
    final titleBuilder = ui.ParagraphBuilder(
      ui.ParagraphStyle(
        textDirection: TextDirection.ltr,
        maxLines: 2,
        ellipsis: '...',
        fontSize: 40.0,
        height: 1.32,
        fontWeight: FontWeight.w600,
      ),
    )
      ..pushStyle(ui.TextStyle(color: const Color(0xFF18191C)))
      ..addText(title);
    final titlePara = titleBuilder.build()
      ..layout(const ui.ParagraphConstraints(width: cardW - pad * 2));

    final double bodyTop = titleTop + titlePara.height + 22.0;
    final double footerTop = bodyTop + thumbSize + 24.0;
    final double cardH = (footerTop + footerH).ceilToDouble();

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, cardW, cardH));

    // Clean card background + crisp 1px outer hairline border.
    final cardRect = Rect.fromLTWH(0, 0, cardW, cardH);
    final cardRRect = RRect.fromRectAndRadius(
      cardRect,
      const Radius.circular(28.0),
    );
    canvas
      ..drawRRect(cardRRect, Paint()..color = Colors.white)
      ..drawRRect(
        RRect.fromRectAndRadius(
          cardRect.deflate(1.0),
          const Radius.circular(27.0),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..color = const Color(0x14000000),
      );

    canvas.drawParagraph(titlePara, const Offset(pad, titleTop));

    final double metaMaxW = cardW - pad * 2 - thumbSize - 28.0;

    // Metadata: UP name + play count.
    final metaBuilder = ui.ParagraphBuilder(
      ui.ParagraphStyle(
        textDirection: TextDirection.ltr,
        maxLines: 3,
        ellipsis: '...',
        fontSize: 31.0,
        height: 1.48,
        fontWeight: FontWeight.w400,
      ),
    )
      ..pushStyle(ui.TextStyle(color: const Color(0xFF757A84)))
      ..addText('UP主：$upName\n播放：$viewText');
    final metaPara = metaBuilder.build()
      ..layout(ui.ParagraphConstraints(width: metaMaxW));
    canvas.drawParagraph(metaPara, Offset(pad, bodyTop + 6.0));

    // Rounded square cover thumbnail + centered translucent play icon.
    const double thumbLeft = cardW - pad - thumbSize;
    final double thumbTop = bodyTop;
    final thumbRect = Rect.fromLTWH(thumbLeft, thumbTop, thumbSize, thumbSize);
    final thumbRRect = RRect.fromRectAndRadius(
      thumbRect,
      const Radius.circular(18.0),
    );

    canvas.save();
    canvas.clipRRect(thumbRRect);
    if (cover != null) {
      final double srcW = cover.width.toDouble();
      final double srcH = cover.height.toDouble();
      final double side = math.min(srcW, srcH);
      final srcRect = Rect.fromCenter(
        center: Offset(srcW * 0.5, srcH * 0.5),
        width: side,
        height: side,
      );
      canvas.drawImageRect(
        cover,
        srcRect,
        thumbRect,
        Paint()..filterQuality = FilterQuality.high,
      );
    } else {
      canvas.drawRect(thumbRect, Paint()..color = const Color(0xFFE5E7EE));
    }
    // Subtle dark scrim for play button legibility.
    canvas.drawRect(thumbRect, Paint()..color = const Color(0x28000000));
    canvas.restore();

    // Centered circular white play ring + triangle.
    final Offset playCenter = thumbRect.center;
    canvas
      ..drawCircle(
        playCenter,
        42.0,
        Paint()..color = const Color(0x4D000000),
      )
      ..drawCircle(
        playCenter,
        42.0,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..color = const Color(0xEBFFFFFF),
      );
    final Path tri = Path()
      ..moveTo(playCenter.dx - 11.0, playCenter.dy - 17.0)
      ..lineTo(playCenter.dx + 19.0, playCenter.dy)
      ..lineTo(playCenter.dx - 11.0, playCenter.dy + 17.0)
      ..close();
    canvas.drawPath(tri, Paint()..color = Colors.white);

    // Bottom hairline divider + Bilibili brand badge & label.
    canvas.drawLine(
      Offset(pad, footerTop),
      Offset(cardW - pad, footerTop),
      Paint()
        ..color = const Color(0x18000000)
        ..strokeWidth = 1.5,
    );

    const double badgeSize = 36.0;
    final double badgeTop = footerTop + (footerH - badgeSize) * 0.5;
    final badgeRect = Rect.fromLTWH(pad, badgeTop, badgeSize, badgeSize);
    canvas.drawRRect(
      RRect.fromRectAndRadius(badgeRect, const Radius.circular(9.0)),
      Paint()..color = const Color(0xFFFB7299),
    );
    final bMark = ui.ParagraphBuilder(
      ui.ParagraphStyle(
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
        fontSize: 21.0,
        fontWeight: FontWeight.w800,
      ),
    )
      ..pushStyle(ui.TextStyle(color: Colors.white))
      ..addText('B');
    final bPara = bMark.build()
      ..layout(const ui.ParagraphConstraints(width: badgeSize));
    canvas.drawParagraph(
      bPara,
      Offset(pad, badgeTop + (badgeSize - bPara.height) * 0.5),
    );

    final brandBuilder = ui.ParagraphBuilder(
      ui.ParagraphStyle(
        textDirection: TextDirection.ltr,
        fontSize: 27.0,
        fontWeight: FontWeight.w500,
      ),
    )
      ..pushStyle(ui.TextStyle(color: const Color(0xFF8C919B)))
      ..addText('哔哩哔哩');
    final brandPara = brandBuilder.build()
      ..layout(const ui.ParagraphConstraints(width: 240.0));
    canvas.drawParagraph(
      brandPara,
      Offset(pad + badgeSize + 14.0, badgeTop + (badgeSize - brandPara.height) * 0.5),
    );

    final picture = recorder.endRecording();
    final image = await picture.toImage(cardW.toInt(), cardH.toInt());
    picture.dispose();
    return image;
  }
}
