import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:photoid/l10n/app_localizations_en.dart';
import 'package:photoid/l10n/app_localizations_zh.dart';
import 'package:photoid/services/update_service.dart';

void main() {
  test('localized names and offline disclosures match the release', () {
    for (final entry in {
      'PortraitSet': AppLocalizationsEn(),
      '人像集': AppLocalizationsZh(),
    }.entries) {
      expect(entry.value.appTitle, entry.key);
      for (final name in [entry.key, 'ML Kit', 'ghfast.top', 'ModelScope']) {
        expect(entry.value.privacyPolicyBody, contains(name));
      }
    }
  });

  test('an APK server ignoring Range does not require a full probe download',
      () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final url = 'http://127.0.0.1:${server.port}/app-release.apk';
    server.listen((request) async {
      expect(request.headers.value(HttpHeaders.rangeHeader), 'bytes=0-0');
      request.response.add([1]);
      await request.response.flush();
      // Deliberately leave the response open until the probe is cancelled.
    });
    expect(
        await UpdateService()
            .resolveDownloadUrl(url)
            .timeout(const Duration(seconds: 3)),
        url);
  });
}
