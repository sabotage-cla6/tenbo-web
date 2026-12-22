// MockitoのMock基底クラスが持つ内部フィールドに関する警告を抑制する。
// ignore_for_file: must_be_immutable

import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:tenbo_web/game_info.dart';
import 'package:tenbo_web/table_repository.dart';

class MockTableAuth extends Mock implements TableAuth {}

class MockTableStore extends Mock implements TableStore {
  @override
  Future<String> addTable(
    Map<String, dynamic>? data, {
    String? ownerUid,
    String? ownerName,
  }) =>
      super.noSuchMethod(
        Invocation.method(#addTable, [data], {
          #ownerUid: ownerUid,
          #ownerName: ownerName,
        }),
        returnValue: Future<String>.value(''),
      ) as Future<String>;

  @override
  Future<String?> findWaitingGameId(String? tableId) =>
      super.noSuchMethod(
        Invocation.method(#findWaitingGameId, [tableId]),
        returnValue: Future<String?>.value(null),
      ) as Future<String?>;

  @override
  Future<TableInfo?> findWaitingTableById(String? tableId) =>
      super.noSuchMethod(
        Invocation.method(#findWaitingTableById, [tableId]),
        returnValue: Future<TableInfo?>.value(null),
      ) as Future<TableInfo?>;

  @override
  Future<TableInfo?> findPlayingTableForUser(String? uid) =>
      super.noSuchMethod(
        Invocation.method(#findPlayingTableForUser, [uid]),
        returnValue: Future<TableInfo?>.value(null),
      ) as Future<TableInfo?>;

  @override
  Future<void> joinWaitingTable(
    String? tableId, {
    String? uid,
    String? displayName,
  }) =>
      super.noSuchMethod(
        Invocation.method(#joinWaitingTable, [tableId], {
          #uid: uid,
          #displayName: displayName,
        }),
        returnValue: Future<void>.value(),
      ) as Future<void>;

  @override
  Future<String> createGame(String? tableId, String? uid) =>
      super.noSuchMethod(
        Invocation.method(#createGame, [tableId, uid]),
        returnValue: Future<String>.value('game-123'),
      ) as Future<String>;

  @override
  Stream<List<GameInfo>> watchGames(String? tableId) =>
      super.noSuchMethod(
        Invocation.method(#watchGames, [tableId]),
        returnValue: const Stream<List<GameInfo>>.empty(),
      ) as Stream<List<GameInfo>>;

  @override
  Stream<GameInfo?> watchGame(String? tableId, String? gameId) =>
      super.noSuchMethod(
        Invocation.method(#watchGame, [tableId, gameId]),
        returnValue: const Stream<GameInfo?>.empty(),
      ) as Stream<GameInfo?>;

  @override
  Future<void> joinGame(
    String? tableId,
    String? gameId,
    String? wind,
    String? uid,
  ) =>
      super.noSuchMethod(
        Invocation.method(#joinGame, [tableId, gameId, wind, uid]),
        returnValue: Future<void>.value(),
      ) as Future<void>;

  @override
  Future<void> leaveGame(String? tableId, String? gameId, String? uid) =>
      super.noSuchMethod(
        Invocation.method(#leaveGame, [tableId, gameId, uid]),
        returnValue: Future<void>.value(),
      ) as Future<void>;

  @override
  Stream<List<TableMember>> watchMembers(String? tableId) =>
      super.noSuchMethod(
        Invocation.method(#watchMembers, [tableId]),
        returnValue: const Stream<List<TableMember>>.empty(),
      ) as Stream<List<TableMember>>;

  @override
  Stream<Map<String, String?>> watchSeats(String? tableId, {String? gameId}) =>
      super.noSuchMethod(
        Invocation.method(#watchSeats, [tableId], gameId == null ? {} : {#gameId: gameId}),
        returnValue: const Stream<Map<String, String?>>.empty(),
      ) as Stream<Map<String, String?>>;

  @override
  Stream<String> watchStatus(String? tableId, {String? gameId}) =>
      super.noSuchMethod(
        Invocation.method(#watchStatus, [tableId], gameId == null ? {} : {#gameId: gameId}),
        returnValue: const Stream<String>.empty(),
      ) as Stream<String>;

  @override
  Stream<GameState> watchGameState(String? tableId, {String? gameId}) =>
      super.noSuchMethod(
        Invocation.method(#watchGameState, [tableId], gameId == null ? {} : {#gameId: gameId}),
        returnValue: const Stream<GameState>.empty(),
      ) as Stream<GameState>;

  @override
  Future<void> createScoreRequest(
    String? tableId,
    String? winnerUid,
    Map<String, int>? payments,
    bool? isTsumo,
    int? kyotakuAmount, {
    String? gameId,
  }) =>
      super.noSuchMethod(
        Invocation.method(
          #createScoreRequest,
          [tableId, winnerUid, payments, isTsumo, kyotakuAmount],
          gameId == null ? {} : {#gameId: gameId},
        ),
        returnValue: Future<void>.value(),
      ) as Future<void>;

  @override
  Future<void> cancelScoreRequest(
    String? tableId,
    String? winnerUid, {
    String? gameId,
  }) =>
      super.noSuchMethod(
        Invocation.method(
          #cancelScoreRequest,
          [tableId, winnerUid],
          gameId == null ? {} : {#gameId: gameId},
        ),
        returnValue: Future<void>.value(),
      ) as Future<void>;

  @override
  Future<void> confirmScorePayment(
    String? tableId,
    String? payerUid, {
    String? gameId,
  }) =>
      super.noSuchMethod(
        Invocation.method(
          #confirmScorePayment,
          [tableId, payerUid],
          gameId == null ? {} : {#gameId: gameId},
        ),
        returnValue: Future<void>.value(),
      ) as Future<void>;

  @override
  Future<void> advanceRound(String? tableId, String? uid, {String? gameId}) =>
      super.noSuchMethod(
        Invocation.method(#advanceRound, [tableId, uid], gameId == null ? {} : {#gameId: gameId}),
        returnValue: Future<void>.value(),
      ) as Future<void>;

  @override
  Future<void> settleGame(String? tableId, String? uid, {String? gameId}) =>
      super.noSuchMethod(
        Invocation.method(#settleGame, [tableId, uid], gameId == null ? {} : {#gameId: gameId}),
        returnValue: Future<void>.value(),
      ) as Future<void>;

  @override
  Future<void> toggleRiichi(String? tableId, String? uid, {String? gameId}) =>
      super.noSuchMethod(
        Invocation.method(#toggleRiichi, [tableId, uid], gameId == null ? {} : {#gameId: gameId}),
        returnValue: Future<void>.value(),
      ) as Future<void>;

  @override
  Stream<List<GameResultRecord>> watchGameResults(String? tableId) =>
      super.noSuchMethod(
        Invocation.method(#watchGameResults, [tableId]),
        returnValue: const Stream<List<GameResultRecord>>.empty(),
      ) as Stream<List<GameResultRecord>>;

  @override
  Future<void> returnToLobby(String? tableId, String? uid) =>
      super.noSuchMethod(
        Invocation.method(#returnToLobby, [tableId, uid]),
        returnValue: Future<void>.value(),
      ) as Future<void>;

  @override
  Future<void> startGame(String? tableId, String? uid, {String? gameId}) =>
      super.noSuchMethod(
        Invocation.method(#startGame, [tableId, uid], gameId == null ? {} : {#gameId: gameId}),
        returnValue: Future<void>.value(),
      ) as Future<void>;

  @override
  Future<void> randomizeSeats(
    String? tableId,
    int? playerCount,
    String? uid, {
    String? gameId,
  }) =>
      super.noSuchMethod(
        Invocation.method(
          #randomizeSeats,
          [tableId, playerCount, uid],
          gameId == null ? {} : {#gameId: gameId},
        ),
        returnValue: Future<void>.value(),
      ) as Future<void>;

  @override
  Future<void> chooseDealer(
    String? tableId,
    int? playerCount,
    String? uid, {
    String? gameId,
  }) =>
      super.noSuchMethod(
        Invocation.method(
          #chooseDealer,
          [tableId, playerCount, uid],
          gameId == null ? {} : {#gameId: gameId},
        ),
        returnValue: Future<void>.value(),
      ) as Future<void>;

  @override
  Future<void> assignSeat(String? tableId, String? wind, String? uid) =>
      super.noSuchMethod(
        Invocation.method(#assignSeat, [tableId, wind, uid]),
        returnValue: Future<void>.value(),
      ) as Future<void>;

}

void main() {
  group('GameState.fromMap', () {
    test('完了した対局の状態を読み込む', () {
      final state = GameState.fromMap({
        'status': 'completed',
        'round': {'wind': 'south', 'number': 4, 'honba': 0, 'seq': 1},
        'kyotakuSticks': 0,
        'players': const {},
      });

      expect(state.isCompleted, isTrue);
    });

    test('局・本場・seq・供託・プレイヤー状態を読み込む', () {
      final state = GameState.fromMap({
        'round': {'wind': 'south', 'number': 2, 'honba': 1, 'seq': 3},
        'kyotakuSticks': 2,
        'players': {
          'user-123': {'score': 24000, 'isRiichi': true},
        },
      });

      expect(state.round.wind, 'south');
      expect(state.round.number, 2);
      expect(state.round.honba, 1);
      expect(state.round.seq, 3);
      expect(state.kyotakuSticks, 2);
      expect(state.players['user-123']?.score, 24000);
      expect(state.players['user-123']?.isRiichi, isTrue);
    });
  });

  group('GameResultRecord.fromDocument', () {
    test('Gameサブコレクションの結果を読み込む', () {
      final record = GameResultRecord.fromDocument('game-1', {
        'tableName': '金曜夜セット麻雀',
        'kyotakuSticks': 1,
        'completedAt': DateTime(2026, 12, 3),
        'players': {
          'east': {
            'displayName': '東プレイヤー',
            'score': 40000,
            'rank': 1,
            'point': 60,
          },
          'south': {
            'displayName': '南プレイヤー',
            'score': 20000,
            'rank': 2,
            'point': -20,
          },
        },
      });

      expect(record.id, 'game-1');
      expect(record.tableName, '金曜夜セット麻雀');
      expect(record.kyotakuSticks, 1);
      expect(record.players['east']?.displayName, '東プレイヤー');
      expect(record.players['east']?.score, 40000);
      expect(record.players['east']?.rank, 1);
      expect(record.players['east']?.point, 60);
      expect(record.completedAt, DateTime(2026, 12, 3));
    });
  });

  late MockTableAuth auth;
  late MockTableStore store;
  late TableRepository repository;

  setUp(() {
    auth = MockTableAuth();
    store = MockTableStore();
    repository = TableRepository(auth: auth, store: store);

    when(auth.currentUser).thenReturn(
      const TableUser(
        uid: 'user-123',
        displayName: '  テストユーザー  ',
        email: 'test@example.com',
      ),
    );
    when(store.addTable(
      any,
      ownerUid: anyNamed('ownerUid'),
      ownerName: anyNamed('ownerName'),
    )).thenAnswer((_) async => 'table-123');
    when(store.joinWaitingTable(
      any,
      uid: anyNamed('uid'),
      displayName: anyNamed('displayName'),
    )).thenAnswer((_) async {});
    when(store.assignSeat(any, any, any)).thenAnswer((_) async {});
    when(store.joinGame(any, any, any, any)).thenAnswer((_) async {});
    when(store.leaveGame(any, any, any)).thenAnswer((_) async {});
    when(store.startGame(any, any, gameId: anyNamed('gameId')))
        .thenAnswer((_) async {});
    when(store.toggleRiichi(any, any, gameId: anyNamed('gameId')))
        .thenAnswer((_) async {});
    when(store.randomizeSeats(any, any, any, gameId: anyNamed('gameId')))
        .thenAnswer((_) async {});
    when(store.chooseDealer(any, any, any, gameId: anyNamed('gameId')))
        .thenAnswer((_) async {});
    when(store.advanceRound(any, any, gameId: anyNamed('gameId')))
        .thenAnswer((_) async {});
    when(store.settleGame(any, any, gameId: anyNamed('gameId')))
        .thenAnswer((_) async {});
    when(store.createScoreRequest(
      any,
      any,
      any,
      any,
      any,
      gameId: anyNamed('gameId'),
    )).thenAnswer((_) async {});
    when(store.cancelScoreRequest(any, any, gameId: anyNamed('gameId')))
        .thenAnswer((_) async {});
    when(store.confirmScorePayment(any, any, gameId: anyNamed('gameId')))
        .thenAnswer((_) async {});
  });

  group('TableRepository games', () {
    test('ログイン済みユーザーは卓にゲームを作成できる', () async {
      when(store.createGame('table-123', 'user-123'))
          .thenAnswer((_) async => 'game-123');

      final gameId = await repository.createGame('table-123');

      expect(gameId, 'game-123');
      verify(store.createGame('table-123', 'user-123')).called(1);
    });

    test('未ログインならゲームを作成できない', () async {
      when(auth.currentUser).thenReturn(null);

      await expectLater(
        repository.createGame('table-123'),
        throwsA(isA<StateError>()),
      );

      verifyNever(store.createGame(any, any));
    });

    test('ゲーム一覧をストアから購読する', () {
      final games = Stream<List<GameInfo>>.value(const []);

      when(store.watchGames('table-123')).thenAnswer((_) => games);

      expect(repository.watchGames('table-123'), same(games));
      verify(store.watchGames('table-123')).called(1);
    });

    test('未ログインならゲーム一覧を購読できない', () {
      when(auth.currentUser).thenReturn(null);

      expect(
        repository.watchGames('table-123'),
        emitsError(isA<StateError>()),
      );
      verifyNever(store.watchGames(any));
    });

    test('単一ゲームをストアから購読する', () {
      final game = Stream<GameInfo?>.value(null);
      when(store.watchGame('table-123', 'game-123')).thenAnswer((_) => game);

      expect(repository.watchGame('table-123', 'game-123'), same(game));
      verify(store.watchGame('table-123', 'game-123')).called(1);
    });

    test('ログイン済みユーザーはゲームに参加・退出できる', () async {
      await repository.joinGame('table-123', 'game-123', '東');
      verify(store.joinGame('table-123', 'game-123', '東', 'user-123')).called(1);

      await repository.leaveGame('table-123', 'game-123');
      verify(store.leaveGame('table-123', 'game-123', 'user-123')).called(1);
    });

    test('未ログインならゲームに参加・退出できない', () async {
      when(auth.currentUser).thenReturn(null);

      await expectLater(
        repository.joinGame('table-123', 'game-123', '東'),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        repository.leaveGame('table-123', 'game-123'),
        throwsA(isA<StateError>()),
      );
      verifyNever(store.joinGame(any, any, any, any));
      verifyNever(store.leaveGame(any, any, any));
    });

    test('gameId指定で対局操作をStoreへ依頼する', () async {
      final stateStream = Stream<GameState>.empty();
      when(store.watchGameState('table-123', gameId: 'game-123'))
          .thenAnswer((_) => stateStream);

      expect(
        repository.watchGameState('table-123', gameId: 'game-123'),
        same(stateStream),
      );
      await repository.randomizeSeats('table-123', 4, gameId: 'game-123');
      await repository.chooseDealer('table-123', 4, gameId: 'game-123');
      await repository.startGame('table-123', gameId: 'game-123');
      await repository.toggleRiichi('table-123', gameId: 'game-123');
      await repository.createScoreRequest(
        'table-123',
        gameId: 'game-123',
        winnerUid: 'user-123',
        payments: const {'other': 8000},
        isTsumo: false,
        kyotakuAmount: 1000,
      );
      await repository.cancelScoreRequest('table-123', gameId: 'game-123');
      await repository.confirmScorePayment('table-123', gameId: 'game-123');
      await repository.advanceRound('table-123', gameId: 'game-123');
      await repository.settleGame('table-123', gameId: 'game-123');

      verify(store.randomizeSeats('table-123', 4, 'user-123', gameId: 'game-123')).called(1);
      verify(store.chooseDealer('table-123', 4, 'user-123', gameId: 'game-123')).called(1);
      verify(store.startGame('table-123', 'user-123', gameId: 'game-123')).called(1);
      verify(store.toggleRiichi('table-123', 'user-123', gameId: 'game-123')).called(1);
      verify(store.createScoreRequest(
        'table-123',
        'user-123',
        const {'other': 8000},
        false,
        1000,
        gameId: 'game-123',
      )).called(1);
      verify(store.cancelScoreRequest('table-123', 'user-123', gameId: 'game-123')).called(1);
      verify(store.confirmScorePayment('table-123', 'user-123', gameId: 'game-123')).called(1);
      verify(store.advanceRound('table-123', 'user-123', gameId: 'game-123')).called(1);
      verify(store.settleGame('table-123', 'user-123', gameId: 'game-123')).called(1);
    });
  });

  group('TableRepository.createTable', () {
    test('ログイン済みなら卓情報とオーナー情報を保存して卓IDを返す', () async {
      final tableId = await repository.createTable(
        name: '  テスト卓  ',
        playerCount: 4,
        settings: {'startingPoints': 25000, 'allowNegativePoints': true},
      );

      expect(tableId, 'table-123');
      final savedData = verify(store.addTable(
        captureAny,
        ownerUid: 'user-123',
        ownerName: 'テストユーザー',
      )).captured.single as Map<String, dynamic>;
      expect(savedData['name'], 'テスト卓');
      expect(savedData['ownerUid'], 'user-123');
      expect(savedData['ownerName'], 'テストユーザー');
      expect(savedData['playerCount'], 4);
      expect(savedData['memberCount'], 1);
      expect(savedData['seats'], {
        'east': null,
        'south': null,
        'west': null,
        'north': null,
      });
      expect(savedData['status'], 'waiting');
      expect(savedData['settings'], {
        'startingPoints': 25000,
        'allowNegativePoints': true,
      });
      expect(savedData['createdAt'], isNotNull);
      expect(savedData['updatedAt'], isNotNull);
    });

    test('表示名が空ならメールアドレスをownerNameに使う', () async {
      when(auth.currentUser).thenReturn(
        const TableUser(
          uid: 'user-123',
          displayName: '   ',
          email: 'test@example.com',
        ),
      );

      await repository.createTable(
        name: 'テスト卓',
        playerCount: 3,
        settings: const {},
      );

      verify(store.addTable(
        any,
        ownerUid: 'user-123',
        ownerName: 'test@example.com',
      )).called(1);
    });

    test('未ログインなら保存処理を呼び出さない', () async {
      when(auth.currentUser).thenReturn(null);

      await expectLater(
        repository.createTable(
          name: 'テスト卓',
          playerCount: 4,
          settings: const {},
        ),
        throwsA(isA<StateError>()),
      );

      verifyNever(store.addTable(
        any,
        ownerUid: anyNamed('ownerUid'),
        ownerName: anyNamed('ownerName'),
      ));
    });

    test('保存に失敗したら例外を呼び出し元へ伝える', () async {
      when(store.addTable(
        any,
        ownerUid: 'user-123',
        ownerName: 'テストユーザー',
      )).thenThrow(Exception('Firestore error'));

      await expectLater(
        repository.createTable(
          name: 'テスト卓',
          playerCount: 4,
          settings: const {},
        ),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('TableRepository.findWaitingTableById', () {
    test('卓IDの前後の空白を除去して参加可能な卓を検索する', () async {
      const table = TableInfo(
        id: 'table-123',
        name: 'テスト卓',
        ownerName: '作成者',
        playerCount: 4,
        settings: {'startingPoints': 25000},
      );
      when(store.findWaitingTableById('table-123'))
          .thenAnswer((_) async => table);

      final result =
          await repository.findWaitingTableById('  table-123  ');

      expect(result, table);
      verify(store.findWaitingTableById('table-123')).called(1);
    });

    test('未ログインなら卓検索を行わない', () async {
      when(auth.currentUser).thenReturn(null);

      await expectLater(
        repository.findWaitingTableById('table-123'),
        throwsA(isA<StateError>()),
      );

      verifyNever(store.findWaitingTableById('table-123'));
    });

    test('卓IDが空なら検索せずArgumentErrorになる', () async {
      await expectLater(
        repository.findWaitingTableById('   '),
        throwsA(isA<ArgumentError>()),
      );

      verifyNever(store.findWaitingTableById(''));
    });
  });

  group('TableRepository.findPlayingTableForCurrentUser', () {
    test('ログイン中のユーザーIDで対局中の卓を検索する', () async {
      const table = TableInfo(
        id: 'table-playing',
        name: '対局中の卓',
        ownerName: 'オーナー',
        playerCount: 4,
        settings: {'startingPoints': 25000},
      );
      when(store.findPlayingTableForUser('user-123'))
          .thenAnswer((_) async => table);

      final result = await repository.findPlayingTableForCurrentUser();

      expect(result, table);
      verify(store.findPlayingTableForUser('user-123')).called(1);
    });

    test('未ログインなら卓検索を行わない', () async {
      when(auth.currentUser).thenReturn(null);

      await expectLater(
        repository.findPlayingTableForCurrentUser(),
        throwsA(isA<StateError>()),
      );

      verifyNever(store.findPlayingTableForUser(any));
    });
  });

  group('TableRepository.joinWaitingTable', () {
    test('ログイン中のユーザー情報を参加者として登録する', () async {
      await repository.joinWaitingTable('  table-123  ');

      verify(store.joinWaitingTable(
        'table-123',
        uid: 'user-123',
        displayName: 'テストユーザー',
      )).called(1);
    });

    test('表示名がなければメールアドレスを参加者名に使う', () async {
      when(auth.currentUser).thenReturn(
        const TableUser(uid: 'guest-1', email: 'guest@example.com'),
      );

      await repository.joinWaitingTable('table-123');

      verify(store.joinWaitingTable(
        'table-123',
        uid: 'guest-1',
        displayName: 'guest@example.com',
      )).called(1);
    });

    test('未ログインなら参加者登録を行わない', () async {
      when(auth.currentUser).thenReturn(null);

      await expectLater(
        repository.joinWaitingTable('table-123'),
        throwsA(isA<StateError>()),
      );

      verifyNever(store.joinWaitingTable(
        'table-123',
        uid: anyNamed('uid'),
        displayName: anyNamed('displayName'),
      ));
    });
  });


  group('TableRepository.startGame', () {
    test('ログイン中の対局者として卓の開始をStoreへ依頼する', () async {
      await repository.startGame('table-123');
      verify(store.startGame('table-123', 'user-123')).called(1);
    });

    test('未ログインなら卓の開始を依頼しない', () async {
      when(auth.currentUser).thenReturn(null);
      await expectLater(
        repository.startGame('table-123'),
        throwsA(isA<StateError>()),
      );
      verifyNever(store.startGame(any, any));
    });
  });

  group('TableRepository.toggleRiichi', () {
    test('ログイン中のユーザーとしてリーチをStoreへ依頼する', () async {
      await repository.toggleRiichi('table-123');
      verify(store.toggleRiichi('table-123', 'user-123')).called(1);
    });
    test('未ログインならリーチを依頼しない', () async {
      when(auth.currentUser).thenReturn(null);
      await expectLater(repository.toggleRiichi('table-123'), throwsA(isA<StateError>()));
      verifyNever(store.toggleRiichi(any, any));
    });
  });
  group('TableRepository.assignSeat', () {
    test('ログイン中のユーザーを指定した座席へ割り当てる', () async {
      await repository.assignSeat('table-123', '北');

      verify(store.assignSeat('table-123', '北', 'user-123')).called(1);
    });

    test('未ログインなら座席を変更しない', () async {
      when(auth.currentUser).thenReturn(null);

      await expectLater(
        repository.assignSeat('table-123', '東'),
        throwsA(isA<StateError>()),
      );

      verifyNever(store.assignSeat(any, any, any));
    });
  });

  group('TableRepository起家決め', () {
    test('起家・場決めをログイン中ユーザーとしてStoreへ依頼する', () async {
      await repository.randomizeSeats('table-123', 4);
      verify(store.randomizeSeats('table-123', 4, 'user-123')).called(1);
    });

    test('起家決めをログイン中ユーザーとしてStoreへ依頼する', () async {
      await repository.chooseDealer('table-123', 3);
      verify(store.chooseDealer('table-123', 3, 'user-123')).called(1);
    });

    test('未ログインなら起家決めを依頼しない', () async {
      when(auth.currentUser).thenReturn(null);
      await expectLater(
        repository.chooseDealer('table-123', 4),
        throwsA(isA<StateError>()),
      );
      verifyNever(store.chooseDealer(any, any, any));
    });
  });




  group('TableRepository.advanceRound', () {
    test('ログイン中の対局者として次局への進行をStoreへ依頼する', () async {
      await repository.advanceRound('table-123');
      verify(store.advanceRound('table-123', 'user-123')).called(1);
    });

    test('未ログインなら次局への進行を依頼しない', () async {
      when(auth.currentUser).thenReturn(null);
      await expectLater(
        repository.advanceRound('table-123'),
        throwsA(isA<StateError>()),
      );
      verifyNever(store.advanceRound('table-123', 'user-123'));
    });
  });

  group('GameState.fromMap', () {
    test('和了後の局進行待ち状態を読み取る', () {
      final state = GameState.fromMap({
        'round': {'wind': 'south', 'number': 4, 'honba': 0, 'seq': 1},
        'kyotakuSticks': 0,
        'players': {},
        'roundAdvance': {'winnerUid': 'winner', 'dealerContinues': false},
        'seats': {'east': 'A', 'south': 'B', 'west': 'C', 'north': 'D'},
      });

      expect(state.hasPendingRoundAdvance, isTrue);
      expect(state.round.wind, 'south');
      expect(state.round.number, 4);
      expect(state.seats['east'], 'A');
      expect(state.seats['north'], 'D');
    });

    test('局進行待ち情報がなければ次局へ進めない状態にする', () {
      final state = GameState.fromMap({
        'round': {'wind': 'east', 'number': 1, 'honba': 0, 'seq': 1},
        'kyotakuSticks': 0,
        'players': {},
      });

      expect(state.hasPendingRoundAdvance, isFalse);
    });
  });

  group('RoundProgression', () {
    const seats4p = {'east': 'A', 'south': 'B', 'west': 'C', 'north': 'D'};
    test('親の和了なら局と座席を維持して本場を増やす', () {
      final next = RoundProgression.next(currentRound: {'wind': 'east', 'number': 1, 'honba': 2, 'seq': 1}, currentSeats: seats4p, playerCount: 4, dealerContinues: true);
      expect(next['round'], {'wind': 'east', 'number': 1, 'honba': 3, 'seq': 1});
      expect(next['seats'], seats4p);
    });
    test('子の和了なら局と座席を1つ進める', () {
      final next = RoundProgression.next(currentRound: {'wind': 'east', 'number': 1, 'honba': 2, 'seq': 1}, currentSeats: seats4p, playerCount: 4, dealerContinues: false);
      expect(next['round'], {'wind': 'east', 'number': 2, 'honba': 0, 'seq': 1});
      expect(next['seats'], {'east': 'B', 'south': 'C', 'west': 'D', 'north': 'A'});
    });
    test('南4局の次は西1局へ進む', () {
      final next = RoundProgression.next(currentRound: {'wind': 'south', 'number': 4, 'honba': 1, 'seq': 1}, currentSeats: seats4p, playerCount: 4, dealerContinues: false);
      expect(next['round'], {'wind': 'west', 'number': 1, 'honba': 0, 'seq': 1});
    });
    test('三麻は3局ごとに場を進め、3人の座席を回す', () {
      final next = RoundProgression.next(currentRound: {'wind': 'east', 'number': 3, 'honba': 0, 'seq': 1}, currentSeats: {'east': 'A', 'south': 'B', 'west': 'C', 'north': null}, playerCount: 3, dealerContinues: false);
      expect(next['round'], {'wind': 'south', 'number': 1, 'honba': 0, 'seq': 1});
      expect(next['seats'], {'east': 'B', 'south': 'C', 'west': 'A', 'north': null});
    });
  });
}
