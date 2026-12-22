// Where each link opens, and when a failed page means "no connection". Kept apart from the screen so it can be tested.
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
