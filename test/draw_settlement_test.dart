import 'package:flutter_test/flutter_test.dart';
import 'package:tenbo_web/draw_settlement.dart';

void main() {
  group('DrawSettlement.calculate', () {
    test('四人麻雀で一人テンパイならノーテン三人が各1000点を支払う', () {
      final result = DrawSettlement.calculate(
        declarations: {'east': true, 'south': false, 'west': false, 'north': false},
        playerUids: const ['east', 'south', 'west', 'north'],
        dealerUid: 'east',
      );

      expect(result.dealerContinues, isTrue);
      expect(result.transfers, {
        'south': {'east': 1000},
        'west': {'east': 1000},
        'north': {'east': 1000},
      });
    });

    test('四人麻雀で二人テンパイなら各ノーテン者が各テンパイ者へ750点ずつ支払う', () {
      final result = DrawSettlement.calculate(
        declarations: {'east': true, 'south': true, 'west': false, 'north': false},
        playerUids: const ['east', 'south', 'west', 'north'],
        dealerUid: 'east',
      );

      expect(result.transfers, {
        'west': {'east': 750, 'south': 750},
        'north': {'east': 750, 'south': 750},
      });
    });

    test('三人麻雀で一人テンパイならノーテン二人が各1000点を支払う', () {
      final result = DrawSettlement.calculate(
        declarations: {'east': true, 'south': false, 'west': false},
        playerUids: const ['east', 'south', 'west'],
        dealerUid: 'east',
      );

      expect(result.transfers, {
        'south': {'east': 1000},
        'west': {'east': 1000},
      });
    });

    test('全員テンパイまたは全員ノーテンなら点数移動なし', () {
      for (final value in [true, false]) {
        final result = DrawSettlement.calculate(
          declarations: {'east': value, 'south': value, 'west': value, 'north': value},
          playerUids: const ['east', 'south', 'west', 'north'],
          dealerUid: 'east',
        );
        expect(result.requiresPayment, isFalse);
        expect(result.transfers, isEmpty);
      }
    });

    test('宣言が揃っていなければ計算できない', () {
      expect(
        () => DrawSettlement.calculate(
          declarations: {'east': true, 'south': false},
          playerUids: const ['east', 'south', 'west', 'north'],
          dealerUid: 'east',
        ),
        throwsStateError,
      );
    });
  });
}
