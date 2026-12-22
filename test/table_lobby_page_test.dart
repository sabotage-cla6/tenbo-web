import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:tenbo_web/game_info.dart';
import 'package:tenbo_web/table_lobby_page.dart';
import 'package:tenbo_web/table_repository.dart';
import 'helpers/mock_table_repository.dart';

Widget buildLobby({
  int playerCount = 4,
  Stream<List<TableMember>>? membersStream,
  Stream<Map<String, String?>>? seatsStream,
  Stream<String>? statusStream,
  Future<void> Function()? startGame,
  Future<void> Function(String wind)? assignSeat,
  Future<void> Function()? randomizeSeats,
  Future<void> Function()? chooseDealer,
  String currentUserUid = 'owner-1',
  TableRepository? repository,
}) {
  return MaterialApp(
    home: TableLobbyPage(
      tableId: 'table-123',
      tableName: 'テスト卓',
      playerCount: playerCount,
      ownerName: 'テストプレイヤー',
      // 参加者Streamの更新で内側の座席StreamBuilderも再構築されるため、
      // テスト用Streamは複数回listenできるbroadcast Streamにしておく。
      membersStream: (membersStream ?? Stream.value(const [
        TableMember(
          uid: 'owner-1',
          displayName: 'テストプレイヤー',
          isOwner: true,
        ),
      ])).asBroadcastStream(),
      seatsStream: (seatsStream ?? Stream.value(const {
        '東': null,
        '南': null,
        '西': null,
        '北': null,
      })).asBroadcastStream(),
      statusStream: statusStream ?? Stream<String>.value('waiting'),
      startGame: startGame,
      currentUserUid: currentUserUid,
      repository: repository ?? MockTableRepository(),
      assignSeat: assignSeat,
      randomizeSeats: randomizeSeats,
      chooseDealer: chooseDealer,
      settings: const {
        'startingPoints': 25000,
        'returnPoints': 30000,
        'uma': [30, 10, -10, -30],
        'honbaPoints': 300,
        'allowNegativePoints': true,
        'rounding': 'round',
      },
    ),
  );
}

