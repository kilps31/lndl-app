import 'package:flutter_test/flutter_test.dart';
import 'package:lndl/links.dart';
import 'package:webview_flutter/webview_flutter.dart';

void main() {
  group('where links open', () {
    test('the site and its old addresses stay in the app', () {
      final links = Links();
      for (final a in ['https://lndlstats.com/#decks', 'https://www.lndlstats.com/', 'https://magic.colebox.org/x', 'https://modern.colebox.org/']) {
        expect(links.where(Uri.parse(a)), LinkTarget.app, reason: a);
      }
    });

    test('other sites open in a browser sheet', () {
      final links = Links();
      expect(links.where(Uri.parse('https://scryfall.com/card/mh2/1')), LinkTarget.browser);
      expect(links.where(Uri.parse('https://discord.com/invite/x')), LinkTarget.browser);
      expect(links.where(Uri.parse('https://manapool.com/card/x')), LinkTarget.browser);
    });

    test('email, phone and authenticator links open in their own apps', () {
      final links = Links();
      for (final a in ['mailto:support@lndlstats.com', 'tel:5551234', 'otpauth://totp/LNDL:kilowatt?secret=X']) {
        expect(links.where(Uri.parse(a)), LinkTarget.external, reason: a);
      }
    });

    test('pieces of a page always stay', () {
      expect(Links().where(Uri.parse('https://www.youtube.com/embed/x'), mainFrame: false), LinkTarget.app);
      for (final a in ['about:blank', 'blob:https://lndlstats.com/1', 'data:text/plain,hi', 'file:///android_asset/flutter_assets/assets/offline.html']) {
        expect(Links().where(Uri.parse(a)), LinkTarget.app, reason: a);
      }
    });

    test('Google sign-in is stopped (Google refuses it inside apps)', () {
      final links = Links();
      expect(links.where(Uri.parse('https://lndlstats.com/api/auth/google/start?mode=login')), LinkTarget.googleSignIn);
      expect(links.where(Uri.parse('https://accounts.google.com/o/oauth2/v2/auth?x=1')), LinkTarget.googleSignIn);
    });

    test("Mana Pool's sign-in finishes in the app, then its links go back to the browser", () {
      final links = Links();
      expect(links.where(Uri.parse('https://lndlstats.com/api/manapool/start?days=7')), LinkTarget.app);
      expect(links.where(Uri.parse('https://auth.manapool.com/oauth2/auth?client_id=x')), LinkTarget.app);
      expect(links.where(Uri.parse('https://manapool.com/login')), LinkTarget.app);
      expect(links.where(Uri.parse('https://lndlstats.com/api/manapool/callback?code=x')), LinkTarget.app);
      expect(links.where(Uri.parse('https://lndlstats.com/#manapool=ok')), LinkTarget.app);
      expect(links.where(Uri.parse('https://manapool.com/card/x')), LinkTarget.browser);
    });
  });

  group('no connection', () {
    test('host, connect and time-out errors mean offline', () {
      expect(looksOffline(WebResourceErrorType.hostLookup, -2), isTrue);
      expect(looksOffline(WebResourceErrorType.connect, -6), isTrue);
      expect(looksOffline(null, -1009), isTrue);
      expect(looksOffline(null, -1001), isTrue);
    });

    test('a cancelled load is not offline', () {
      expect(looksOffline(null, -999), isFalse);
      expect(looksOffline(WebResourceErrorType.unknown, 102), isFalse);
    });
  });
}
