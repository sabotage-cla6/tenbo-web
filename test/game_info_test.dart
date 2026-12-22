import 'package:flutter_test/flutter_test.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:tenbo_web/game_info.dart';

void main() {
  group('GameInfo', () {
    test('ゲーム単位の情報と対局状態をドキュメントから読み込む', () {
      final createdAt = DateTime(2026, 12, 6, 10);
      final info = GameInfo.fromDocument('game-123', {
        'tableId': 'table-123',
        'tableName': '金曜夜セット麻雀',
        'playerCount': 3,
        'settings': {
          'startingPoints': 35000,
          'returnPoints': 40000,
          'uma': [20, 0, -20],
        },
        'status': 'playing',
        'result': {
          'players': {'user-east': {'score': 40000, 'rank': 1, 'point': 60}},
        },
        'seats': {
          'east': 'user-east',
          'south': 'user-south',
          'west': 'user-west',
          'north': null,
        },
        'state': {
          'round': {'wind': 'south', 'number': 2, 'honba': 1, 'seq': 1},
          'kyotakuSticks': 2,
          'players': {
            'user-east': {'score': 40000, 'isRiichi': true},
          },
          'pendingSettlement': {
            'winnerUid': 'user-east',
            'isTsumo': false,
            'payments': {'user-south': 8000},
            'kyotakuAmount': 2000,
          },
        },
        'createdAt': Timestamp.fromDate(createdAt),
      });

      expect(info.id, 'game-123');
      expect(info.tableId, 'table-123');
      expect(info.tableName, '金曜夜セット麻雀');
      expect(info.playerCount, 3);
      expect(info.settings['startingPoints'], 35000);
      expect(info.status, 'playing');
      expect(info.seats['east'], 'user-east');
      expect(info.seats['north'], isNull);
      expect(info.state['round']['wind'], 'south');
      expect(info.state['pendingSettlement']['kyotakuAmount'], 2000);
      expect(info.result?['players']['user-east']['point'], 60);
      expect(info.createdAt, createdAt);
      expect(info.updatedAt, isNull);

      final gameStateMap = info.toGameStateMap();
      expect(gameStateMap['status'], 'playing');
      expect(gameStateMap['seats']['east'], 'user-east');
      expect(gameStateMap['round']['wind'], 'south');
    });

    test('不足しているフィールドには初期値を設定する', () {
      final info = GameInfo.fromDocument('game-legacy', {
        'tableId': 'table-legacy',
      });

      expect(info.tableName, isEmpty);
      expect(info.playerCount, 4);
      expect(info.settings, isEmpty);
      expect(info.status, 'waiting');
      expect(info.seats, {
        'east': null,
        'south': null,
        'west': null,
        'north': null,
      });
      expect(info.state, isEmpty);
    });

    test('ドキュメント形式へ変換してもゲーム固有情報を保持する', () {
      final info = GameInfo(
        id: 'game-456',
        tableId: 'table-456',
        tableName: 'テスト卓',
        playerCount: 4,
        settings: const {'startingPoints': 25000},
        status: 'waiting',
        seats: const {
          'east': 'user-a',
          'south': null,
          'west': null,
          'north': null,
        },
        state: const {
          'round': {'wind': 'east', 'number': 1, 'honba': 0, 'seq': 1},
          'kyotakuSticks': 0,
          'players': {},
        },
        result: const {'players': {'user-a': {'score': 30000, 'rank': 1}}},
      );

      final document = info.toDocument();

      expect(document['tableId'], 'table-456');
      expect(document['tableName'], 'テスト卓');
      expect(document['playerCount'], 4);
      expect(document['settings'], {'startingPoints': 25000});
      expect(document['status'], 'waiting');
      expect(document['seats']['east'], 'user-a');
      expect(document['state']['round']['wind'], 'east');
      expect(document['result']['players']['user-a']['rank'], 1);
      expect(document.containsKey('createdAt'), isFalse);
      expect(document.containsKey('updatedAt'), isFalse);
    });

    test('着席判定・着席人数・風キーの座席マップを返す', () {
      final info = GameInfo(
        id: 'game-789',
        tableId: 'table-789',
        tableName: 'テスト卓',
        playerCount: 3,
        settings: const {'startingPoints': 35000},
        status: 'waiting',
        seats: const {
          'east': 'user-a',
          'south': 'user-b',
          'west': null,
          'north': null,
        },
        state: const {},
      );

      expect(info.isSeated('user-a'), isTrue);
      expect(info.isSeated('user-c'), isFalse);
      expect(info.seatedCount, 2);
      expect(info.windSeats, {
        '東': 'user-a',
        '南': 'user-b',
        '西': null,
        '北': null,
      });
    });
  });
}
