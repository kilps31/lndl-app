// Laser Ninja Dragon Leagues as a phone app: the site (lndlstats.com) in app mode, inside the phone's own web view,
// plus what only an app can do: saving files through the share sheet, the camera for the card scanner and tables,
// links that leave the site in a browser sheet, lndlstats.com links that open the app, Android's Back button, and an offline
// page. See README.md.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import 'bridge.dart';
import 'links.dart';

/// The site's address. A test build can point at a test copy: --dart-define=SITE=http://10.0.2.2:3994
const String siteAddress = String.fromEnvironment('SITE', defaultValue: 'https://lndlstats.com');

/// The site's own background (its installable app's background color), so nothing flashes white.
const Color pageColor = Color(0xFF0F1115);

/// Which phone this is, as the site's app mode names it.
String platformName() => Platform.isIOS ? 'ios' : 'android';

/// The first page: app mode tells the site it is inside the app (it leaves out the Proxy shop and the like).
Uri startUri() => Uri.parse('$siteAddress/?app=${platformName()}');

/// Added to the web view's user agent, so every request says it comes from the app. The site uses it to keep
/// the Proxy shop out of the app (the page and the server both check it), whatever page the app opens.
String appMark() => 'LNDLApp/${platformName()}';

const String googleNote = "Google's sign-in page doesn't work inside apps. Sign in with your username and password. "
    'If you only ever signed in with Google, add a password first on the website: Account → Set a password.';

/// lndlstats.com links that open the app (from emails, Discord and texts). See LinkCatcher in links.dart.
final LinkCatcher linkCatcher = LinkCatcher(site: siteAddress, platform: platformName());

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  WidgetsBinding.instance.addObserver(linkCatcher);   // before runApp: asked before the app's navigator
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  runApp(const LndlApp());
}

class LndlApp extends StatelessWidget {
  const LndlApp({super.key, this.page = const SitePage()});

  /// The one screen. Tests put a stand-in here (the real one needs a phone's web view).
  final Widget page;

  @override
  Widget build(BuildContext context) {
    // The plain widgets app (no Material: the app draws nothing of its own, the site draws everything). It has one screen.
    // A link that opened the app is not a screen of its own: LinkCatcher hands it to the page, and the navigator starts with
    // the one screen whatever "route" Android started the app with.
    Route<void> screen(RouteSettings settings) => PageRouteBuilder<void>(
          settings: settings,
          pageBuilder: (context, animation, secondaryAnimation) => page,
        );
    return WidgetsApp(
      title: 'LNDL',
      color: pageColor,
      debugShowCheckedModeBanner: false,
      onGenerateInitialRoutes: (_) => <Route<dynamic>>[screen(const RouteSettings(name: Navigator.defaultRouteName))],
      onGenerateRoute: (settings) => settings.name == Navigator.defaultRouteName ? screen(settings) : null,
    );
  }
}

class SitePage extends StatefulWidget {
  const SitePage({super.key});

  @override
  State<SitePage> createState() => _SitePageState();
}

class _SitePageState extends State<SitePage> {
  late final WebViewController _web;
  final Links _links = Links();
  Uri _lastPage = startUri();

