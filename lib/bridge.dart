// What the page and the app say to each other. The page sends JSON text through the `LNDLApp` channel:
//   {type: 'save', name, mime, data}  a file the page saves (data is base64): the app opens the share sheet
//   {type: 'open', url}               a link that leaves the site: the app opens it in a browser sheet
//   {type: 'retry'}                   Try again on the offline page
// The app speaks to the page by calling window.lndlAppSays(text) (the site shows it as its usual message).
import 'dart:convert';

const String bridgeName = 'LNDLApp';

sealed class BridgeMessage {
  const BridgeMessage();

  /// The message in [raw], or null when it isn't one the app knows.
  static BridgeMessage? parse(String raw) {
    Object? data;
    try {
      data = jsonDecode(raw);
    } on FormatException {
      return null;
    }
    if (data is! Map) return null;
    switch (data['type']) {
      case 'save':
        final name = data['name'], b64 = data['data'], mime = data['mime'];
        if (name is! String || b64 is! String) return null;
        try {
          return SaveFile(safeFileName(name), base64Decode(b64), mime is String ? mime : '');
        } on FormatException {
          return null;
        }
      case 'open':
        final url = data['url'];
        final uri = url is String ? Uri.tryParse(url) : null;
        return uri == null || !uri.hasScheme ? null : OpenLink(uri);
      case 'retry':
        return const TryAgain();
    }
    return null;
  }
}

class SaveFile extends BridgeMessage {
  const SaveFile(this.name, this.bytes, this.mime);
  final String name;
  final List<int> bytes;
  final String mime;
}

class OpenLink extends BridgeMessage {
  const OpenLink(this.url);
  final Uri url;
}

/// Try again (the offline page's button, or the phone coming back online).
class TryAgain extends BridgeMessage {
  const TryAgain();
}

/// A file name the phone accepts: no folder marks or other odd characters, never empty, at most 120 characters
/// (kept from the end, so the .txt or .zip stays).
String safeFileName(String name) {
  final cleaned = name.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '').trim();
  if (cleaned.isEmpty || cleaned == '.' || cleaned == '..') return 'download';
  return cleaned.length > 120 ? cleaned.substring(cleaned.length - 120) : cleaned;
}

/// Run in every page the app opens (after it loads). It hands saved files and links that leave the site to the app,
/// since a web view inside an app does neither by itself. Nothing here runs on the website in a browser.
const String bridgeScript = r'''
(function () {
  if (window.__lndlApp) return;
  window.__lndlApp = true;
  var send = function (o) { try { LNDLApp.postMessage(JSON.stringify(o)); } catch (e) {} };
  var full = function (u) { try { return new URL(u, location.href); } catch (e) { return null; } };
  var outside = function (u) { return u.origin !== location.origin; };
  var save = function (a) {
    var name = a.getAttribute('download') || 'download';
    fetch(a.href, { credentials: 'include' }).then(function (r) { return r.blob(); }).then(function (b) {
      var rd = new FileReader();
      rd.onload = function () {
        var s = String(rd.result || '');
        send({ type: 'save', name: name, mime: b.type || '', data: s.slice(s.indexOf(',') + 1) });
      };
      rd.readAsDataURL(b);
    }).catch(function () {});
  };
  document.addEventListener('click', function (e) {
    var a = e.target && e.target.closest ? e.target.closest('a[href]') : null;
    if (!a) return;
    if (a.hasAttribute('download')) { e.preventDefault(); save(a); return; }
    var u = a.target === '_blank' ? full(a.href) : null;
    if (!u) return;
    e.preventDefault();
    if (outside(u)) send({ type: 'open', url: u.href }); else location.href = u.href;
  }, true);
  var open0 = window.open;
  window.open = function (u) {
    var x = u ? full(u) : null;
    if (!x) return open0 ? open0.apply(window, arguments) : null;
    if (outside(x)) send({ type: 'open', url: x.href }); else location.href = x.href;
    return null;
  };
})();
''';
