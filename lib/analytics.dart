import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:device_info_plus/device_info_plus.dart';
import 'db.dart';
import 'l10n.dart';

/// ====== YAHAN APNI SETTINGS DAALNI HAI (README / chat ke steps dekho) ======
/// Google Apps Script "Web app" ka URL. Khali ('') rakhoge to app kuch bhi bahar nahi bhejegi
/// aur register screen bhi nahi dikhegi.
const String kBackendUrl = 'https://script.google.com/macros/s/AKfycbz3mWVfL-D3dYOyB6jzLRpiOvLFx0ddQ67my2gs_fdg437M3i3vLsWd5vHJLEWD5Kdc/exec';

/// Google Script me bhi yahi same password (token) daalna hai. Koi bhi lamba random text rakh lo.
const String kBackendToken = 'Jeel@5335';

/// Jab bhi nayi version banao, yahan bhi number badal dena.
const String kAppVersion = '1.1.0';
/// ===========================================================================

class Analytics {
  static Future<String> installId() async {
    var id = await AppDb.I.getSetting('install_id');
    if (id == null) {
      final r = Random.secure();
      id = List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
      await AppDb.I.setSetting('install_id', id);
    }
    return id;
  }

  static Future<bool> consented() async => (await AppDb.I.getSetting('consent')) == 'yes';

  static Future<Map<String, dynamic>> _device() async {
    try {
      final i = await DeviceInfoPlugin().androidInfo;
      return {'device': '${i.manufacturer} ${i.model}', 'android': i.version.release};
    } catch (_) {
      return {};
    }
  }

  /// true = server ne data le liya
  static Future<bool> _post(Map<String, dynamic> body) async {
    if (kBackendUrl.isEmpty) return false;
    try {
      final c = HttpClient()..connectionTimeout = const Duration(seconds: 10);
      final req = await c.postUrl(Uri.parse(kBackendUrl));
      req.followRedirects = false;
      req.headers.contentType = ContentType('text', 'plain', charset: 'utf-8');
      req.write(jsonEncode({...body, 'token': kBackendToken}));
      final res = await req.close().timeout(const Duration(seconds: 15));
      await res.drain();
      c.close();
      return res.statusCode >= 200 && res.statusCode < 400;
    } catch (_) {
      return false; // internet nahi hai - agli baar dobara koshish hogi
    }
  }

  /// User ne register screen pe "Continue" dabaya
  static Future<void> register(String name, String mobile) async {
    await AppDb.I.setSetting('user_name', name);
    await AppDb.I.setSetting('user_mobile', mobile);
    await AppDb.I.setSetting('consent', 'yes');
    await AppDb.I.setSetting('synced', 'no');
  }

  /// Settings me "sharing band karo"
  static Future<void> stop() => AppDb.I.setSetting('consent', 'no');

  /// App khulte hi chalta hai. Sirf consent dene wale users ka data jata hai.
  static Future<void> sync() async {
    if (kBackendUrl.isEmpty || !await consented()) return;
    final id = await installId();
    final dev = await _device();
    final common = {'installId': id, 'appVersion': kAppVersion, 'language': appLang.value, ...dev};

    if ((await AppDb.I.getSetting('synced')) != 'yes') {
      final ok = await _post({
        'type': 'register',
        'name': await AppDb.I.getSetting('user_name') ?? '',
        'mobile': await AppDb.I.getSetting('user_mobile') ?? '',
        ...common,
      });
      if (ok) await AppDb.I.setSetting('synced', 'yes');
    }
    // sirf entries ki ginti jaati hai - amount / category / note kabhi nahi
    await _post({'type': 'open', 'entries': await AppDb.I.expenseCount(), ...common});
  }

  /// Chhota usage event (jaise export_pdf, import)
  static Future<void> event(String name) async {
    if (kBackendUrl.isEmpty || !await consented()) return;
    await _post({'type': 'event', 'event': name, 'installId': await installId(), 'appVersion': kAppVersion});
  }
}