  /// True once the web view is marked as the app's and has been told what to open first.
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _web = _makeWebView();
    linkCatcher.onLink = _openLink;
    _start();
  }

  @override
  void dispose() {
    if (linkCatcher.onLink == _openLink) linkCatcher.onLink = null;
    super.dispose();
  }

  /// Marks the web view as the app's (see [appMark]), then opens the site: the link that opened the app, if one did
  /// (Android hands it over as the app's first route; on iPhones it comes a moment later, see [_openLink]), else the start page.
  Future<void> _start() async {
    String? agent;
    try {
      agent = await _web.getUserAgent();
    } catch (_) {
      // the phone wouldn't say: the mark goes on a plain agent below
    }
    final base = (agent != null && agent.isNotEmpty)
        ? agent
        : Platform.isIOS
            ? 'Mozilla/5.0 (iPhone; CPU iPhone OS like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148'
            : 'Mozilla/5.0 (Linux; Android) AppleWebKit/537.36 (KHTML, like Gecko) Chrome Mobile Safari/537.36';
    await _web.setUserAgent('$base ${appMark()}');
    final first = linkCatcher.waiting ?? linkCatcher.startLink(WidgetsBinding.instance.platformDispatcher.defaultRouteName) ?? startUri();
    linkCatcher.waiting = null;
    _ready = true;
    _lastPage = first;
    await _web.loadRequest(first);
  }

  /// A link to lndlstats.com that opened the app while it was running (or just after it started, on iPhones): the page goes there.
  void _openLink(Uri link) {
    if (!_ready) {
      linkCatcher.waiting = link;
      return;
    }
    _lastPage = link;
    unawaited(_web.loadRequest(link));
  }

  WebViewController _makeWebView() {
    // On iPhones the card scanner's camera must play inside the page, not full screen.
    final PlatformWebViewControllerCreationParams params = WebViewPlatform.instance is WebKitWebViewPlatform
        ? WebKitWebViewControllerCreationParams(
            allowsInlineMediaPlayback: true,
            mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
          )
        : const PlatformWebViewControllerCreationParams();
    final web = WebViewController.fromPlatformCreationParams(params, onPermissionRequest: _onPermission);
    web
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(pageColor)
      ..addJavaScriptChannel(bridgeName, onMessageReceived: (message) => _onMessage(message.message))
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: _onNavigation,
        onPageFinished: (_) => web.runJavaScript(bridgeScript),
        onWebResourceError: _onError,
      ));
    final platform = web.platform;
    if (platform is AndroidWebViewController) {
      AndroidWebViewController.enableDebugging(kDebugMode);
      platform.setMediaPlaybackRequiresUserGesture(false);
      platform.setOnShowFileSelector(_pickFiles);
    } else if (platform is WebKitWebViewController) {
      platform.setAllowsBackForwardNavigationGestures(true);
    }
    return web;
  }

  Future<NavigationDecision> _onNavigation(NavigationRequest request) async {
    final uri = Uri.tryParse(request.url);
    if (uri == null) return NavigationDecision.navigate;
    switch (_links.where(uri, mainFrame: request.isMainFrame)) {
      case LinkTarget.app:
        if (request.isMainFrame && _links.isSite(uri)) _lastPage = uri;
        return NavigationDecision.navigate;
      case LinkTarget.browser:
        await _openOutside(uri, LaunchMode.inAppBrowserView);
        return NavigationDecision.prevent;
      case LinkTarget.external:
        await _openOutside(uri, LaunchMode.externalApplication);
        return NavigationDecision.prevent;
      case LinkTarget.googleSignIn:
        _say(googleNote);
        return NavigationDecision.prevent;
    }
  }

  /// Opens a link outside the app's page. If the browser sheet can't take it, the phone's own app for it does.
  Future<void> _openOutside(Uri uri, LaunchMode mode) async {
    try {
      if (await launchUrl(uri, mode: mode)) return;
    } catch (_) {
      // falls through to the phone's own app below
    }
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // nothing on the phone can open it: the page stays as it was
    }
  }

  /// Shows [text] as the site's own message line.
  void _say(String text) {
    _web.runJavaScript('window.lndlAppSays && window.lndlAppSays(${jsonEncode(text)})');
  }

  void _onError(WebResourceError error) {
    if (error.isForMainFrame == false) return;
    if (error.errorType == WebResourceErrorType.webContentProcessTerminated) {
      _web.reload();
    } else if (looksOffline(error.errorType, error.errorCode)) {
      _web.loadFlutterAsset('assets/offline.html');
    }
  }

  Future<void> _onMessage(String raw) async {
    switch (BridgeMessage.parse(raw)) {
      case SaveFile file:
        await _save(file);
      case OpenLink link:
        final target = _links.where(link.url);
        if (target == LinkTarget.app) {
          await _web.loadRequest(link.url);
        } else {
          await _openOutside(link.url, target == LinkTarget.external ? LaunchMode.externalApplication : LaunchMode.inAppBrowserView);
        }
      case TryAgain _:
        await _web.loadRequest(_lastPage);
      case null:
        return;
    }
  }

  /// A file the page saved: written to the app's temporary folder, then offered through the phone's share sheet
  /// (save to Files, send, print…).
  Future<void> _save(SaveFile file) async {
    final size = MediaQuery.sizeOf(context);
    final origin = Rect.fromCenter(center: size.center(Offset.zero), width: 2, height: 2);
    final folder = await getTemporaryDirectory();
    final path = '${folder.path}/${file.name}';
    await File(path).writeAsBytes(file.bytes, flush: true);
    await SharePlus.instance.share(ShareParams(
      files: [XFile(path, mimeType: file.mime.isEmpty ? null : file.mime)],
      sharePositionOrigin: origin,
    ));
  }

  /// The camera and microphone, for the card scanner and the Virtual Tables. On Android the app asks the phone
  /// first; on iPhones the phone asks the person itself (the texts are in Info.plist).
  Future<void> _onPermission(WebViewPermissionRequest request) async {
    if (!Platform.isAndroid) {
      await request.grant();
      return;
    }
    final asks = <Permission>[
      if (request.types.contains(WebViewPermissionResourceType.camera)) Permission.camera,
      if (request.types.contains(WebViewPermissionResourceType.microphone)) Permission.microphone,
    ];
    final answers = asks.isEmpty ? <Permission, PermissionStatus>{} : await asks.request();
    if (answers.values.every((status) => status.isGranted)) {
      await request.grant();
    } else {
      await request.deny();
    }
  }

  /// Choosing files for the page's upload buttons on Android (iPhones show their own chooser).
  Future<List<String>> _pickFiles(FileSelectorParams params) async {
    if (params.mode == FileSelectorMode.openMultiple) {
      final files = await openFiles();
      return files.map((file) => Uri.file(file.path).toString()).toList();
    }
    final file = await openFile();
    return file == null ? <String>[] : <String>[Uri.file(file.path).toString()];
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _web.canGoBack()) {
          await _web.goBack();
        } else {
          await SystemNavigator.pop();
        }
      },
      child: ColoredBox(
        color: pageColor,
        child: SafeArea(child: WebViewWidget(controller: _web)),
      ),
    );
  }
}
