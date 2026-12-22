import 'package:flutter/widgets.dart';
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

  group('links that open the app', () {
    const site = 'https://lndlstats.com';
    String? open(String raw, [String platform = 'android']) => openedLink(raw, site: site, platform: platform)?.toString();

    test('a site link opens its page in app mode, keeping its ? and # parts', () {
      expect(open('https://lndlstats.com/#deck=12'), 'https://lndlstats.com/?app=android#deck=12');
      expect(open('/#reset=abc123', 'ios'), 'https://lndlstats.com/?app=ios#reset=abc123');
      expect(open('https://lndlstats.com/?table=t1&k=x9'), 'https://lndlstats.com/?table=t1&k=x9&app=android');
      expect(open('https://lndlstats.com/'), 'https://lndlstats.com/?app=android');
      expect(open('https://lndlstats.com/#card=Lightning%20Bolt'), 'https://lndlstats.com/?app=android#card=Lightning%20Bolt');
      expect(open('https://lndlstats.com/#matches@lg-1'), 'https://lndlstats.com/?app=android#matches@lg-1');
    });

    test("the site's old addresses open on its own address, and a test build opens links on its test copy", () {
      expect(open('https://magic.colebox.org/#invite=t0k'), 'https://lndlstats.com/?app=android#invite=t0k');
      expect(openedLink('/#deck=1', site: 'http://10.0.2.2:3994', platform: 'android').toString(), 'http://10.0.2.2:3994/?app=android#deck=1');
    });

    test('anything else is left alone', () {
      for (final raw in ['', 'deck=12', 'https://example.com/#deck=12', 'lndl://deck/12', 'https://lndlstats.com/api/unsubscribe?u=1&t=x', 'https://lndlstats.com/privacy']) {
        expect(open(raw), isNull, reason: raw);
      }
    });

    test('the catcher answers every push, and hands site links to the page (or keeps one until the page is there)', () async {
      final catcher = LinkCatcher(site: site, platform: 'ios');
      expect(await catcher.didPushRouteInformation(RouteInformation(uri: Uri.parse('https://lndlstats.com/#deck=7'))), isTrue);
      expect(catcher.waiting.toString(), 'https://lndlstats.com/?app=ios#deck=7');
      final got = <Uri>[];
      catcher.onLink = got.add;
      expect(await catcher.didPushRouteInformation(RouteInformation(uri: Uri.parse('/#primer=9'))), isTrue);
      expect(await catcher.didPushRouteInformation(RouteInformation(uri: Uri.parse('/some/screen'))), isTrue);
      expect(got.map((u) => u.toString()), ['https://lndlstats.com/?app=ios#primer=9']);
    });

    test('a plain start is not a link', () {
      final catcher = LinkCatcher(site: site, platform: 'android');
      expect(catcher.startLink('/'), isNull);
      expect(catcher.startLink('/#deck=3').toString(), 'https://lndlstats.com/?app=android#deck=3');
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
