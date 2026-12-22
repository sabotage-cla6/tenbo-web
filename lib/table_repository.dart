import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'draw_settlement.dart';
import 'game_info.dart';

/// 対局中の局情報。
class GameRound {
  const GameRound({required this.wind, required this.number, required this.honba, required this.seq});
  final String wind;
  final int number;
  final int honba;
  final int seq;
  factory GameRound.fromMap(Map<String, dynamic> data) => GameRound(
    wind: data['wind'] as String? ?? 'east',
    number: (data['number'] as num?)?.toInt() ?? 1,
    honba: (data['honba'] as num?)?.toInt() ?? 0,
    seq: (data['seq'] as num?)?.toInt() ?? 1,
  );
}
/// 和了後に「次局へ」を押したときの局・座席進行ロジック。
class RoundProgression {
  static Map<String, dynamic> next({
    required Map<String, dynamic> currentRound,
    required Map<String, dynamic> currentSeats,
    required int playerCount,
    required bool dealerContinues,
  }) {
    final round = Map<String, dynamic>.from(currentRound);
    final seats = <String, dynamic>{'east': currentSeats['east'], 'south': currentSeats['south'], 'west': currentSeats['west'], 'north': currentSeats['north']};
    if (dealerContinues) {
      round['honba'] = ((round['honba'] as num?)?.toInt() ?? 0) + 1;
    } else {
      const winds = ['east', 'south', 'west', 'north'];
      final wind = round['wind'] as String? ?? 'east';
      final windIndex = winds.indexOf(wind);
      if (windIndex < 0) throw StateError('場の情報が不正です。');
      final number = (round['number'] as num?)?.toInt() ?? 1;
      final maxNumber = playerCount == 3 ? 3 : 4;
      if (number < 1 || number > maxNumber) throw StateError('局番号の情報が不正です。');
      if (number < maxNumber) { round['number'] = number + 1; }
      else { round['number'] = 1; round['wind'] = winds[(windIndex + 1) % winds.length]; }
      round['honba'] = 0;
      final previous = Map<String, dynamic>.from(seats);
      seats['east'] = previous['south'];
      seats['south'] = previous['west'];
      seats['west'] = playerCount == 3 ? previous['east'] : previous['north'];
      seats['north'] = playerCount == 3 ? null : previous['east'];
    }
    return {'round': round, 'seats': seats};
  }
}
class GameResultPlayer {
  const GameResultPlayer({
    required this.displayName,
    required this.score,
    required this.rank,
    required this.point,
  });

  final String displayName;
  final int score;
  final int rank;
  final double point;
}

class GameResultRecord {
  const GameResultRecord({
    required this.id,
    required this.players,
    required this.completedAt,
    this.tableName = '',
    this.kyotakuSticks = 0,
  });

  final String id;
  final Map<String, GameResultPlayer> players;
  final DateTime? completedAt;
  final String tableName;
  final int kyotakuSticks;

  factory GameResultRecord.fromDocument(
    String id,
    Map<String, dynamic> data,
  ) {
    final rawPlayers = data['players'];
    final players = <String, GameResultPlayer>{};
    if (rawPlayers is Map) {
      for (final entry in rawPlayers.entries) {
        if (entry.value is! Map) continue;
        final player = Map<String, dynamic>.from(entry.value as Map);
        players[entry.key.toString()] = GameResultPlayer(
          displayName: player['displayName'] as String? ?? 'ユーザー',
          score: (player['score'] as num?)?.toInt() ?? 0,
          rank: (player['rank'] as num?)?.toInt() ?? 0,
          point: (player['point'] as num?)?.toDouble() ?? 0.0,
        );
      }
    }
    final rawCompletedAt = data['completedAt'];
    return GameResultRecord(
      id: id,
      players: players,
      completedAt: rawCompletedAt is Timestamp
          ? rawCompletedAt.toDate()
          : rawCompletedAt is DateTime
              ? rawCompletedAt
              : null,
      tableName: data['tableName'] as String? ?? '',
      kyotakuSticks: (data['kyotakuSticks'] as num?)?.toInt() ?? 0,
    );
  }
}

class SettlementPlayerResult {
  const SettlementPlayerResult({
    required this.score,
    required this.rank,
    required this.point,
  });

  final int score;
  final int rank;
  final double point;
}

/// 素点・返し点・オカ・ウマから最終ポイントを算出する純粋ロジック。
class SettlementCalculator {
  static Map<String, SettlementPlayerResult> calculate({
    required Map<String, int> scores,
    required int startingPoints,
    required int returnPoints,
    required List<double> uma,
    required String rounding,
    List<String> dealerOrder = const [],
    bool allowNegativePoints = true,
    int kyotakuSticks = 0,
  }) {
    if (scores.isEmpty) throw ArgumentError('精算対象のプレイヤーがいません。');
    final effectiveScores = {
      for (final entry in scores.entries)
        entry.key: allowNegativePoints ? entry.value : (entry.value < 0 ? 0 : entry.value),
    };
    // 同点の場合は、対局開始時に最初に親が回る順（起家順）を優先する。
    final dealerPriority = <String, int>{
      for (var index = 0; index < dealerOrder.length; index++)
        dealerOrder[index]: index,
    };
    final insertionPriority = <String, int>{
      for (var index = 0; index < scores.keys.length; index++)
        scores.keys.elementAt(index): index,
    };
    final ordered = effectiveScores.entries.toList()
      ..sort((a, b) {
        final scoreComparison = b.value.compareTo(a.value);
        if (scoreComparison != 0) return scoreComparison;
        final aPriority = dealerPriority[a.key] ?? (dealerOrder.length + insertionPriority[a.key]!);
        final bPriority = dealerPriority[b.key] ?? (dealerOrder.length + insertionPriority[b.key]!);
        return aPriority.compareTo(bPriority);
      });
    final oka = (returnPoints - startingPoints) * scores.length / 1000;
    final results = <String, SettlementPlayerResult>{};
    for (var index = 0; index < ordered.length; index++) {
      final entry = ordered[index];
      final rank = index + 1;
      final rawBase = (entry.value - returnPoints) / 1000;
      final base = _applyRounding(rawBase, rounding);
      final umaValue = index < uma.length ? uma[index] : 0.0;
      final okaValue = rank == 1 ? oka + kyotakuSticks : 0.0;
      results[entry.key] = SettlementPlayerResult(
        score: scores[entry.key]!,
        rank: rank,
        point: base + umaValue + okaValue,
      );
    }
    return results;
  }

  static double _applyRounding(double value, String mode) {
    final absolute = value.abs();
    final rounded = switch (mode) {
      'ceil' => absolute.ceilToDouble(),
      'floor' => absolute.floorToDouble(),
      '5cut6in' => absolute - absolute.floor() > 0.5
          ? absolute.ceilToDouble()
          : absolute.floorToDouble(),
      'none' => value,
      _ => absolute.roundToDouble(),
    };
    return mode == 'none' ? value : (value < 0 ? -rounded : rounded);
  }
}

class GamePlayerState {
  const GamePlayerState({required this.score, required this.isRiichi});
  final int score;
  final bool isRiichi;
}
class GameState {
  const GameState({required this.round, required this.kyotakuSticks, required this.players, this.pendingWinnerUid, this.pendingPayments = const {}, this.pendingIsTsumo = false, this.pendingKyotaku = 0, this.hasPendingRoundAdvance = false, this.seats = const {}, this.isCompleted = false, this.drawDeclarations = const {}, this.drawTransfers = const {}, this.drawPendingPayers = const {}});
  final GameRound round;
  final int kyotakuSticks;
  final Map<String, GamePlayerState> players;
  final String? pendingWinnerUid;
  /// 支払者 UID ごとの未確定支払額（正の値）。
  final Map<String, int> pendingPayments;
  final bool pendingIsTsumo;
  final int pendingKyotaku;
  final bool hasPendingRoundAdvance;
  /// 現在の風に割り当てられているプレイヤーUID。
  final Map<String, String?> seats;
  final bool isCompleted;
  final Map<String, bool> drawDeclarations;
  final Map<String, Map<String, int>> drawTransfers;
  final Set<String> drawPendingPayers;
  bool get hasPendingDrawPayments => drawPendingPayers.isNotEmpty;
  factory GameState.fromMap(Map<String, dynamic> data) {
    final rawRound = data['round'];
    final rawPlayers = data['players'];
    return GameState(
      round: GameRound.fromMap(rawRound is Map ? Map<String, dynamic>.from(rawRound) : const {}),
      kyotakuSticks: (data['kyotakuSticks'] as num?)?.toInt() ?? 0,
      pendingWinnerUid: data['pendingSettlement'] is Map ? (data['pendingSettlement'] as Map)['winnerUid'] as String? : null,
      pendingIsTsumo: data['pendingSettlement'] is Map && (data['pendingSettlement'] as Map)['isTsumo'] == true,
      pendingKyotaku: data['pendingSettlement'] is Map
          ? (((data['pendingSettlement'] as Map)['kyotakuAmount'] as num?)?.toInt() ?? 0)
          : 0,
      hasPendingRoundAdvance: data['roundAdvance'] is Map,
      isCompleted: data['status'] == 'completed',
      drawDeclarations: {
        if (data['drawDeclarations'] is Map)
          for (final entry in (data['drawDeclarations'] as Map).entries)
            entry.key.toString(): entry.value == true,
      },
      drawTransfers: {
        if (data['drawSettlement'] is Map && (data['drawSettlement'] as Map)['transfers'] is Map)
          for (final entry in ((data['drawSettlement'] as Map)['transfers'] as Map).entries)
            entry.key.toString(): {
              if (entry.value is Map)
                for (final payment in (entry.value as Map).entries)
                  payment.key.toString(): (payment.value as num).toInt(),
            },
      },
      drawPendingPayers: {
        if (data['drawSettlement'] is Map && (data['drawSettlement'] as Map)['pendingPayers'] is List)
          ...((data['drawSettlement'] as Map)['pendingPayers'] as List).whereType<String>(),
      },
      seats: {
        if (data['seats'] is Map)
          for (final entry in (data['seats'] as Map).entries)
            entry.key.toString(): entry.value as String?,
      },
      pendingPayments: {
        if (data['pendingSettlement'] is Map && (data['pendingSettlement'] as Map)['payments'] is Map)
          for (final entry in ((data['pendingSettlement'] as Map)['payments'] as Map).entries)
            entry.key.toString(): (entry.value as num).toInt(),
      },
      players: {
        if (rawPlayers is Map)
          for (final entry in rawPlayers.entries)
            if (entry.value is Map)
              entry.key.toString(): GamePlayerState(
                score: ((entry.value as Map)['score'] as num?)?.toInt() ?? 0,
                isRiichi: (entry.value as Map)['isRiichi'] == true,
              ),
      },
    );
  }
}

