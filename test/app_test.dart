// The app's one screen and the links that open the app: a link never becomes a second screen (the page loads it instead).
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lndl/links.dart';
import 'package:lndl/main.dart';

void main() {
  testWidgets('started by a link, the app still opens its one screen, and a link while it runs goes to the page', (tester) async {
    // Android hands the link the app was started with over as the first route
    tester.binding.platformDispatcher.defaultRouteNameTestValue = '/#deck=12';
    addTearDown(tester.binding.platformDispatcher.clearDefaultRouteNameTestValue);
    final catcher = LinkCatcher(site: 'https://lndlstats.com', platform: 'android');
    tester.binding.addObserver(catcher);   // as main() does: before the app, so it is asked first
    addTearDown(() => tester.binding.removeObserver(catcher));
    final got = <Uri>[];
    catcher.onLink = got.add;

    await tester.pumpWidget(const LndlApp(page: Text('the site')));
    expect(find.text('the site'), findsOneWidget);
    expect(tester.takeException(), isNull);   // no "could not navigate to initial route"
    expect(catcher.startLink(tester.binding.platformDispatcher.defaultRouteName).toString(), 'https://lndlstats.com/?app=android#deck=12');

    // a link while the app runs (both phones hand it over like this)
    final message = const JSONMethodCodec().encodeMethodCall(
        const MethodCall('pushRouteInformation', <String, dynamic>{'location': 'https://lndlstats.com/#primer=5', 'state': null}));
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage('flutter/navigation', message, (_) {});
    await tester.pumpAndSettle();
    expect(got.map((u) => u.toString()), ['https://lndlstats.com/?app=android#primer=5']);
    expect(find.text('the site'), findsOneWidget);   // still the one screen
    expect(tester.takeException(), isNull);
  });
}
