import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:photoid/services/modnet_segmenter.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Android startup warmup and repeated segmentation remain usable',
      (tester) async {
    if (!Platform.isAndroid) {
      markTestSkipped('Android native CPU compatibility regression.');
      return;
    }
    final asset = await rootBundle.load('assets/demo/portrait.jpg');
    final photo = img.copyResize(
        img.decodeJpg(asset.buffer
            .asUint8List(asset.offsetInBytes, asset.lengthInBytes))!,
        width: 240);
    await ModnetSegmenter.warmUp().timeout(const Duration(seconds: 60));
    for (var attempt = 0; attempt < 2; attempt++) {
      final mask = await ModnetSegmenter.segment(photo)
          .timeout(const Duration(seconds: 60));
      expect(mask.length, photo.width * photo.height);
      expect(mask.any((value) => value > 128), isTrue,
          reason: 'The portrait must retain foreground.');
      expect(mask.any((value) => value < 20), isTrue,
          reason: 'The background must remain distinguishable.');
    }
  });
}
