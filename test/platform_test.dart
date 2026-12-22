// The phone settings that make lndlstats.com links open the app, and the app's icons (the site's own icon).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// A PNG's width, height and whether it has an alpha channel (from its header).
({int width, int height, bool alpha}) png(String path) {
  final bytes = File(path).readAsBytesSync();
  final data = ByteData.sublistView(bytes);
  expect(bytes.sublist(1, 4), utf8.encode('PNG'), reason: path);
  final colorType = bytes[25];
  return (width: data.getUint32(16), height: data.getUint32(20), alpha: colorType == 4 || colorType == 6);
}

void main() {
  test('Android hands lndlstats.com links to the app, after checking the site', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('android:autoVerify="true"'));
    expect(manifest, contains('<data android:scheme="https" android:host="lndlstats.com" android:path="/"/>'));
    expect(manifest, contains('android.intent.category.BROWSABLE'));
    expect(manifest, contains('android:name="flutter_deeplinking_enabled" android:value="true"'));
  });

  test('iPhones hand lndlstats.com links to the app, and offer saved passwords in it', () {
    final entitlements = File('ios/Runner/Runner.entitlements').readAsStringSync();
    expect(entitlements, contains('<string>applinks:lndlstats.com</string>'));
    expect(entitlements, contains('<string>webcredentials:lndlstats.com</string>'));
    final project = File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
    expect('CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements;'.allMatches(project).length, 3);   // Debug, Release, Profile
    expect(File('ios/Runner/Info.plist').readAsStringSync(), contains('<key>FlutterDeepLinkingEnabled</key>\n\t<true/>'));
  });

  test('the iPhone icons are every size the icon set lists, with no transparency (the App Store refuses it)', () {
    const folder = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
    final images = (jsonDecode(File('$folder/Contents.json').readAsStringSync())['images'] as List).cast<Map<String, dynamic>>();
    expect(images, isNotEmpty);
    for (final image in images) {
      final points = double.parse((image['size'] as String).split('x').first);
      final scale = int.parse((image['scale'] as String).replaceAll('x', ''));
      final want = (points * scale).round();
      final got = png('$folder/${image['filename']}');
      expect([got.width, got.height, got.alpha], [want, want, false], reason: image['filename'] as String);
    }
  });

  test('the Android icons: the square one for old phones and the 108 dp layer for Android 8 and later', () {
    const sizes = {'mdpi': 1.0, 'hdpi': 1.5, 'xhdpi': 2.0, 'xxhdpi': 3.0, 'xxxhdpi': 4.0};
    for (final MapEntry(key: density, value: k) in sizes.entries) {
      final square = png('android/app/src/main/res/mipmap-$density/ic_launcher.png');
      expect([square.width, square.height], [(48 * k).round(), (48 * k).round()], reason: density);
      final layer = png('android/app/src/main/res/mipmap-$density/ic_launcher_foreground.png');
      expect([layer.width, layer.height], [(108 * k).round(), (108 * k).round()], reason: density);
    }
    final adaptive = File('android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml').readAsStringSync();
    expect(adaptive, contains('@mipmap/ic_launcher_foreground'));
  });
}
