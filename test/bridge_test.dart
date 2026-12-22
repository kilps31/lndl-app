import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lndl/bridge.dart';

void main() {
  test('a saved file comes through with its name, bytes and type', () {
    final raw = jsonEncode({'type': 'save', 'name': 'burn-kilowatt.txt', 'mime': 'text/plain', 'data': base64Encode(utf8.encode('4 Lightning Bolt\n'))});
    final message = BridgeMessage.parse(raw);
    expect(message, isA<SaveFile>());
    final file = message as SaveFile;
    expect(file.name, 'burn-kilowatt.txt');
    expect(utf8.decode(file.bytes), '4 Lightning Bolt\n');
    expect(file.mime, 'text/plain');
  });

  test('a link to open and a retry come through', () {
    final link = BridgeMessage.parse(jsonEncode({'type': 'open', 'url': 'https://scryfall.com/card/mh2/1'}));
    expect(link, isA<OpenLink>());
    expect((link as OpenLink).url.host, 'scryfall.com');
    expect(BridgeMessage.parse('{"type":"retry"}'), isA<TryAgain>());
  });

  test('anything else is ignored', () {
    for (final raw in ['', 'not json', '[]', '{"type":"other"}', '{"type":"save","name":"a.txt"}', '{"type":"save","name":"a.txt","data":"%%%"}', '{"type":"open","url":"no scheme"}']) {
      expect(BridgeMessage.parse(raw), isNull, reason: raw);
    }
  });

  test('file names stay safe for the phone', () {
    expect(safeFileName('../../etc/passwd'), '....etcpasswd');
    expect(safeFileName('  '), 'download');
    expect(safeFileName('..'), 'download');
    expect(safeFileName('deck: "Burn" <v2>.txt'), 'deck Burn v2.txt');
    final long = '${'a' * 200}.zip';
    expect(safeFileName(long).length, 120);
    expect(safeFileName(long).endsWith('.zip'), isTrue);
  });

  test('the page script talks through the LNDLApp channel and touches nothing else', () {
    expect(bridgeName, 'LNDLApp');
    expect(bridgeScript, contains('LNDLApp.postMessage'));
    expect(bridgeScript, contains('window.__lndlApp'));
  });
}
