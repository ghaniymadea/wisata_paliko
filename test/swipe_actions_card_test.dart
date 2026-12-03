import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wisata_paliko/widgets/swipe_actions_card.dart';

void main() {
  testWidgets('a left swipe reveals and runs the card action', (tester) async {
    var actionCount = 0;
    var cardTapCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SwipeActionsCard(
              onCardTap: () => cardTapCount++,
              actions: [
                SwipeAction(
                  icon: Icons.edit,
                  label: 'Edit',
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                  onPressed: () => actionCount++,
                ),
              ],
              child: Container(
                key: const ValueKey('collection-card'),
                width: 300,
                height: 80,
                color: Colors.white,
                alignment: Alignment.centerLeft,
                child: const Text('Koleksi'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.drag(
      find.byKey(const ValueKey('collection-card')),
      const Offset(-120, 0),
    );
    await tester.pumpAndSettle();
    expect(cardTapCount, 0);

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    expect(actionCount, 1);
  });
}
