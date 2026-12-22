// The app's own files: the offline page (the site's look and words, with Try again wired to the app) and its icon.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the offline page is in the app and asks the app to try again', () async {
    final html = await rootBundle.loadString('assets/offline.html');
    expect(html, contains("You're offline"));
    expect(html, contains('Try again'));
    expect(html, contains("LNDLApp.postMessage(JSON.stringify({ type: 'retry' }))"));
    expect(html, contains('src="icon-192.png"'));
  });

  test('the offline page has its icon', () async {
    final icon = await rootBundle.load('assets/icon-192.png');
    expect(icon.lengthInBytes, greaterThan(1000));
  });
}
