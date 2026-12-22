// Mockito の Mock 基底クラスが持つ内部フィールドに関する警告を抑制する。
// ignore_for_file: must_be_immutable

import 'dart:async';

import 'package:mockito/mockito.dart';
import 'package:tenbo_web/game_info.dart';
import 'package:tenbo_web/table_repository.dart';

class MockTableRepository extends Mock implements TableRepository {
  MockTableRepository() {
    // 履歴表示を追加したことでロビー画面から常に呼ばれる監視Streamを既定値で用意する。
    when(watchStatus(any)).thenAnswer((_) => Stream<String>.value('waiting'));
    when(watchGameResults(any)).thenAnswer(
      (_) => Stream<List<GameResultRecord>>.value(const []),
    );
  }

  @override
  String? get currentUserUid =>
      super.noSuchMethod(Invocation.getter(#currentUserUid), returnValue: null)
          as String?;

  @override
  Future<TableInfo?> findPlayingTableForUser(String? uid) => super.noSuchMethod(
    Invocation.method(#findPlayingTableForUser, [uid]),
    returnValue: Future<TableInfo?>.value(null),
  ) as Future<TableInfo?>;

  @override
  Future<String> createGame(String? tableId) => super.noSuchMethod(
    Invocation.method(#createGame, [tableId]),
    returnValue: Future<String>.value('game-123'),
  ) as Future<String>;

  @override
  Future<String?> findWaitingGameId(String? tableId) => super.noSuchMethod(
    Invocation.method(#findWaitingGameId, [tableId]),
    returnValue: Future<String?>.value(null),
  ) as Future<String?>;

  @override
  Stream<List<GameInfo>> watchGames(String? tableId) => super.noSuchMethod(
    Invocation.method(#watchGames, [tableId]),
    returnValue: const Stream<List<GameInfo>>.empty(),
  ) as Stream<List<GameInfo>>;

  @override
  Stream<GameInfo?> watchGame(String? tableId, String? gameId) => super.noSuchMethod(
    Invocation.method(#watchGame, [tableId, gameId]),
    returnValue: const Stream<GameInfo?>.empty(),
  ) as Stream<GameInfo?>;

  @override
  Stream<List<TableMember>> watchMembers(String? tableId) => super.noSuchMethod(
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
  Stream<String> watchStatus(String? tableId, {String? gameId}) => super.noSuchMethod(
    Invocation.method(#watchStatus, [tableId], gameId == null ? {} : {#gameId: gameId}),
    returnValue: const Stream<String>.empty(),
  ) as Stream<String>;

  @override
  Stream<GameState> watchGameState(String? tableId, {String? gameId}) => super.noSuchMethod(
    Invocation.method(#watchGameState, [tableId], gameId == null ? {} : {#gameId: gameId}),
    returnValue: const Stream<GameState>.empty(),
  ) as Stream<GameState>;

  @override
  Stream<List<GameResultRecord>> watchGameResults(String? tableId) => super.noSuchMethod(
    Invocation.method(#watchGameResults, [tableId]),
    returnValue: const Stream<List<GameResultRecord>>.empty(),
  ) as Stream<List<GameResultRecord>>;

  @override
  Future<void> returnToLobby(String? tableId) => super.noSuchMethod(
    Invocation.method(#returnToLobby, [tableId]),
    returnValue: Future<void>.value(),
  ) as Future<void>;

  @override
  Future<void> toggleRiichi(String? tableId, {String? gameId}) => super.noSuchMethod(
    Invocation.method(#toggleRiichi, [tableId], gameId == null ? {} : {#gameId: gameId}),
    returnValue: Future<void>.value(),
  ) as Future<void>;

  @override
  Future<void> startGame(String? tableId, {String? gameId}) => super.noSuchMethod(
    Invocation.method(#startGame, [tableId], gameId == null ? {} : {#gameId: gameId}),
    returnValue: Future<void>.value(),
  ) as Future<void>;

  @override
  Future<void> joinGame(String? tableId, String? gameId, String? wind) =>
      super.noSuchMethod(
        Invocation.method(#joinGame, [tableId, gameId, wind]),
        returnValue: Future<void>.value(),
      ) as Future<void>;

  @override
  Future<void> leaveGame(String? tableId, String? gameId) =>
      super.noSuchMethod(
        Invocation.method(#leaveGame, [tableId, gameId]),
        returnValue: Future<void>.value(),
      ) as Future<void>;

  @override
  Future<void> assignSeat(String? tableId, String? wind) => super.noSuchMethod(
    Invocation.method(#assignSeat, [tableId, wind]),
    returnValue: Future<void>.value(),
  ) as Future<void>;

  @override
  Future<void> randomizeSeats(String? tableId, int? playerCount, {String? gameId}) =>
      super.noSuchMethod(
        Invocation.method(#randomizeSeats, [tableId, playerCount], gameId == null ? {} : {#gameId: gameId}),
        returnValue: Future<void>.value(),
      ) as Future<void>;

  @override
  Future<void> chooseDealer(String? tableId, int? playerCount, {String? gameId}) =>
      super.noSuchMethod(
        Invocation.method(#chooseDealer, [tableId, playerCount], gameId == null ? {} : {#gameId: gameId}),
        returnValue: Future<void>.value(),
      ) as Future<void>;

  @override
  Future<void> advanceRound(String? tableId, {String? gameId}) => super.noSuchMethod(
    Invocation.method(#advanceRound, [tableId], gameId == null ? {} : {#gameId: gameId}),
    returnValue: Future<void>.value(),
  ) as Future<void>;
}
