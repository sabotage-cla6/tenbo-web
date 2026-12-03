import 'package:flutter_test/flutter_test.dart';
import 'package:tenbo_web/table_repository.dart';

void main() {
  group('SettlementCalculator', () {
    test('素点・オカ・ウマから四人麻雀の最終ポイントを計算する', () {
      final result = SettlementCalculator.calculate(
        scores: const {
          'east': 40000,
          'south': 30000,
          'west': 20000,
          'north': 10000,
        },
        startingPoints: 25000,
        returnPoints: 30000,
        uma: const [30, 10, -10, -30],
        rounding: 'round',
      );

      expect(result['east']?.rank, 1);
      expect(result['east']?.point, 60);
      expect(result['south']?.rank, 2);
      expect(result['south']?.point, 10);
      expect(result['west']?.rank, 3);
      expect(result['west']?.point, -20);
      expect(result['north']?.rank, 4);
      expect(result['north']?.point, -50);
      expect(result.values.fold<double>(0, (sum, player) => sum + player.point), 0);
    });

    test('同点の場合は対局開始時に最初に親が回る人を上位にする', () {
      final result = SettlementCalculator.calculate(
        scores: const {
          'south': 35000,
          'east': 35000,
          'west': 30000,
          'north': 0,
        },
        startingPoints: 25000,
        returnPoints: 30000,
        uma: const [30, 10, -10, -30],
        rounding: 'none',
        dealerOrder: const ['east', 'south', 'west', 'north'],
      );

      expect(result['east']?.rank, 1);
      expect(result['south']?.rank, 2);
      expect(result['east']?.point, 55);
      expect(result['south']?.point, 15);
      expect(result['west']?.rank, 3);
      expect(result['north']?.rank, 4);
      expect(result.values.fold<double>(0, (sum, player) => sum + player.point), 0);
    });

    test('供託リーチ棒は一位のポイントに加算する', () {
      final result = SettlementCalculator.calculate(
        scores: const {
          'east': 38000,
          'south': 30000,
          'west': 20000,
          'north': 10000,
        },
        startingPoints: 25000,
        returnPoints: 30000,
        uma: const [30, 10, -10, -30],
        rounding: 'round',
        kyotakuSticks: 2,
      );

      expect(result['east']?.point, 60);
      expect(result.values.fold<double>(0, (sum, player) => sum + player.point), 0);
    });

    test('箱下精算なしの場合はマイナス素点を0点として順位・計算に使う', () {
      final result = SettlementCalculator.calculate(
        scores: const {'first': 10000, 'second': -5000},
        startingPoints: 25000,
        returnPoints: 30000,
        uma: const [0, 0],
        rounding: 'none',
        allowNegativePoints: false,
      );

      expect(result['first']?.score, 10000);
      expect(result['second']?.score, -5000);
      expect(result['second']?.rank, 2);
      expect(result['second']?.point, -30);
    });

    test('端数処理の設定を反映する', () {
      const scores = {'first': 30500, 'second': 29500};
      final round = SettlementCalculator.calculate(
        scores: scores,
        startingPoints: 30000,
        returnPoints: 30000,
        uma: const [0, 0],
        rounding: 'round',
      );
      final fiveCutSixIn = SettlementCalculator.calculate(
        scores: scores,
        startingPoints: 30000,
        returnPoints: 30000,
        uma: const [0, 0],
        rounding: '5cut6in',
      );
      final none = SettlementCalculator.calculate(
        scores: scores,
        startingPoints: 30000,
        returnPoints: 30000,
        uma: const [0, 0],
        rounding: 'none',
      );

      expect(round['first']?.point, 1);
      expect(round['second']?.point, -1);
      expect(fiveCutSixIn['first']?.point, 0);
      expect(fiveCutSixIn['second']?.point, 0);
      expect(none['first']?.point, 0.5);
      expect(none['second']?.point, -0.5);
    });
  });
}