/// アプリケーション側で扱うログインユーザー情報。
class TableUser {
  const TableUser({required this.uid, this.displayName, this.email});

  final String uid;
  final String? displayName;
  final String? email;
}

/// ロビー表示に必要な卓情報。
class TableInfo {
  const TableInfo({
    required this.id,
    required this.name,
    required this.ownerName,
    required this.playerCount,
    required this.settings,
    this.currentGameId,
  });

  final String id;
  final String name;
  final String ownerName;
  final int playerCount;
  final Map<String, dynamic> settings;
  /// 卓で現在選択されている待機中または対局中のゲームID。
  final String? currentGameId;

  factory TableInfo.fromDocument(String id, Map<String, dynamic> data) {
    final rawSettings = data['settings'];
    return TableInfo(
      id: id,
      name: data['name'] as String? ?? '',
      ownerName: data['ownerName'] as String? ?? 'ユーザー',
      playerCount: data['playerCount'] is num
          ? (data['playerCount'] as num).toInt()
          : 4,
      settings: rawSettings is Map
          ? Map<String, dynamic>.from(rawSettings)
          : const <String, dynamic>{},
      currentGameId: data['currentGameId'] as String?,
    );
  }
}

/// 卓の参加者情報。
class TableMember {
  const TableMember({
    required this.uid,
    required this.displayName,
    required this.isOwner,
    this.activeGameId,
  });

  final String uid;
  final String displayName;
  final bool isOwner;

  /// 現在この卓内で参加（着席）しているゲームID。
  final String? activeGameId;

  factory TableMember.fromDocument(
    String uid,
    Map<String, dynamic> data,
  ) {
    return TableMember(
      uid: uid,
      displayName: data['displayName'] as String? ?? 'ユーザー',
      isOwner: data['isOwner'] == true,
      activeGameId: data['activeGameId'] as String?,
    );
  }
}

abstract interface class TableAuth {
  TableUser? get currentUser;
}

abstract interface class TableStore {
  Future<String> addTable(
    Map<String, dynamic> data, {
    required String ownerUid,
    required String ownerName,
  });
  Future<TableInfo?> findWaitingTableById(String tableId);
  Future<String?> findWaitingGameId(String tableId);
  Future<TableInfo?> findPlayingTableForUser(String uid);
  Future<void> joinWaitingTable(
    String tableId, {
    required String uid,
    required String displayName,
  });
  Future<String> createGame(String tableId, String uid);
  Stream<List<GameInfo>> watchGames(String tableId);
  Stream<GameInfo?> watchGame(String tableId, String gameId);
  Future<void> joinGame(String tableId, String gameId, String wind, String uid);
  Future<void> leaveGame(String tableId, String gameId, String uid);
  Stream<List<TableMember>> watchMembers(String tableId);
  Stream<Map<String, String?>> watchSeats(String tableId, {String? gameId});
  Stream<String> watchStatus(String tableId, {String? gameId});
  Stream<GameState> watchGameState(String tableId, {String? gameId});
  Future<void> toggleRiichi(String tableId, String uid, {String? gameId});
  Future<void> createScoreRequest(
    String tableId,
    String winnerUid,
    Map<String, int> payments,
    bool isTsumo,
    int kyotakuAmount, {
    String? gameId,
  });
  Future<void> cancelScoreRequest(String tableId, String winnerUid, {String? gameId});
  Future<void> confirmScorePayment(String tableId, String payerUid, {String? gameId});
  Future<void> declareDraw(String tableId, String uid, bool isTenpai, {String? gameId});
  Future<void> confirmDrawPayment(String tableId, String payerUid, {String? gameId});
  Future<void> advanceRound(String tableId, String uid, {String? gameId});
  Future<void> settleGame(String tableId, String uid, {String? gameId});
  Stream<List<GameResultRecord>> watchGameResults(String tableId);
  Future<void> returnToLobby(String tableId, String uid);
  Future<void> startGame(String tableId, String uid, {String? gameId});
  Future<void> assignSeat(String tableId, String wind, String uid);
  Future<void> randomizeSeats(String tableId, int playerCount, String uid, {String? gameId});
  Future<void> chooseDealer(String tableId, int playerCount, String uid, {String? gameId});
}

class FirebaseTableAuth implements TableAuth {
  FirebaseTableAuth({FirebaseAuth? firebaseAuth})
      : _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance;

  final FirebaseAuth _firebaseAuth;

  @override
  TableUser? get currentUser {
    final user = _firebaseAuth.currentUser;
    if (user == null) return null;
    return TableUser(
      uid: user.uid,
      displayName: user.displayName,
      email: user.email,
    );
  }
}

