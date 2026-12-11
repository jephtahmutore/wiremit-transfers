// Checks the layout on different screen sizes: a small phone, a tablet in
// portrait and a laptop window. A layout that overflows fails these tests.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wiremit_transfers/api.dart';
import 'package:wiremit_transfers/main.dart';
import 'package:wiremit_transfers/widgets.dart';

import 'buttons_test.dart' as buttons;

/// Starts the app on a screen of [width] x [height] logical pixels.
Future<buttons.FakeServer> startOn(WidgetTester tester, double width, double height) async {
  tester.view.physicalSize = Size(width * 3, height * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final server = buttons.FakeServer();
  await tester.pumpWidget(WiremitApp(api: WiremitApi(client: server.client, baseUrl: 'http://test')));
  await tester.pumpAndSettle();
  return server;
}

Future<void> openSendAndQuote(WidgetTester tester) async {
  await tester.tap(find.byTooltip('New transfer').first);
  await tester.pumpAndSettle();
  // On short screens the quick amounts are further down: scroll to them, as a person would.
  final form = find.descendant(of: find.byKey(const ValueKey('form')), matching: find.byType(Scrollable)).first;
  await tester.scrollUntilVisible(find.text('USD 250'), 120, scrollable: form);
  await tester.pumpAndSettle();
  await tester.tap(find.text('USD 250'));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pumpAndSettle();
}

void main() {
  _backBar();

  testWidgets('small phone (360 x 740): one column, nothing overflows', (tester) async {
    await startOn(tester, 360, 740);
    final card = tester.getRect(find.byType(WalletCard));
    expect(card.width, lessThanOrEqualTo(320));
    expect(find.text('Transfers'), findsOneWidget);
  });

  testWidgets('small phone: the Send button is on screen without scrolling', (tester) async {
    await startOn(tester, 360, 740);
    await openSendAndQuote(tester);

    final send = tester.getRect(find.text('Send USD 257.50'));
    expect(send.bottom, lessThanOrEqualTo(740));
    expect(send.top, greaterThan(600)); // pinned to the bottom of the screen

    await tester.tap(find.text('Send USD 257.50'));
    await tester.pumpAndSettle();
    expect(find.text('Money on its way'), findsOneWidget);
  });

  testWidgets('tall phone: the Send button stays pinned at the bottom', (tester) async {
    await startOn(tester, 430, 932);
    await openSendAndQuote(tester);
    final send = tester.getRect(find.text('Send USD 257.50'));
    expect(send.bottom, greaterThan(932 - 100));
    expect(find.text('YOU PAY'), findsOneWidget); // room for the total beside the button
  });

  testWidgets('tablet in portrait (820 wide): one centred column no wider than 560', (tester) async {
    await startOn(tester, 820, 1180);
    final card = tester.getRect(find.byType(WalletCard));
    expect(card.width, lessThanOrEqualTo(560));
    expect(card.center.dx, closeTo(410, 2));
  });

  testWidgets('laptop (1366 x 768): account on the left, transfers on the right', (tester) async {
    await startOn(tester, 1366, 768);
    final card = tester.getRect(find.byType(WalletCard));
    final transfers = tester.getRect(find.text('RECENT TRANSFERS'));
    expect(transfers.left, greaterThan(card.right));
    expect(transfers.top, lessThan(200)); // beside the card, not below it
    expect(find.text('Nyasha Moyo'), findsOneWidget);

    // Buttons still work in the wide layout.
    await tester.tap(find.byKey(const ValueKey('filter-PENDING')));
    await tester.pumpAndSettle();
    expect(find.text('Nyasha Moyo'), findsNothing);

    await openSendAndQuote(tester);
    final send = tester.getRect(find.text('Send USD 257.50'));
    expect(send.width, lessThanOrEqualTo(560));
    expect(send.bottom, lessThanOrEqualTo(768));
  });
}

// UX-12: Back sits at the top of the send screen, on a light bar, as a dark
// button, so it stands out against the dark page on every screen size.
void _backBar() {
  for (final size in const [Size(360, 740), Size(1366, 768)]) {
    testWidgets('send screen (${size.width.toInt()} wide): Back is a dark button on a light top bar', (tester) async {
      await startOn(tester, size.width, size.height);
      await tester.tap(find.byTooltip('New transfer').first);
      await tester.pumpAndSettle();

      final back = find.byTooltip('Back');
      expect(back, findsOneWidget);
      expect(tester.getRect(back).top, lessThan(40));

      final button = tester.widget<Material>(find.descendant(of: back, matching: find.byType(Material)).first);
      expect(button.color, const Color(0xFF022731));
      final bar = tester.widget<Container>(find.byKey(const ValueKey('top-bar')));
      expect(find.descendant(of: find.byKey(const ValueKey('top-bar')), matching: back), findsOneWidget);
      expect(bar.color, const Color(0xFFFAF8F5));

      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(find.text('Transfers'), findsOneWidget);
    });
  }
}