void main() {
  group('TableLobbyPage', () {
    testWidgets('卓情報・ルール・オーナーを表示し、空席を待機表示にする',
        (tester) async {
      await tester.pumpWidget(buildLobby());

      expect(find.text('対局開始待ち'), findsOneWidget);
      expect(find.text('参加者募集中'), findsOneWidget);
      // 卓名はロビー見出しと対局履歴の両方に表示される。
      expect(find.text('テスト卓'), findsNWidgets(2));
      expect(find.text('卓ID'), findsOneWidget);
      expect(find.text('table-123'), findsOneWidget);
      expect(find.text('4人麻雀 ・ 25,000点持ち ・ 30,000点返し'), findsOneWidget);
      expect(find.text('テストプレイヤー'), findsOneWidget);
      expect(find.text('オーナー'), findsOneWidget);
      expect(find.text('参加者 1人'), findsOneWidget);
      expect(find.text('空席（クリックして参加）'), findsNWidgets(4));
      expect(find.text('東'), findsOneWidget);
      expect(find.text('南'), findsOneWidget);
      expect(find.text('西'), findsOneWidget);
      expect(find.text('北'), findsOneWidget);
    });

    testWidgets('Firestoreから届いた参加者を複数表示する', (tester) async {
      await tester.pumpWidget(
        buildLobby(
          membersStream: Stream.value(const [
            TableMember(
              uid: 'owner-1',
              displayName: 'テストプレイヤー',
              isOwner: true,
            ),
            TableMember(
              uid: 'guest-2',
              displayName: '参加者2',
              isOwner: false,
            ),
          ]),
        ),
      );
      await tester.pump();

      expect(find.text('参加者 2人'), findsOneWidget);
      expect(find.text('テストプレイヤー'), findsOneWidget);
      expect(find.text('参加者2'), findsOneWidget);
      expect(find.text('空席（クリックして参加）'), findsNWidgets(4));
    });

    testWidgets('5人以上の参加者も一覧にすべて表示する', (tester) async {
      await tester.pumpWidget(
        buildLobby(
          membersStream: Stream.value(const [
            TableMember(uid: 'owner-1', displayName: 'A', isOwner: true),
            TableMember(uid: 'b', displayName: 'B', isOwner: false),
            TableMember(uid: 'c', displayName: 'C', isOwner: false),
            TableMember(uid: 'd', displayName: 'D', isOwner: false),
            TableMember(uid: 'e', displayName: 'E', isOwner: false),
          ]),
        ),
      );
      await tester.pump();

      expect(find.text('参加者 5人'), findsOneWidget);
      for (final name in ['A', 'B', 'C', 'D', 'E']) {
        expect(find.text(name), findsOneWidget);
      }
    });

    testWidgets('Firestoreの卓状態が対局中になると画面遷移する', (tester) async {
      // 対局開始ボタンが画面内に収まるサイズでテストする。
      tester.view.physicalSize = const Size(900, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final statusController = StreamController<String>.broadcast();
      addTearDown(statusController.close);
      final repository = MockTableRepository();
      when(repository.watchGameState('table-123')).thenAnswer((_) => Stream.value(
        const GameState(
          round: GameRound(wind: 'east', number: 1, honba: 0, seq: 1),
          kyotakuSticks: 0,
          players: {},
        ),
      ));

      await tester.pumpWidget(
        buildLobby(
          membersStream: Stream.value(const [
            TableMember(uid: 'owner-1', displayName: 'プレイヤーA', isOwner: true),
            TableMember(uid: 'guest-2', displayName: 'プレイヤーB', isOwner: false),
            TableMember(uid: 'guest-3', displayName: 'プレイヤーC', isOwner: false),
            TableMember(uid: 'guest-4', displayName: 'プレイヤーD', isOwner: false),
          ]),
          seatsStream: Stream.value(const {
            '東': 'owner-1',
            '南': 'guest-2',
            '西': 'guest-3',
            '北': 'guest-4',
          }),
          statusStream: statusController.stream,
          repository: repository,
        ),
      );
      await tester.pump();

      statusController.add('playing');
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.text('対局中'), findsOneWidget);
      expect(find.text('プレイヤーA'), findsOneWidget);
      expect(find.text('プレイヤーD'), findsOneWidget);
      verify(repository.watchGameState('table-123')).called(1);
    });

    testWidgets('対局開始ボタンで共有状態の更新処理を呼び出す', (tester) async {
      var called = false;
      await tester.pumpWidget(
        buildLobby(
          membersStream: Stream.value(const [
            TableMember(uid: 'owner-1', displayName: 'プレイヤーA', isOwner: true),
            TableMember(uid: 'guest-2', displayName: 'プレイヤーB', isOwner: false),
            TableMember(uid: 'guest-3', displayName: 'プレイヤーC', isOwner: false),
            TableMember(uid: 'guest-4', displayName: 'プレイヤーD', isOwner: false),
          ]),
          seatsStream: Stream.value(const {
            '東': 'owner-1',
            '南': 'guest-2',
            '西': 'guest-3',
            '北': 'guest-4',
          }),
          startGame: () async { called = true; },
        ),
      );
      await tester.pump();

      final startButton = find.widgetWithText(FilledButton, '対局を開始する');
      await tester.ensureVisible(startButton);
      await tester.tap(startButton);
      await tester.pump();

      expect(called, isTrue);
    });

    testWidgets('三人麻雀では座席を3つだけ表示する', (tester) async {
      await tester.pumpWidget(buildLobby(playerCount: 3));

      expect(find.text('参加者 1人'), findsOneWidget);
      expect(find.text('東'), findsOneWidget);
      expect(find.text('南'), findsOneWidget);
      expect(find.text('西'), findsOneWidget);
      expect(find.text('北'), findsNothing);
      expect(find.text('空席（クリックして参加）'), findsNWidgets(3));
    });

    testWidgets('座席をクリックすると自分をその方角へ割り当てる', (tester) async {
      String? selectedWind;
      await tester.pumpWidget(
        buildLobby(assignSeat: (wind) async {
          selectedWind = wind;
        }),
      );

      final seat = find.text('空席（クリックして参加）').first;
      await tester.ensureVisible(seat);
      await tester.tap(seat);
      await tester.pump();

      expect(selectedWind, '東');
    });

    testWidgets('他の人が座っている席をクリックして交代できる', (tester) async {
      String? selectedWind;
      await tester.pumpWidget(
        buildLobby(
          membersStream: Stream.value(const [
            TableMember(uid: 'owner-1', displayName: 'テストプレイヤー', isOwner: true),
            TableMember(uid: 'guest-2', displayName: '参加者2', isOwner: false),
          ]),
          seatsStream: Stream.value(const {
            '東': 'guest-2',
            '南': null,
            '西': null,
            '北': null,
          }),
          assignSeat: (wind) async {
            selectedWind = wind;
          },
        ),
      );
      await tester.pump();

      final occupiedSeat = find.widgetWithText(InkWell, '参加者2');
      await tester.ensureVisible(occupiedSeat);
      await tester.tap(occupiedSeat);
      await tester.pump();

      expect(selectedWind, '東');
    });

    testWidgets('起家・場決めボタンで座席をランダム化する処理を呼び出す', (tester) async {
      var called = false;
      await tester.pumpWidget(
        buildLobby(
          seatsStream: Stream.value(const {
            '東': 'owner-1',
            '南': 'guest-2',
            '西': 'guest-3',
            '北': 'guest-4',
          }),
          randomizeSeats: () async { called = true; },
        ),
      );
      await tester.pump();
      final button = find.widgetWithText(OutlinedButton, '起家・場決め');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();
      expect(called, isTrue);
    });

    testWidgets('起家決めボタンで起家選択処理を呼び出す', (tester) async {
      var called = false;
      await tester.pumpWidget(
        buildLobby(
          seatsStream: Stream.value(const {
            '東': 'owner-1',
            '南': 'guest-2',
            '西': 'guest-3',
            '北': 'guest-4',
          }),
          chooseDealer: () async { called = true; },
        ),
      );
      await tester.pump();
      final button = find.widgetWithText(OutlinedButton, '起家決め');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();
      expect(called, isTrue);
    });

    testWidgets('自分が対局者でない場合は起家決めボタンを無効にする', (tester) async {
      await tester.pumpWidget(
        buildLobby(
          seatsStream: Stream.value(const {
            '東': 'guest-2',
            '南': null,
            '西': null,
            '北': null,
          }),
        ),
      );
      await tester.pump();
      final button = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, '起家決め'),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('参加者が揃うまでは対局開始ボタンを無効にする',
        (tester) async {
      await tester.pumpWidget(buildLobby());

      final startButton = tester.widget<FilledButton>(
        find.widgetWithText(
          FilledButton,
          '参加者が揃うと対局を開始できます',
        ),
      );

      expect(startButton.onPressed, isNull);
    });

    testWidgets('退出ボタンで前の画面に戻る', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => TableLobbyPage(
                          tableId: 'table-123',
                          tableName: 'テスト卓',
                          playerCount: 4,
                          ownerName: 'テストプレイヤー',
                          currentUserUid: 'owner-1',
                          repository: MockTableRepository(),
                          statusStream: Stream<String>.value('waiting'),
                          seatsStream: Stream.value(const {'東': null, '南': null, '西': null, '北': null}).asBroadcastStream(),
                          membersStream: Stream.value(const [
                            TableMember(
                              uid: 'owner-1',
                              displayName: 'テストプレイヤー',
                              isOwner: true,
                            ),
                          ]).asBroadcastStream(),
                          settings: {},
                        ),
                      ),
                    );
                  },
                  child: const Text('ロビーを開く'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('ロビーを開く'));
      await tester.pumpAndSettle();
      expect(find.text('対局開始待ち'), findsOneWidget);

      final exitButton = find.text('ロビーから退出してホームに戻る');
      await tester.ensureVisible(exitButton);
      await tester.tap(exitButton);
      await tester.pumpAndSettle();

      expect(find.text('ロビーを開く'), findsOneWidget);
      expect(find.text('対局開始待ち'), findsNothing);
    });

    testWidgets('対局履歴をプレイヤー別の一覧で表示し、合計を固定表示する', (tester) async {
      final repository = MockTableRepository();
      when(repository.watchStatus('table-123'))
          .thenAnswer((_) => Stream.value('waiting'));
      when(repository.watchGameResults('table-123')).thenAnswer((_) => Stream.value([
            GameResultRecord(
              id: 'game-2',
              completedAt: null,
              players: const {
                'a': GameResultPlayer(displayName: 'プレイヤー1', score: 25100, rank: 1, point: 100),
                'b': GameResultPlayer(displayName: 'プレイヤー2', score: 25050, rank: 2, point: 50),
                'c': GameResultPlayer(displayName: 'プレイヤー3', score: 24950, rank: 3, point: -50),
                'd': GameResultPlayer(displayName: 'プレイヤー4', score: 24900, rank: 4, point: -100),
              },
            ),
            GameResultRecord(
              id: 'game-1',
              completedAt: null,
              players: const {
                'a': GameResultPlayer(displayName: 'プレイヤー1', score: 25050, rank: 1, point: 50),
                'b': GameResultPlayer(displayName: 'プレイヤー2', score: 25025, rank: 2, point: 25),
                'c': GameResultPlayer(displayName: 'プレイヤー3', score: 24975, rank: 3, point: -25),
                'd': GameResultPlayer(displayName: 'プレイヤー4', score: 24950, rank: 4, point: -50),
              },
            ),
          ]));

      await tester.pumpWidget(buildLobby(repository: repository));
      await tester.pump();

      expect(find.text('プレイヤー1'), findsOneWidget);
      expect(find.text('プレイヤー2'), findsOneWidget);
      expect(find.text('プレイヤー3'), findsOneWidget);
      expect(find.text('プレイヤー4'), findsOneWidget);
      expect(find.text('合計'), findsOneWidget);
      expect(find.text('150'), findsOneWidget);
      expect(find.text('75'), findsOneWidget);
      expect(find.text('-75'), findsOneWidget);
      expect(find.text('-150'), findsOneWidget);
      expect(find.text('第2戦'), findsOneWidget);
      expect(find.text('第1戦'), findsOneWidget);
      expect(find.text('修正'), findsNWidgets(2));
    });

    testWidgets('ゲーム一覧を表示し、ゲーム作成ボタンで新しいゲーム待機ロビーへ遷移する', (tester) async {
      final repository = MockTableRepository();
      final gameInfo = GameInfo(
        id: 'game-new',
        tableId: 'table-123',
        tableName: 'テスト卓',
        playerCount: 3,
        settings: const {
          'startingPoints': 35000,
          'returnPoints': 40000,
          'uma': [20, 0, -20],
          'honbaPoints': 300,
          'allowNegativePoints': true,
          'rounding': 'round',
        },
        status: 'waiting',
        seats: const {
          'east': 'owner-1',
          'south': null,
          'west': null,
          'north': null,
        },
        state: const {},
      );
      when(repository.watchGames('table-123')).thenAnswer(
        (_) => Stream.value([gameInfo]),
      );
      when(repository.createGame('table-123'))
          .thenAnswer((_) async => 'game-new');
      when(repository.watchGame('table-123', 'game-new'))
          .thenAnswer((_) => Stream.value(gameInfo));
      when(repository.watchMembers('table-123')).thenAnswer(
        (_) => Stream.value(const [
          TableMember(uid: 'owner-1', displayName: 'テストプレイヤー', isOwner: true),
        ]),
      );

      await tester.pumpWidget(buildLobby(repository: repository));
      await tester.pump();

      expect(find.text('ゲーム一覧'), findsOneWidget);
      expect(find.text('3人麻雀 ・ 35,000点持ち'), findsOneWidget);
      expect(find.text('1/3人'), findsOneWidget);

      await tester.tap(find.text('ゲームを作成'));
      await tester.pumpAndSettle();

      verify(repository.createGame('table-123')).called(1);
      expect(find.text('ゲーム待機ロビー'), findsOneWidget);
      expect(find.text('game-new'), findsOneWidget);
      expect(find.text('3人麻雀 ・ 35,000点持ち ・ 40,000点返し'), findsOneWidget);
    });

    testWidgets('ゲーム待機ロビーで参加・退出・開始をgameId単位で呼び出す', (tester) async {
      final repository = MockTableRepository();
      final gameInfo = GameInfo(
        id: 'game-456',
        tableId: 'table-123',
        tableName: 'テスト卓',
        playerCount: 3,
        settings: const {
          'startingPoints': 35000,
          'returnPoints': 40000,
          'uma': [20, 0, -20],
          'honbaPoints': 300,
          'allowNegativePoints': true,
          'rounding': 'round',
        },
        status: 'waiting',
        seats: const {
          'east': 'owner-1',
          'south': 'guest-2',
          'west': 'guest-3',
          'north': null,
        },
        state: const {},
      );
      when(repository.watchGame('table-123', 'game-456'))
          .thenAnswer((_) => Stream.value(gameInfo));
      when(repository.watchSeats('table-123', gameId: 'game-456')).thenAnswer(
        (_) => Stream.value(gameInfo.windSeats),
      );
      when(repository.watchStatus('table-123', gameId: 'game-456'))
          .thenAnswer((_) => Stream.value('waiting'));
      when(repository.watchMembers('table-123')).thenAnswer(
        (_) => Stream.value(const [
          TableMember(uid: 'owner-1', displayName: 'プレイヤーA', isOwner: true),
          TableMember(uid: 'guest-2', displayName: 'プレイヤーB', isOwner: false),
          TableMember(uid: 'guest-3', displayName: 'プレイヤーC', isOwner: false),
        ]),
      );
      when(repository.joinGame('table-123', 'game-456', '東'))
          .thenAnswer((_) async {});
      when(repository.leaveGame('table-123', 'game-456'))
          .thenAnswer((_) async {});
      when(repository.startGame('table-123', gameId: 'game-456'))
          .thenAnswer((_) async {});

      await tester.pumpWidget(
        MaterialApp(
          home: TableLobbyPage(
            tableId: 'table-123',
            gameId: 'game-456',
            tableName: 'テスト卓',
            playerCount: 4,
            settings: const {'startingPoints': 25000},
            ownerName: 'プレイヤーA',
            currentUserUid: 'owner-1',
            repository: repository,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('ゲームID'), findsOneWidget);
      expect(find.text('game-456'), findsOneWidget);
      expect(find.text('3人麻雀 ・ 35,000点持ち ・ 40,000点返し'), findsOneWidget);
      expect(find.text('北'), findsNothing);

      final seat = find.widgetWithText(InkWell, 'プレイヤーA');
      await tester.ensureVisible(seat);
      await tester.pumpAndSettle();
      await tester.tap(seat);
      await tester.pump();
      verify(repository.joinGame('table-123', 'game-456', '東')).called(1);

      final leaveButton = find.widgetWithText(OutlinedButton, 'このゲームから退出');
      await tester.ensureVisible(leaveButton);
      await tester.tap(leaveButton);
      await tester.pump();
      verify(repository.leaveGame('table-123', 'game-456')).called(1);

      final startButton = find.widgetWithText(FilledButton, '対局を開始する');
      await tester.ensureVisible(startButton);
      await tester.tap(startButton);
      await tester.pump();
      verify(repository.startGame('table-123', gameId: 'game-456')).called(1);
    });
  });
}
