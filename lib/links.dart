// Where each link opens, when a failed page means "no connection", and the links that open the app. Kept apart from the screen
// so it can be tested.
import 'package:flutter/widgets.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Where a link opens.
enum LinkTarget {
  /// In the app's own page: the site, and pages the site needs to finish something (Mana Pool's sign-in).
  app,

  /// In a browser sheet over the app (Scryfall, stores, Discord…): one tap brings the person back.
  browser,

  /// In another app: email, phone, an authenticator app for two-step sign-in, the app stores.
  external,

  /// Google's sign-in page. Google refuses it inside apps' web views, so the app stops it and says why.
  googleSignIn,
}

/// The site's addresses. The old ones forward to lndlstats.com.
const Set<String> siteHosts = {'lndlstats.com', 'www.lndlstats.com', 'magic.colebox.org', 'modern.colebox.org'};

class Links {
  /// True while "Link your Mana Pool account" runs: its sign-in must finish inside the app, where the site knows who asked.
  bool manaPoolSignIn = false;

  bool isSite(Uri uri) => siteHosts.contains(uri.host.toLowerCase());

  /// Where [uri] should open. [mainFrame] is false for frames inside a page (they always stay).
  LinkTarget where(Uri uri, {bool mainFrame = true}) {
    if (!mainFrame) return LinkTarget.app;
    final scheme = uri.scheme.toLowerCase();
    if (const {'about', 'data', 'blob', 'file', 'javascript'}.contains(scheme)) return LinkTarget.app;
    if (scheme != 'http' && scheme != 'https') return LinkTarget.external;
    final host = uri.host.toLowerCase();
    if (siteHosts.contains(host)) {
      if (uri.path.startsWith('/api/auth/google/')) return LinkTarget.googleSignIn;
      if (uri.path.startsWith('/api/manapool/start')) {
        manaPoolSignIn = true;
      } else if (!uri.path.startsWith('/api/manapool/')) {
        manaPoolSignIn = false;
      }
      return LinkTarget.app;
    }
    if (host == 'accounts.google.com') return LinkTarget.googleSignIn;
    if (manaPoolSignIn && (host == 'manapool.com' || host.endsWith('.manapool.com'))) return LinkTarget.app;
    return LinkTarget.browser;
  }
}

/// The page to show for a link that opened the app (a link to lndlstats.com in an email, Discord or a text), or null when it isn't
/// one of the site's. Flutter hands a link over whole ("https://lndlstats.com/#deck=12") or as its path ("/#deck=12"). Every
/// link the site makes is to its one page, "/", with a ? or # part (the phone only hands those to the app). The page opens on
/// [site], the app's own site (a test build's test copy too), in app mode.
Uri? openedLink(String raw, {required String site, required String platform}) {
  final text = raw.trim();
  final given = Uri.tryParse(text);
  if (text.isEmpty || given == null) return null;
  if (given.hasScheme) {
    final scheme = given.scheme.toLowerCase();
    if ((scheme != 'https' && scheme != 'http') || !siteHosts.contains(given.host.toLowerCase())) return null;
  } else if (!text.startsWith('/')) {
    return null;
  }
  if (given.path.isNotEmpty && given.path != '/') return null;
  return Uri.parse(site).replace(
    path: '/',
    queryParameters: <String, dynamic>{...given.queryParametersAll, 'app': platform},
    fragment: given.fragment.isEmpty ? null : given.fragment,
  );
}

/// Takes the links that open the app. Flutter's own deep-link handling hands each one to the app as a screen name to open
/// (a "route"). The app has one screen, the site, so this answers every such push itself, before the app's navigator would
/// look for a screen of that name, and passes the site's links on to the page. Add it before runApp, so it is asked first.
class LinkCatcher with WidgetsBindingObserver {
  LinkCatcher({required this.site, required this.platform});

  final String site;
  final String platform;

  /// The page's handler, once the page is there.
  void Function(Uri link)? onLink;

  /// A link that came before the page was ready for it (the page starts with it).
  Uri? waiting;

  /// The link Android started the app with: its first route ("/" is a plain start).
  Uri? startLink(String firstRoute) =>
      firstRoute == Navigator.defaultRouteName ? null : openedLink(firstRoute, site: site, platform: platform);

  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) async {
    final link = openedLink(routeInformation.uri.toString(), site: site, platform: platform);
    if (link != null) {
      final handler = onLink;
      if (handler != null) {
        handler(link);
      } else {
        waiting = link;
      }
    }
    return true;
  }
}

/// Error codes that mean the phone couldn't reach the site: Android's (-2 host, -6 connect, -7 read, -8 time out)
/// and Apple's (-1009 no internet, -1001 time out, -1003 host, -1004 connect, -1005 lost, -1020 data not allowed).
const Set<int> offlineCodes = {-2, -6, -7, -8, -1009, -1001, -1003, -1004, -1005, -1020};

/// True when a failed page load means "no connection" (the app then shows its offline page).
/// A cancelled load (Apple's -999, or a link the app opened elsewhere) is not.
bool looksOffline(WebResourceErrorType? type, int code) {
  if (type == WebResourceErrorType.hostLookup || type == WebResourceErrorType.connect || type == WebResourceErrorType.timeout) {
    return true;
  }
  return offlineCodes.contains(code);
}