class FirestoreTableStore implements TableStore {
  FirestoreTableStore({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Future<String> addTable(
    Map<String, dynamic> data, {
    required String ownerUid,
    required String ownerName,
  }) async {
    final tableRef = _firestore.collection('tables').doc();
    final batch = _firestore.batch();
    batch.set(tableRef, data);
    batch.set(tableRef.collection('members').doc(ownerUid), {
      'uid': ownerUid,
      'displayName': ownerName,
      'isOwner': true,
      'joinedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    return tableRef.id;
  }

  @override
  Future<TableInfo?> findWaitingTableById(String tableId) async {
    final document =
        await _firestore.collection('tables').doc(tableId).get();
    if (!document.exists) return null;
    final data = document.data();
    if (data == null || data['status'] != 'waiting') return null;
    return TableInfo.fromDocument(document.id, data);
  }

  @override
  Future<String?> findWaitingGameId(String tableId) async {
    final games = await _firestore
        .collection('tables')
        .doc(tableId)
        .collection('games')
        .orderBy('createdAt', descending: true)
        .get();
    for (final game in games.docs) {
      if (game.data()['status'] == 'waiting') return game.id;
    }
    return null;
  }

  @override
  Future<TableInfo?> findPlayingTableForUser(String uid) async {
    // メンバー情報を横断検索し、自分が着席している対局中・精算直後のゲーム（または旧形式の卓）を探す。
    final memberSnapshots = await _firestore
        .collectionGroup('members')
        .where('uid', isEqualTo: uid)
        .get();

    TableInfo? fallbackCompleted;
    for (final member in memberSnapshots.docs) {
      final tableRef = member.reference.parent.parent;
      if (tableRef == null) continue;

      final tableSnapshot = await tableRef.get();
      final tableData = tableSnapshot.data();
      if (!tableSnapshot.exists || tableData == null) continue;

      final activeGameId = member.data()['activeGameId'] as String?;
      if (activeGameId != null && activeGameId.isNotEmpty) {
        final activeGameSnapshot =
            await tableRef.collection('games').doc(activeGameId).get();
        final gameData = activeGameSnapshot.data();
        final gameSeats = gameData?['seats'];
        if (activeGameSnapshot.exists &&
            gameData != null &&
            ['playing', 'completed'].contains(gameData['status']) &&
            gameSeats is Map &&
            gameSeats.values.contains(uid)) {
          final info = TableInfo.fromDocument(tableSnapshot.id, {
            ...tableData,
            'currentGameId': activeGameSnapshot.id,
          });
          if (gameData['status'] == 'playing') return info;
          fallbackCompleted ??= info;
          continue;
        }
      }

      // activeGameId が未設定のゲームドキュメントからも参加中の対局を検索する。
      final gamesSnapshot = await tableRef
          .collection('games')
          .where('status', whereIn: ['playing', 'completed'])
          .get();
      for (final gameDoc in gamesSnapshot.docs) {
        final gameData = gameDoc.data();
        final gameSeats = gameData['seats'];
        if (gameSeats is Map && gameSeats.values.contains(uid)) {
          final info = TableInfo.fromDocument(tableSnapshot.id, {
            ...tableData,
            'currentGameId': gameDoc.id,
          });
          if (gameData['status'] == 'playing') return info;
          fallbackCompleted ??= info;
        }
      }

      // 旧形式（卓ドキュメント直下）の対局も後方互換として検索する。
      final seats = tableData['seats'];
      if (['playing', 'completed'].contains(tableData['status']) &&
          seats is Map &&
          seats.values.contains(uid)) {
        final info = TableInfo.fromDocument(tableSnapshot.id, tableData);
        if (tableData['status'] == 'playing') return info;
        fallbackCompleted ??= info;
      }
    }
    return fallbackCompleted;
  }

  @override
  Future<void> joinWaitingTable(
    String tableId, {
    required String uid,
    required String displayName,
  }) async {
    final tableRef = _firestore.collection('tables').doc(tableId);
    final memberRef = tableRef.collection('members').doc(uid);

    await _firestore.runTransaction((transaction) async {
      final tableSnapshot = await transaction.get(tableRef);
      if (!tableSnapshot.exists || tableSnapshot.data()?['status'] != 'waiting') {
        throw StateError('参加できる卓が見つかりません。');
      }

      final memberSnapshot = await transaction.get(memberRef);
      if (memberSnapshot.exists) return;

      final tableData = tableSnapshot.data() ?? <String, dynamic>{};
      final memberCount = (tableData['memberCount'] as num?)?.toInt() ?? 1;

      transaction.set(memberRef, {
        'uid': uid,
        'displayName': displayName,
        'isOwner': false,
        'joinedAt': FieldValue.serverTimestamp(),
      });
      transaction.update(tableRef, {
        'memberCount': memberCount + 1,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<String> createGame(String tableId, String uid) async {
    final tableRef = _firestore.collection('tables').doc(tableId);
    final gameRef = tableRef.collection('games').doc();
    await _firestore.runTransaction((transaction) async {
      final tableSnapshot = await transaction.get(tableRef);
      if (!tableSnapshot.exists) {
        throw StateError('ゲームを作成する卓が見つかりません。');
      }
      final memberRef = tableRef.collection('members').doc(uid);
      final memberSnapshot = await transaction.get(memberRef);
      if (!memberSnapshot.exists) {
        throw StateError('卓の参加者だけがゲームを作成できます。');
      }
      final data = tableSnapshot.data() ?? <String, dynamic>{};
      final settings = data['settings'];
      transaction.set(gameRef, {
        'tableId': tableId,
        'tableName': data['name'] as String? ?? '',
        'playerCount': (data['playerCount'] as num?)?.toInt() ?? 4,
        'settings': settings is Map
            ? Map<String, dynamic>.from(settings)
            : <String, dynamic>{},
        'status': 'waiting',
        'seats': <String, String?>{
          'east': null,
          'south': null,
          'west': null,
          'north': null,
        },
        'state': <String, dynamic>{},
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
    return gameRef.id;
  }

  @override
  Stream<List<GameInfo>> watchGames(String tableId) {
    return _firestore
        .collection('tables')
        .doc(tableId)
        .collection('games')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => GameInfo.fromDocument(doc.id, doc.data()))
              .toList(),
        );
  }

  @override
  Stream<GameInfo?> watchGame(String tableId, String gameId) {
    return _firestore
        .collection('tables')
        .doc(tableId)
        .collection('games')
        .doc(gameId)
        .snapshots()
        .map((snapshot) {
          final data = snapshot.data();
          if (!snapshot.exists || data == null) return null;
          return GameInfo.fromDocument(snapshot.id, data);
        });
  }

  static const _fieldByWind = {
    '東': 'east',
    '南': 'south',
    '西': 'west',
    '北': 'north',
  };

  Map<String, String?> _normalizeSeats(Object? rawSeats) => {
        'east': rawSeats is Map ? rawSeats['east'] as String? : null,
        'south': rawSeats is Map ? rawSeats['south'] as String? : null,
        'west': rawSeats is Map ? rawSeats['west'] as String? : null,
        'north': rawSeats is Map ? rawSeats['north'] as String? : null,
      };

  @override
  Future<void> joinGame(
    String tableId,
    String gameId,
    String wind,
    String uid,
  ) async {
    final field = _fieldByWind[wind];
    if (field == null) throw ArgumentError.value(wind, 'wind', '不正な座席です。');
    final tableRef = _firestore.collection('tables').doc(tableId);
    final gameRef = tableRef.collection('games').doc(gameId);
    final memberRef = tableRef.collection('members').doc(uid);

    await _firestore.runTransaction((transaction) async {
      final gameSnapshot = await transaction.get(gameRef);
      final memberSnapshot = await transaction.get(memberRef);
      final gameData = gameSnapshot.data();
      if (!gameSnapshot.exists || gameData == null || gameData['status'] != 'waiting') {
        throw StateError('参加できるゲームが見つかりません。');
      }
      if (!memberSnapshot.exists) {
        throw StateError('卓の参加者だけがゲームに参加できます。');
      }

      final activeGameId = memberSnapshot.data()?['activeGameId'] as String?;
      if (activeGameId != null && activeGameId.isNotEmpty && activeGameId != gameId) {
        final otherGameRef = tableRef.collection('games').doc(activeGameId);
        final otherGameSnapshot = await transaction.get(otherGameRef);
        final otherStatus = otherGameSnapshot.data()?['status'] as String?;
        if (otherGameSnapshot.exists && otherStatus != 'completed') {
          throw StateError('他のゲームに参加中のため、このゲームに参加できません。');
        }
      }

      final playerCount = (gameData['playerCount'] as num?)?.toInt() ?? 4;
      if (playerCount == 3 && wind == '北') {
        throw StateError('三人麻雀では北の席を使用できません。');
      }

      final seats = _normalizeSeats(gameData['seats']);
      if (seats[field] != null && seats[field] != uid) {
        throw StateError('この席は既に他のプレイヤーが座っています。');
      }
      if (seats[field] == uid && activeGameId == gameId) return;

      for (final key in seats.keys) {
        if (seats[key] == uid) seats[key] = null;
      }
      seats[field] = uid;
      final now = FieldValue.serverTimestamp();
      transaction.update(gameRef, {
        'seats': seats,
        'updatedAt': now,
      });
      transaction.update(memberRef, {
        'activeGameId': gameId,
        'updatedAt': now,
      });
    });
  }

  @override
  Future<void> leaveGame(String tableId, String gameId, String uid) async {
    final tableRef = _firestore.collection('tables').doc(tableId);
    final gameRef = tableRef.collection('games').doc(gameId);
    final memberRef = tableRef.collection('members').doc(uid);

    await _firestore.runTransaction((transaction) async {
      final gameSnapshot = await transaction.get(gameRef);
      final memberSnapshot = await transaction.get(memberRef);
      final gameData = gameSnapshot.data();
      if (!gameSnapshot.exists || gameData == null || gameData['status'] != 'waiting') {
        throw StateError('待機中のゲームからのみ退出できます。');
      }
      if (!memberSnapshot.exists) {
        throw StateError('卓の参加者だけが退出できます。');
      }

      final seats = _normalizeSeats(gameData['seats']);
      if (!seats.values.contains(uid)) return;

      for (final key in seats.keys) {
        if (seats[key] == uid) seats[key] = null;
      }
      final now = FieldValue.serverTimestamp();
      transaction.update(gameRef, {
        'seats': seats,
        'updatedAt': now,
      });
      if (memberSnapshot.data()?['activeGameId'] == gameId) {
        transaction.update(memberRef, {
          'activeGameId': FieldValue.delete(),
          'updatedAt': now,
        });
      }
    });
  }

  @override
  Stream<Map<String, String?>> watchSeats(String tableId, {String? gameId}) {
    final tableRef = _firestore.collection('tables').doc(tableId);
    final source = gameId == null
        ? tableRef.snapshots()
        : tableRef.collection('games').doc(gameId).snapshots();
    return source.map((snapshot) {
      final data = snapshot.data();
      final rawSeats = data?['seats'];
      final seats = rawSeats is Map ? rawSeats : const <String, dynamic>{};
      return {
        '東': seats['east'] as String?,
        '南': seats['south'] as String?,
        '西': seats['west'] as String?,
        '北': seats['north'] as String?,
      };
    });
  }

  @override
  Stream<String> watchStatus(String tableId, {String? gameId}) {
    final tableRef = _firestore.collection('tables').doc(tableId);
    final source = gameId == null
        ? tableRef.snapshots()
        : tableRef.collection('games').doc(gameId).snapshots();
    return source.map(
      (snapshot) => snapshot.data()?['status'] as String? ?? 'waiting',
    );
  }

  @override
  Stream<GameState> watchGameState(String tableId, {String? gameId}) {
    if (gameId != null) {
      return _firestore
          .collection('tables')
          .doc(tableId)
          .collection('games')
          .doc(gameId)
          .snapshots()
          .map((snapshot) {
        final data = snapshot.data();
        if (!snapshot.exists || data == null) {
          throw StateError('対局情報を取得できません。');
        }
        return GameState.fromMap(
          GameInfo.fromDocument(snapshot.id, data).toGameStateMap(),
        );
      });
    }
    return _firestore.collection('tables').doc(tableId).snapshots().map((snapshot) {
      final tableData = snapshot.data();
      final rawGame = tableData?['game'];
      if (rawGame is! Map) throw StateError('対局情報を取得できません。');
      return GameState.fromMap({
        ...Map<String, dynamic>.from(rawGame),
        'seats': tableData?['seats'],
        'status': tableData?['status'],
      });
    });
  }

  @override
  Stream<List<GameResultRecord>> watchGameResults(String tableId) {
    final tableRef = _firestore.collection('tables').doc(tableId);
    return tableRef.snapshots().asyncMap((tableSnapshot) async {
      final recordsById = <String, GameResultRecord>{};

      // 新形式: tables/{tableId}/games 配下で精算完了したゲーム結果を読み込む。
      final completedGames = await tableRef
          .collection('games')
          .where('status', isEqualTo: 'completed')
          .get();
      for (final doc in completedGames.docs) {
        final data = doc.data();
        final rawResult = data['result'];
        if (rawResult is Map) {
          recordsById[doc.id] = GameResultRecord.fromDocument(
            doc.id,
            {
              ...Map<String, dynamic>.from(rawResult),
              'tableName': (rawResult['tableName'] as String?) ??
                  (data['tableName'] as String? ?? ''),
            },
          );
        }
      }

      // 旧形式: tables/{tableId}/Game サブコレクションの履歴も併せて読み込む。
      final history = await tableRef
          .collection('Game')
          .orderBy('completedAt', descending: true)
          .get();
      for (final doc in history.docs) {
        recordsById.putIfAbsent(
          doc.id,
          () => GameResultRecord.fromDocument(doc.id, doc.data()),
        );
      }

      final results = recordsById.values.toList()
        ..sort((a, b) {
          if (a.completedAt == null && b.completedAt == null) return 0;
          if (a.completedAt == null) return 1;
          if (b.completedAt == null) return -1;
          return b.completedAt!.compareTo(a.completedAt!);
        });

      // 旧バージョンでは最新結果を卓ドキュメント直下に保存していたため、
      // 移行前も表示できるようにする。
      final legacyResult = tableSnapshot.data()?['result'];
      if (results.isEmpty && legacyResult is Map) {
        results.add(GameResultRecord.fromDocument(
          'legacy',
          {
            ...Map<String, dynamic>.from(legacyResult),
            'tableName': tableSnapshot.data()?['name'] as String? ?? '',
          },
        ));
      }
      return results;
    });
  }

  Map<String, dynamic> _applyToggleRiichi(
    Map<String, dynamic> game,
    String uid,
  ) {
    final nextGame = Map<String, dynamic>.from(game);
    final rawPlayers = nextGame['players'];
    if (rawPlayers is! Map || rawPlayers[uid] is! Map) {
      throw StateError('プレイヤー情報を取得できません。');
    }
    final players = Map<String, dynamic>.from(rawPlayers);
    final player = Map<String, dynamic>.from(players[uid] as Map);
    final score = (player['score'] as num?)?.toInt() ?? 0;
    final kyotaku = (nextGame['kyotakuSticks'] as num?)?.toInt() ?? 0;

    if (player['isRiichi'] == true) {
      player['score'] = score + 1000;
      player['isRiichi'] = false;
      nextGame['kyotakuSticks'] = kyotaku > 0 ? kyotaku - 1 : 0;
    } else {
      if (score < 1000) throw StateError('リーチには1,000点以上必要です。');
      player['score'] = score - 1000;
      player['isRiichi'] = true;
      nextGame['kyotakuSticks'] = kyotaku + 1;
    }

    players[uid] = player;
    nextGame['players'] = players;
    return nextGame;
  }

  Map<String, dynamic> _applyCreateScoreRequest(
    Map<String, dynamic> game,
    Map<dynamic, dynamic> seatsRaw,
    String winnerUid,
    Map<String, int> payments,
    bool isTsumo,
    int kyotakuAmount,
  ) {
    final nextGame = Map<String, dynamic>.from(game);
    final playersRaw = nextGame['players'];
    if (playersRaw is! Map || !playersRaw.containsKey(winnerUid)) {
      throw StateError('和了者の情報を取得できません。');
    }
    if (!seatsRaw.values.contains(winnerUid)) {
      throw StateError('和了者の座席情報を取得できません。');
    }
    if (nextGame['pendingSettlement'] is Map || nextGame['roundAdvance'] is Map) {
      throw StateError('前の局の処理が完了していません。');
    }
    final normalizedPayments = <String, int>{};
    for (final entry in payments.entries) {
      if (entry.key == winnerUid ||
          !playersRaw.containsKey(entry.key) ||
          entry.value <= 0) {
        continue;
      }
      normalizedPayments[entry.key] = entry.value;
    }
    if (normalizedPayments.isEmpty) throw StateError('支払対象のプレイヤーがいません。');
    nextGame['pendingSettlement'] = {
      'winnerUid': winnerUid,
      'isTsumo': isTsumo,
      'payments': normalizedPayments,
      'kyotakuAmount': kyotakuAmount,
    };
    // 和了時点の親子関係を保持し、支払完了後の「次局へ」で利用する。
    nextGame['roundAdvance'] = {
      'winnerUid': winnerUid,
      'dealerContinues': seatsRaw['east'] == winnerUid,
    };
    return nextGame;
  }

  Map<String, dynamic>? _applyCancelScoreRequest(
    Map<String, dynamic> game,
    String winnerUid,
  ) {
    final settlementRaw = game['pendingSettlement'];
    if (settlementRaw == null) return null;
    if (settlementRaw is! Map || settlementRaw['winnerUid'] != winnerUid) {
      throw StateError('自分が登録した点数請求だけを取り消せます。');
    }
    final nextGame = Map<String, dynamic>.from(game);
    nextGame.remove('pendingSettlement');
    nextGame.remove('roundAdvance');
    return nextGame;
  }

  Map<String, dynamic> _applyConfirmScorePayment(
    Map<String, dynamic> game,
    String payerUid,
  ) {
    final nextGame = Map<String, dynamic>.from(game);
    final settlementRaw = nextGame['pendingSettlement'];
    if (settlementRaw is! Map) throw StateError('確定待ちの点数請求はありません。');
    final settlement = Map<String, dynamic>.from(settlementRaw);
    final winnerUid = settlement['winnerUid'] as String?;
    final isTsumo = settlement['isTsumo'] == true;
    final paymentsRaw = settlement['payments'];
    if (winnerUid == null ||
        paymentsRaw is! Map ||
        !paymentsRaw.containsKey(payerUid)) {
      throw StateError('この支払は既に完了しているか、対象外です。');
    }
    final amount = (paymentsRaw[payerUid] as num).toInt();
    final kyotakuAmount = (settlement['kyotakuAmount'] as num?)?.toInt() ?? 0;
    final playersRaw = nextGame['players'];
    if (playersRaw is! Map ||
        playersRaw[payerUid] is! Map ||
        playersRaw[winnerUid] is! Map) {
      throw StateError('プレイヤー情報を取得できません。');
    }
    final players = Map<String, dynamic>.from(playersRaw);
    final payer = Map<String, dynamic>.from(players[payerUid] as Map);
    final winner = Map<String, dynamic>.from(players[winnerUid] as Map);
    payer['score'] = ((payer['score'] as num?)?.toInt() ?? 0) - amount;
    final isFinalPayment = !isTsumo || paymentsRaw.length == 1;
    winner['score'] = ((winner['score'] as num?)?.toInt() ?? 0) +
        amount +
        (isFinalPayment ? kyotakuAmount : 0);
    players[payerUid] = payer;
    players[winnerUid] = winner;
    nextGame['players'] = players;

    if (isTsumo) {
      final remaining = Map<String, dynamic>.from(paymentsRaw)..remove(payerUid);
      if (remaining.isEmpty) {
        nextGame.remove('pendingSettlement');
        nextGame['kyotakuSticks'] = 0;
      } else {
        settlement['payments'] = remaining;
        nextGame['pendingSettlement'] = settlement;
      }
    } else {
      // ロンは最初に支払を確定した一人が全額を支払う。
      nextGame.remove('pendingSettlement');
      nextGame['kyotakuSticks'] = 0;
    }
    return nextGame;
  }

  Map<String, dynamic> _applyAdvanceRound(
    Map<String, dynamic> game,
    Map<dynamic, dynamic> rawSeats,
    int playerCount,
  ) {
    final nextGame = Map<String, dynamic>.from(game);
    if (nextGame['pendingSettlement'] is Map) {
      throw StateError('点数の支払が完了してから次局へ進んでください。');
    }
    final advanceRaw = nextGame['roundAdvance'];
    if (advanceRaw is! Map || advanceRaw['dealerContinues'] is! bool) {
      throw StateError('次局へ進める和了結果がありません。');
    }
    final roundRaw = nextGame['round'];
    if (roundRaw is! Map) throw StateError('局情報を取得できません。');
    final next = RoundProgression.next(
      currentRound: Map<String, dynamic>.from(roundRaw),
      currentSeats: Map<String, dynamic>.from(rawSeats),
      playerCount: playerCount,
      dealerContinues: advanceRaw['dealerContinues'] as bool,
    );
    nextGame['round'] = next['round'];
    nextGame.remove('roundAdvance');
    nextGame.remove('drawDeclarations');
    nextGame.remove('drawSettlement');

    // 次局へ進む際、前局のリーチ表示を全員分解除する。
    // 供託点（kyotakuSticks）と持ち点（score）は次局へ引き継ぐ。
    final rawPlayers = nextGame['players'];
    if (rawPlayers is Map) {
      final players = Map<String, dynamic>.from(rawPlayers);
      for (final entry in players.entries) {
        if (entry.value is Map) {
          final player = Map<String, dynamic>.from(entry.value as Map);
          player['isRiichi'] = false;
          players[entry.key] = player;
        }
      }
      nextGame['players'] = players;
    }
    return {'seats': next['seats'], 'state': nextGame};
  }

  Map<String, dynamic> _buildSettlementResult({
    required String tableId,
    required String tableName,
    required String uid,
    required int playerCount,
    required Map<dynamic, dynamic> seats,
    required Map<String, dynamic> game,
    required Map<dynamic, dynamic> settingsRaw,
    required Map<String, DocumentSnapshot<Map<String, dynamic>>> memberSnapshots,
    required Object completedAt,
  }) {
    final rawPlayers = game['players'];
    if (rawPlayers is! Map) {
      throw StateError('精算に必要な対局情報を取得できません。');
    }
    final playerUids = seats.values.whereType<String>().toList();
    if (playerUids.length != playerCount ||
        playerUids.toSet().length != playerUids.length) {
      throw StateError('対局者の座席情報が不正です。');
    }
    final settings = Map<String, dynamic>.from(settingsRaw);
    final startingPoints = (settings['startingPoints'] as num?)?.toInt() ?? 25000;
    final returnPoints = (settings['returnPoints'] as num?)?.toInt() ?? 30000;
    final rounding = settings['rounding'] as String? ?? 'round';
    final umaRaw = settings['uma'];
    final uma = umaRaw is List
        ? umaRaw.map((value) => (value as num).toDouble()).toList()
        : <double>[];
    final playerScores = <String, int>{};
    for (final playerUid in playerUids) {
      final player = rawPlayers[playerUid];
      if (player is! Map || player['score'] is! num) {
        throw StateError('プレイヤーの持ち点を取得できません。');
      }
      playerScores[playerUid] = (player['score'] as num).toInt();
    }
    final result = SettlementCalculator.calculate(
      scores: playerScores,
      startingPoints: startingPoints,
      returnPoints: returnPoints,
      uma: uma,
      rounding: rounding,
      dealerOrder: game['dealerOrder'] is List
          ? (game['dealerOrder'] as List).whereType<String>().toList()
          : playerUids,
      allowNegativePoints: settings['allowNegativePoints'] != false,
      kyotakuSticks: (game['kyotakuSticks'] as num?)?.toInt() ?? 0,
    );
    final resultPlayers = <String, dynamic>{};
    for (final entry in result.entries) {
      final member = memberSnapshots[entry.key]?.data();
      resultPlayers[entry.key] = {
        'displayName': member?['displayName'] as String? ?? 'ユーザー',
        'score': entry.value.score,
        'rank': entry.value.rank,
        'point': entry.value.point,
      };
    }
    return {
      'tableId': tableId,
      'tableName': tableName,
      'playerCount': playerUids.length,
      'players': resultPlayers,
      'settings': {
        'startingPoints': startingPoints,
        'returnPoints': returnPoints,
        'uma': uma,
        'rounding': rounding,
        'allowNegativePoints': settings['allowNegativePoints'] != false,
      },
      'kyotakuSticks': (game['kyotakuSticks'] as num?)?.toInt() ?? 0,
      'settledBy': uid,
      'completedAt': completedAt,
    };
  }

  Map<String, dynamic> _buildInitialGameState({
    required int playerCount,
    required Object? rawSeats,
    required Object? settings,
    required String uid,
  }) {
    final seatFields = playerCount == 3
        ? const ['east', 'south', 'west']
        : const ['east', 'south', 'west', 'north'];
    final seatedUids = [
      for (final field in seatFields)
        if (rawSeats is Map && rawSeats[field] is String)
          rawSeats[field] as String,
    ];
    if (seatedUids.length != playerCount ||
        seatedUids.toSet().length != playerCount) {
      throw StateError('全員が着席してから対局を開始してください。');
    }
    if (!seatedUids.contains(uid)) {
      throw StateError('対局者だけが対局を開始できます。');
    }
    final startingPoints = settings is Map
        ? (settings['startingPoints'] as num?)?.toInt() ?? 25000
        : 25000;
    final initialPlayers = <String, dynamic>{
      for (final seatedUid in seatedUids)
        seatedUid: {'score': startingPoints, 'isRiichi': false},
    };
    return {
      'round': {'wind': 'east', 'number': 1, 'honba': 0, 'seq': 1},
      'kyotakuSticks': 0,
      // 対局開始時の親順を保存し、精算時の同点判定に使用する。
      'dealerOrder': seatedUids,
      'players': initialPlayers,
    };
  }

  @override
  Future<void> toggleRiichi(String tableId, String uid, {String? gameId}) async {
    final tableRef = _firestore.collection('tables').doc(tableId);
    final memberRef = tableRef.collection('members').doc(uid);
    final targetRef =
        gameId != null ? tableRef.collection('games').doc(gameId) : tableRef;
    final stateField = gameId != null ? 'state' : 'game';
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(targetRef);
      final memberSnapshot = await transaction.get(memberRef);
      if (!snapshot.exists || snapshot.data()?['status'] != 'playing') {
        throw StateError('対局中のゲームが見つかりません。');
      }
      if (!memberSnapshot.exists) throw StateError('卓の参加者だけがリーチできます。');
      final data = snapshot.data()!;
      final seats = data['seats'];
      if (seats is! Map || !seats.values.contains(uid)) {
        throw StateError('対局者だけがリーチできます。');
      }
      final rawGame = data[stateField];
      if (rawGame is! Map) throw StateError('対局情報を取得できません。');
      final nextGame = _applyToggleRiichi(Map<String, dynamic>.from(rawGame), uid);
      transaction.update(targetRef, {
        stateField: nextGame,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> createScoreRequest(
    String tableId,
    String winnerUid,
    Map<String, int> payments,
    bool isTsumo,
    int kyotakuAmount, {
    String? gameId,
  }) async {
    final tableRef = _firestore.collection('tables').doc(tableId);
    final targetRef =
        gameId != null ? tableRef.collection('games').doc(gameId) : tableRef;
    final stateField = gameId != null ? 'state' : 'game';
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(targetRef);
      final data = snapshot.data();
      if (!snapshot.exists || data?['status'] != 'playing') {
        throw StateError('対局中のゲームが見つかりません。');
      }
      final gameRaw = data?[stateField];
      final seatsRaw = data?['seats'];
      if (gameRaw is! Map || seatsRaw is! Map) {
        throw StateError('対局情報を取得できません。');
      }
      final nextGame = _applyCreateScoreRequest(
        Map<String, dynamic>.from(gameRaw),
        seatsRaw,
        winnerUid,
        payments,
        isTsumo,
        kyotakuAmount,
      );
      transaction.update(targetRef, {
        stateField: nextGame,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> cancelScoreRequest(
    String tableId,
    String winnerUid, {
    String? gameId,
  }) async {
    final tableRef = _firestore.collection('tables').doc(tableId);
    final targetRef =
        gameId != null ? tableRef.collection('games').doc(gameId) : tableRef;
    final stateField = gameId != null ? 'state' : 'game';
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(targetRef);
      final data = snapshot.data();
      if (!snapshot.exists || data?['status'] != 'playing') {
        throw StateError('対局中のゲームが見つかりません。');
      }
      final gameRaw = data?[stateField];
      if (gameRaw is! Map) throw StateError('対局情報を取得できません。');
      final nextGame =
          _applyCancelScoreRequest(Map<String, dynamic>.from(gameRaw), winnerUid);
      if (nextGame == null) return;
      transaction.update(targetRef, {
        stateField: nextGame,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> confirmScorePayment(
    String tableId,
    String payerUid, {
    String? gameId,
  }) async {
    final tableRef = _firestore.collection('tables').doc(tableId);
    final targetRef =
        gameId != null ? tableRef.collection('games').doc(gameId) : tableRef;
    final stateField = gameId != null ? 'state' : 'game';
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(targetRef);
      final data = snapshot.data();
      if (!snapshot.exists || data?['status'] != 'playing') {
        throw StateError('対局中のゲームが見つかりません。');
      }
      final seats = data?['seats'];
      if (seats is! Map || !seats.values.contains(payerUid)) {
        throw StateError('対局者だけが点数を支払えます。');
      }
      final gameRaw = data?[stateField];
      if (gameRaw is! Map) throw StateError('対局情報を取得できません。');
      final nextGame =
          _applyConfirmScorePayment(Map<String, dynamic>.from(gameRaw), payerUid);
      transaction.update(targetRef, {
        stateField: nextGame,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }


  @override
  Future<void> declareDraw(String tableId, String uid, bool isTenpai, {String? gameId}) async {
    final tableRef = _firestore.collection('tables').doc(tableId);
    final targetRef = gameId != null ? tableRef.collection('games').doc(gameId) : tableRef;
    final stateField = gameId != null ? 'state' : 'game';
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(targetRef);
      final data = snapshot.data();
      final seats = data?['seats'];
      final rawState = data?[stateField];
      if (!snapshot.exists || data?['status'] != 'playing' || seats is! Map || rawState is! Map) {
        throw StateError('対局中のゲームが見つかりません。');
      }
      if (!seats.values.contains(uid)) throw StateError('対局者だけがテンパイ・ノーテンを宣言できます。');
      final state = Map<String, dynamic>.from(rawState);
      if (state['pendingSettlement'] is Map || state['roundAdvance'] is Map || state['drawSettlement'] is Map) {
        throw StateError('前局の処理が完了してから流局を宣言してください。');
      }
      final declarations = <String, bool>{
        if (state['drawDeclarations'] is Map)
          for (final entry in (state['drawDeclarations'] as Map).entries)
            entry.key.toString(): entry.value == true,
      };
      declarations[uid] = isTenpai;
      final playerUids = seats.values.whereType<String>().toList();
      state['drawDeclarations'] = declarations;
      if (playerUids.every(declarations.containsKey)) {
        final result = DrawSettlement.calculate(
          declarations: declarations,
          playerUids: playerUids,
          dealerUid: seats['east'] as String,
        );
        if (!result.requiresPayment) {
          state['roundAdvance'] = {'dealerContinues': result.dealerContinues, 'reason': 'draw'};
        } else {
          state['drawSettlement'] = {
            'transfers': result.transfers,
            'pendingPayers': result.transfers.keys.toList(),
            'dealerContinues': result.dealerContinues,
          };
        }
      }
      transaction.update(targetRef, {stateField: state, 'updatedAt': FieldValue.serverTimestamp()});
    });
  }

  @override
  Future<void> confirmDrawPayment(String tableId, String payerUid, {String? gameId}) async {
    final tableRef = _firestore.collection('tables').doc(tableId);
    final targetRef = gameId != null ? tableRef.collection('games').doc(gameId) : tableRef;
    final stateField = gameId != null ? 'state' : 'game';
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(targetRef);
      final data = snapshot.data();
      final rawState = data?[stateField];
      if (!snapshot.exists || data?['status'] != 'playing' || rawState is! Map) {
        throw StateError('対局中のゲームが見つかりません。');
      }
      final state = Map<String, dynamic>.from(rawState);
      final rawSettlement = state['drawSettlement'];
      if (rawSettlement is! Map) throw StateError('確定待ちの流局時支払はありません。');
      final settlement = Map<String, dynamic>.from(rawSettlement);
      final rawTransfers = settlement['transfers'];
      final rawPending = settlement['pendingPayers'];
      if (rawTransfers is! Map || rawTransfers[payerUid] is! Map || rawPending is! List || !rawPending.contains(payerUid)) {
        throw StateError('この流局時支払は既に完了しているか、対象外です。');
      }
      final playersRaw = state['players'];
      if (playersRaw is! Map) throw StateError('プレイヤー情報を取得できません。');
      final players = Map<String, dynamic>.from(playersRaw);
      final payerRaw = players[payerUid];
      if (payerRaw is! Map) throw StateError('支払者の情報を取得できません。');
      final payer = Map<String, dynamic>.from(payerRaw);
      final transfers = Map<String, dynamic>.from(rawTransfers[payerUid] as Map);
      final total = transfers.values.fold<int>(0, (sum, value) => sum + (value as num).toInt());
      payer['score'] = ((payer['score'] as num?)?.toInt() ?? 0) - total;
      players[payerUid] = payer;
      for (final entry in transfers.entries) {
        final recipientRaw = players[entry.key];
        if (recipientRaw is! Map) throw StateError('受取者の情報を取得できません。');
        final recipient = Map<String, dynamic>.from(recipientRaw);
        recipient['score'] = ((recipient['score'] as num?)?.toInt() ?? 0) + (entry.value as num).toInt();
        players[entry.key] = recipient;
      }
      state['players'] = players;
      final remaining = rawPending.whereType<String>().where((uid) => uid != payerUid).toList();
      if (remaining.isEmpty) {
        state.remove('drawSettlement');
        state.remove('drawDeclarations');
        state['roundAdvance'] = {'dealerContinues': settlement['dealerContinues'] == true, 'reason': 'draw'};
      } else {
        settlement['pendingPayers'] = remaining;
        state['drawSettlement'] = settlement;
      }
      transaction.update(targetRef, {stateField: state, 'updatedAt': FieldValue.serverTimestamp()});
    });
  }

  @override
  Future<void> advanceRound(
    String tableId,
    String uid, {
    String? gameId,
  }) async {
    final tableRef = _firestore.collection('tables').doc(tableId);
    final memberRef = tableRef.collection('members').doc(uid);
    final targetRef =
        gameId != null ? tableRef.collection('games').doc(gameId) : tableRef;
    final stateField = gameId != null ? 'state' : 'game';
    debugPrint(
      '[tenbo][advanceRound] start tableId=$tableId gameId=$gameId '
      'path=${targetRef.path} stateField=$stateField uid=$uid',
    );
    try {
      await _firestore.runTransaction((transaction) async {
        final snapshot = await transaction.get(targetRef);
        final memberSnapshot = await transaction.get(memberRef);
        final data = snapshot.data();
        final rawGame = data?[stateField];
        debugPrint(
          '[tenbo][advanceRound] snapshot exists=${snapshot.exists} '
          'status=${data?['status']} memberExists=${memberSnapshot.exists} '
          'stateKeys=${rawGame is Map ? rawGame.keys.toList() : null} '
          'roundAdvance=${rawGame is Map ? rawGame['roundAdvance'] : null} '
          'drawDeclarationKeys=${rawGame is Map && rawGame['drawDeclarations'] is Map ? (rawGame['drawDeclarations'] as Map).keys.toList() : null}',
        );
        if (!snapshot.exists || data?['status'] != 'playing') {
          throw StateError('対局中のゲームが見つかりません。');
        }
        if (!memberSnapshot.exists) throw StateError('卓の参加者だけが次局へ進められます。');
        final rawSeats = data?['seats'];
        if (rawSeats is! Map || !rawSeats.values.contains(uid) || rawGame is! Map) {
          throw StateError('対局情報を取得できません。');
        }
        final next = _applyAdvanceRound(
          Map<String, dynamic>.from(rawGame),
          rawSeats,
          (data?['playerCount'] as num?)?.toInt() ?? 4,
        );
        debugPrint(
          '[tenbo][advanceRound] update path=${targetRef.path} '
          'nextRound=${next['state']['round']} '
          'clearedDrawDeclarations=${rawGame['drawDeclarations'] != null}',
        );
        final updates = <String, dynamic>{
          stateField: next['state'],
          'updatedAt': FieldValue.serverTimestamp(),
        };
        final advanceRaw = rawGame['roundAdvance'];
        final dealerContinues =
            advanceRaw is Map && advanceRaw['dealerContinues'] == true;
        // 親継続時は座席が変わらないため、seats 自体を更新対象に含めない。
        // Firestore Rules 側でも座席情報の不必要な書き換えを発生させない。
        if (!dealerContinues) {
          updates['seats'] = next['seats'];
        }
        debugPrint(
          '[tenbo][advanceRound] writeFields=${updates.keys.toList()} '
          'dealerContinues=$dealerContinues',
        );
        transaction.update(targetRef, updates);
      });
      debugPrint('[tenbo][advanceRound] success path=${targetRef.path}');
    } catch (error, stackTrace) {
      debugPrint(
        '[tenbo][advanceRound] failed path=${targetRef.path} '
        'errorType=${error.runtimeType} error=$error',
      );
      debugPrintStack(
        label: '[tenbo][advanceRound] stack trace',
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  @override
  Future<void> settleGame(
    String tableId,
    String uid, {
    String? gameId,
  }) async {
    final tableRef = _firestore.collection('tables').doc(tableId);
    final targetRef =
        gameId != null ? tableRef.collection('games').doc(gameId) : tableRef;
    final stateField = gameId != null ? 'state' : 'game';
    final gameRecordRef = gameId == null ? tableRef.collection('Game').doc() : null;
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(targetRef);
      final data = snapshot.data();
      if (!snapshot.exists || data?['status'] != 'playing') {
        throw StateError('精算できる対局中のゲームが見つかりません。');
      }
      final seats = data?['seats'];
      final gameRaw = data?[stateField];
      if (seats is! Map || !seats.values.contains(uid) || gameRaw is! Map) {
        throw StateError('対局者だけが精算できます。');
      }
      final game = Map<String, dynamic>.from(gameRaw);
      if (game['pendingSettlement'] is Map ||
          game['roundAdvance'] is! Map ||
          game['roundAdvance']['dealerContinues'] is! bool) {
        throw StateError('次局へ進める状態になってから精算してください。');
      }
      final settingsRaw = data?['settings'];
      if (settingsRaw is! Map) {
        throw StateError('精算に必要な対局情報を取得できません。');
      }
      final playerCount = (data?['playerCount'] as num?)?.toInt() ?? 4;
      final playerUids = seats.values.whereType<String>().toList();
      final memberSnapshots = <String, DocumentSnapshot<Map<String, dynamic>>>{};
      for (final playerUid in playerUids) {
        final memberRef = tableRef.collection('members').doc(playerUid);
        memberSnapshots[playerUid] = await transaction.get(memberRef);
      }
      final completedAt = FieldValue.serverTimestamp();
      final resultPayload = _buildSettlementResult(
        tableId: tableId,
        tableName: (data?['tableName'] ?? data?['name']) as String? ?? '',
        uid: uid,
        playerCount: playerCount,
        seats: seats,
        game: game,
        settingsRaw: settingsRaw,
        memberSnapshots: memberSnapshots,
        completedAt: completedAt,
      );
      if (gameId != null) {
        transaction.update(targetRef, {
          'status': 'completed',
          'result': resultPayload,
          'updatedAt': completedAt,
        });
      } else {
        transaction.set(gameRecordRef!, resultPayload);
        transaction.update(tableRef, {
          'status': 'completed',
          'latestGameId': gameRecordRef.id,
          'result': FieldValue.delete(),
          'updatedAt': completedAt,
        });
      }
    });
  }

  @override
  Future<void> returnToLobby(String tableId, String uid) async {
    final tableRef = _firestore.collection('tables').doc(tableId);
    final memberRef = tableRef.collection('members').doc(uid);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(tableRef);
      final memberSnapshot = await transaction.get(memberRef);
      final data = snapshot.data();
      if (!snapshot.exists || data?['status'] != 'completed') {
        throw StateError('次の対局を開始できる状態ではありません。');
      }
      final seats = data?['seats'];
      if (!memberSnapshot.exists || seats is! Map || !seats.values.contains(uid)) {
        throw StateError('対局者だけがロビーへ戻れます。');
      }
      // 精算機能導入前の結果も、ロビーへ戻るタイミングでGame履歴へ移す。
      final legacyResult = data?['result'];
      if (legacyResult is Map) {
        final settings = data?['settings'];
        final legacyRef = tableRef.collection('Game').doc('legacy-' + tableId);
        transaction.set(legacyRef, {
          'tableId': tableId,
          'tableName': data?['name'] as String? ?? '',
          'playerCount': (data?['playerCount'] as num?)?.toInt() ?? 4,
          'players': legacyResult['players'] is Map
              ? Map<String, dynamic>.from(legacyResult['players'] as Map)
              : <String, dynamic>{},
          'settings': settings is Map
              ? Map<String, dynamic>.from(settings)
              : <String, dynamic>{},
          'kyotakuSticks': (legacyResult['kyotakuSticks'] as num?)?.toInt() ?? 0,
          'settledBy': legacyResult['settledBy'] as String? ?? uid,
          'completedAt': legacyResult['completedAt'] ?? FieldValue.serverTimestamp(),
        });
      }
      transaction.update(tableRef, {
        'status': 'waiting',
        'game': FieldValue.delete(),
        'latestGameId': FieldValue.delete(),
        'result': FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> startGame(String tableId, String uid, {String? gameId}) async {
    final tableRef = _firestore.collection('tables').doc(tableId);
    final memberRef = tableRef.collection('members').doc(uid);
    final targetRef =
        gameId != null ? tableRef.collection('games').doc(gameId) : tableRef;
    final stateField = gameId != null ? 'state' : 'game';

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(targetRef);
      final memberSnapshot = await transaction.get(memberRef);
      if (!snapshot.exists || snapshot.data()?['status'] != 'waiting') {
        throw StateError('対局を開始できるロビーが見つかりません。');
      }
      if (!memberSnapshot.exists) {
        throw StateError('卓の参加者だけが対局を開始できます。');
      }

      final data = snapshot.data()!;
      final initialState = _buildInitialGameState(
        playerCount: (data['playerCount'] as num?)?.toInt() ?? 4,
        rawSeats: data['seats'],
        settings: data['settings'],
        uid: uid,
      );
      transaction.update(targetRef, {
        'status': 'playing',
        stateField: initialState,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> assignSeat(String tableId, String wind, String uid) async {
    const fieldByWind = {'東': 'east', '南': 'south', '西': 'west', '北': 'north'};
    final field = fieldByWind[wind];
    if (field == null) throw ArgumentError.value(wind, 'wind', '不正な座席です。');
    final tableRef = _firestore.collection('tables').doc(tableId);
    final memberRef = tableRef.collection('members').doc(uid);

    await _firestore.runTransaction((transaction) async {
      final tableSnapshot = await transaction.get(tableRef);
      final memberSnapshot = await transaction.get(memberRef);
      if (!tableSnapshot.exists || tableSnapshot.data()?['status'] != 'waiting') {
        throw StateError('座席を変更できるロビーが見つかりません。');
      }
      if (!memberSnapshot.exists) {
        throw StateError('卓の参加者だけが対局者になれます。');
      }

      final data = tableSnapshot.data()!;
      final playerCount = (data['playerCount'] as num?)?.toInt() ?? 4;
      if (playerCount == 3 && wind == '北') {
        throw StateError('三人麻雀では北の席を使用できません。');
      }
      final rawSeats = data['seats'];
      final seats = <String, dynamic>{
        'east': rawSeats is Map ? rawSeats['east'] : null,
        'south': rawSeats is Map ? rawSeats['south'] : null,
        'west': rawSeats is Map ? rawSeats['west'] : null,
        'north': rawSeats is Map ? rawSeats['north'] : null,
      };
      if (seats[field] == uid) return;
      for (final key in seats.keys) {
        if (seats[key] == uid) seats[key] = null;
      }
      seats[field] = uid;
      transaction.update(tableRef, {
        'seats': seats,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }


  Future<void> _updateSeatArrangement(
    String tableId,
    String uid,
    int playerCount,
    Map<String, String?> Function(Map<String, String?> current) arrange, {
    String? gameId,
  }) async {
    final tableRef = _firestore.collection('tables').doc(tableId);
    final memberRef = tableRef.collection('members').doc(uid);
    final targetRef =
        gameId != null ? tableRef.collection('games').doc(gameId) : tableRef;

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(targetRef);
      final memberSnapshot = await transaction.get(memberRef);
      if (!snapshot.exists || snapshot.data()?['status'] != 'waiting') {
        throw StateError('座席を変更できるロビーが見つかりません。');
      }
      if (!memberSnapshot.exists) {
        throw StateError('卓の参加者だけが起家を決められます。');
      }

      final data = snapshot.data()!;
      final actualPlayerCount = (data['playerCount'] as num?)?.toInt() ?? 4;
      if (actualPlayerCount != playerCount) {
        throw StateError('対局人数が変更されています。画面を更新してください。');
      }
      final current = _normalizeSeats(data['seats']);
      if (!current.values.contains(uid)) {
        throw StateError('起家を決めるには、先に対局者の席に入ってください。');
      }

      final nextSeats = arrange(current);
      transaction.update(targetRef, {
        'seats': nextSeats,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> randomizeSeats(
    String tableId,
    int playerCount,
    String uid, {
    String? gameId,
  }) {
    return _updateSeatArrangement(
      tableId,
      uid,
      playerCount,
      (current) => SeatArrangement.randomize(current, playerCount),
      gameId: gameId,
    );
  }

  @override
  Future<void> chooseDealer(
    String tableId,
    int playerCount,
    String uid, {
    String? gameId,
  }) {
    return _updateSeatArrangement(
      tableId,
      uid,
      playerCount,
      (current) => SeatArrangement.chooseDealer(current, playerCount),
      gameId: gameId,
    );
  }

  @override
  Stream<List<TableMember>> watchMembers(String tableId) {
    return _firestore
        .collection('tables')
        .doc(tableId)
        .collection('members')
        .orderBy('joinedAt')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => TableMember.fromDocument(doc.id, doc.data()))
              .toList(),
        );
  }
}


/// 東南西北の座席配置を計算する純粋ロジック。
class SeatArrangement {
  static const _winds = ['east', 'south', 'west', 'north'];

  static Map<String, String?> randomize(
    Map<String, String?> current,
    int playerCount, {
    Random? random,
  }) {
    final winds = _winds.take(playerCount == 3 ? 3 : 4).toList();
    final players = winds
        .map((wind) => current[wind])
        .whereType<String>()
        .toList()
      ..shuffle(random ?? Random());
    final result = <String, String?>{for (final wind in _winds) wind: null};
    for (var index = 0; index < players.length; index++) {
      result[winds[index]] = players[index];
    }
    return result;
  }

  static Map<String, String?> chooseDealer(
    Map<String, String?> current,
    int playerCount, {
    Random? random,
  }) {
    final winds = _winds.take(playerCount == 3 ? 3 : 4).toList();
    final result = {for (final wind in _winds) wind: current[wind]};
    final occupiedIndexes = [
      for (var index = 0; index < winds.length; index++)
        if (result[winds[index]] != null) index,
    ];
    if (occupiedIndexes.isEmpty) {
      throw StateError('起家を決めるには、先に対局者の席に入ってください。');
    }

    final dealerIndex = occupiedIndexes[(random ?? Random()).nextInt(occupiedIndexes.length)];
    final rotated = [
      for (var offset = 0; offset < winds.length; offset++)
        result[winds[(dealerIndex + offset) % winds.length]],
    ];
    for (var index = 0; index < winds.length; index++) {
      result[winds[index]] = rotated[index];
    }
    if (playerCount == 3) result['north'] = null;
    return result;
  }
}

class TableRepository {
  TableRepository({TableAuth? auth, TableStore? store})
      : _auth = auth ?? FirebaseTableAuth(),
        _store = store ?? FirestoreTableStore();

  final TableAuth _auth;
  final TableStore _store;

  String? get currentUserUid => _auth.currentUser?.uid;

  String _displayName(TableUser user) {
    final name = user.displayName?.trim();
    if (name != null && name.isNotEmpty) return name;
    final email = user.email?.trim();
    if (email != null && email.isNotEmpty) return email;
    return 'ユーザー';
  }

  Future<String> createTable({
    required String name,
    required int playerCount,
    required Map<String, dynamic> settings,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('卓を作成するにはログインが必要です。');
    final ownerName = _displayName(user);
    return _store.addTable(
      {
        'name': name.trim(),
        'ownerUid': user.uid,
        'ownerName': ownerName,
        'playerCount': playerCount,
        'memberCount': 1,
        'seats': {'east': null, 'south': null, 'west': null, 'north': null},
        'status': 'waiting',
        'settings': settings,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      },
      ownerUid: user.uid,
      ownerName: ownerName,
    );
  }

  Future<TableInfo?> findWaitingTableById(String tableId) async {
    if (_auth.currentUser == null) {
      throw StateError('卓に参加するにはログインが必要です。');
    }
    final normalizedTableId = tableId.trim();
    if (normalizedTableId.isEmpty) {
      throw ArgumentError.value(tableId, 'tableId', '卓IDを入力してください。');
    }
    return _store.findWaitingTableById(normalizedTableId);
  }

  Future<String?> findWaitingGameId(String tableId) {
    if (_auth.currentUser == null) {
      throw StateError('ゲームを検索するにはログインが必要です。');
    }
    return _store.findWaitingGameId(tableId);
  }

  Future<TableInfo?> findPlayingTableForCurrentUser() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('対局中の卓を確認するにはログインが必要です。');
    }
    return findPlayingTableForUser(user.uid);
  }

  /// 認証状態から受け取った UID を使って、参加中の対局を検索する。
  Future<TableInfo?> findPlayingTableForUser(String uid) {
    if (uid.isEmpty) {
      throw ArgumentError.value(uid, 'uid', 'ユーザーIDが空です。');
    }
    return _store.findPlayingTableForUser(uid);
  }

  Future<void> joinWaitingTable(String tableId) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('卓に参加するにはログインが必要です。');
    final normalizedTableId = tableId.trim();
    if (normalizedTableId.isEmpty) {
      throw ArgumentError.value(tableId, 'tableId', '卓IDを入力してください。');
    }
    await _store.joinWaitingTable(
      normalizedTableId,
      uid: user.uid,
      displayName: _displayName(user),
    );
  }

  Future<String> createGame(String tableId) async {
    final uid = currentUserUid;
    if (uid == null) throw StateError('ゲームを作成するにはログインが必要です。');
    return _store.createGame(tableId, uid);
  }

  Stream<List<GameInfo>> watchGames(String tableId) {
    if (_auth.currentUser == null) {
      return Stream.error(StateError('ゲーム一覧を表示するにはログインが必要です。'));
    }
    return _store.watchGames(tableId);
  }

  Stream<GameInfo?> watchGame(String tableId, String gameId) {
    if (_auth.currentUser == null) {
      return Stream.error(StateError('ゲーム情報を表示するにはログインが必要です。'));
    }
    return _store.watchGame(tableId, gameId);
  }

  Future<void> joinGame(String tableId, String gameId, String wind) async {
    final uid = currentUserUid;
    if (uid == null) throw StateError('ゲームに参加するにはログインが必要です。');
    await _store.joinGame(tableId, gameId, wind, uid);
  }

  Future<void> leaveGame(String tableId, String gameId) async {
    final uid = currentUserUid;
    if (uid == null) throw StateError('ゲームから退出するにはログインが必要です。');
    await _store.leaveGame(tableId, gameId, uid);
  }

  Stream<List<TableMember>> watchMembers(String tableId) {
    if (_auth.currentUser == null) {
      return Stream.error(StateError('ロビーを表示するにはログインが必要です。'));
    }
    return _store.watchMembers(tableId);
  }

  Stream<Map<String, String?>> watchSeats(String tableId, {String? gameId}) {
    if (_auth.currentUser == null) {
      return Stream.error(StateError('ロビーを表示するにはログインが必要です。'));
    }
    return gameId == null
        ? _store.watchSeats(tableId)
        : _store.watchSeats(tableId, gameId: gameId);
  }

  Stream<String> watchStatus(String tableId, {String? gameId}) {
    if (_auth.currentUser == null) return Stream.error(StateError('卓の状態を取得するにはログインが必要です。'));
    return gameId == null
        ? _store.watchStatus(tableId)
        : _store.watchStatus(tableId, gameId: gameId);
  }

  Stream<GameState> watchGameState(String tableId, {String? gameId}) {
    if (_auth.currentUser == null) return Stream.error(StateError('対局情報を取得するにはログインが必要です。'));
    return _store.watchGameState(tableId, gameId: gameId);
  }

  Future<void> createScoreRequest(
    String tableId, {
    String? gameId,
    required String winnerUid,
    required Map<String, int> payments,
    required bool isTsumo,
    required int kyotakuAmount,
  }) async {
    final uid = currentUserUid;
    if (uid == null) throw StateError('点数請求にはログインが必要です。');
    if (uid != winnerUid) throw StateError('和了者本人だけが点数請求できます。');
    await _store.createScoreRequest(
      tableId,
      winnerUid,
      payments,
      isTsumo,
      kyotakuAmount,
      gameId: gameId,
    );
  }

  Future<void> cancelScoreRequest(String tableId, {String? gameId}) async {
    final uid = currentUserUid;
    if (uid == null) throw StateError('点数請求の取消にはログインが必要です。');
    await _store.cancelScoreRequest(tableId, uid, gameId: gameId);
  }

  Future<void> confirmScorePayment(String tableId, {String? gameId}) async {
    final uid = currentUserUid;
    if (uid == null) throw StateError('点数を支払うにはログインが必要です。');
    await _store.confirmScorePayment(tableId, uid, gameId: gameId);
  }

  Future<void> settleGame(String tableId, {String? gameId}) async {
    final uid = currentUserUid;
    if (uid == null) throw StateError('精算するにはログインが必要です。');
    await _store.settleGame(tableId, uid, gameId: gameId);
  }

  Stream<List<GameResultRecord>> watchGameResults(String tableId) {
    if (_auth.currentUser == null) {
      return Stream.error(StateError('対局結果を取得するにはログインが必要です。'));
    }
    return _store.watchGameResults(tableId);
  }

  Future<void> returnToLobby(String tableId) async {
    final uid = currentUserUid;
    if (uid == null) throw StateError('ロビーへ戻るにはログインが必要です。');
    await _store.returnToLobby(tableId, uid);
  }

  Future<void> declareDraw(String tableId, bool isTenpai, {String? gameId}) async {
    final uid = currentUserUid;
    if (uid == null) throw StateError('流局を宣言するにはログインが必要です。');
    await _store.declareDraw(tableId, uid, isTenpai, gameId: gameId);
  }

  Future<void> confirmDrawPayment(String tableId, {String? gameId}) async {
    final uid = currentUserUid;
    if (uid == null) throw StateError('流局時の点数を支払うにはログインが必要です。');
    await _store.confirmDrawPayment(tableId, uid, gameId: gameId);
  }

  Future<void> advanceRound(String tableId, {String? gameId}) async {
    final uid = currentUserUid;
    if (uid == null) throw StateError('次局へ進むにはログインが必要です。');
    await _store.advanceRound(tableId, uid, gameId: gameId);
  }

  Future<void> toggleRiichi(String tableId, {String? gameId}) async {
    final uid = currentUserUid;
    if (uid == null) throw StateError('リーチするにはログインが必要です。');
    await _store.toggleRiichi(tableId, uid, gameId: gameId);
  }

  Future<void> startGame(String tableId, {String? gameId}) async {
    final uid = currentUserUid;
    if (uid == null) throw StateError('対局を開始するにはログインが必要です。');
    await _store.startGame(tableId, uid, gameId: gameId);
  }

  Future<void> assignSeat(String tableId, String wind) async {
    final uid = currentUserUid;
    if (uid == null) throw StateError('座席を変更するにはログインが必要です。');
    await _store.assignSeat(tableId, wind, uid);
  }

  Future<void> randomizeSeats(String tableId, int playerCount, {String? gameId}) async {
    final uid = currentUserUid;
    if (uid == null) throw StateError('起家を決めるにはログインが必要です。');
    await _store.randomizeSeats(tableId, playerCount, uid, gameId: gameId);
  }

  Future<void> chooseDealer(String tableId, int playerCount, {String? gameId}) async {
    final uid = currentUserUid;
    if (uid == null) throw StateError('起家を決めるにはログインが必要です。');
    await _store.chooseDealer(tableId, playerCount, uid, gameId: gameId);
  }
}
