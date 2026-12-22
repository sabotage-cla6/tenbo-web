import 'package:cloud_firestore/cloud_firestore.dart';

/// 卓から独立した1ゲームのドキュメントモデル。
///
/// Firestore では `tables/{tableId}/games/{gameId}` に保存する。
/// 卓の情報（tableId / tableName）を参照として保持しつつ、
/// ルール・参加人数・座席・対局状態はゲームごとに管理する。
class GameInfo {
  GameInfo({
    required this.id,
    required this.tableId,
    required this.tableName,
    required this.playerCount,
    required Map<String, dynamic> settings,
    required this.status,
    required Map<String, String?> seats,
    required Map<String, dynamic> state,
    this.createdAt,
    this.updatedAt,
    Map<String, dynamic>? result,
  })  : result = result == null ? null : Map<String, dynamic>.from(result),
        settings = Map<String, dynamic>.from(settings),
        seats = Map<String, String?>.from(seats),
        state = Map<String, dynamic>.from(state);

  final String id;
  final String tableId;
  final String tableName;

  /// このゲーム固有のルール設定。
  final Map<String, dynamic> settings;

  /// 3人麻雀なら3、4人麻雀なら4。
  final int playerCount;

  /// waiting / playing / completed
  final String status;

  /// east / south / west / north の各席に割り当てられた UID。
  final Map<String, String?> seats;

  /// 局・持ち点・供託・点数請求など、対局進行に関する状態。
  ///
  /// GameState.fromMap に渡せる形式で保持する。
  final Map<String, dynamic> state;

  /// 精算結果。対局終了後も履歴として保持する。
  final Map<String, dynamic>? result;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory GameInfo.fromDocument(
    String id,
    Map<String, dynamic> data,
  ) {
    final rawSettings = data['settings'];
    final rawSeats = data['seats'];
    final rawState = data['state'];

    return GameInfo(
      id: id,
      tableId: data['tableId'] as String? ?? '',
      tableName: data['tableName'] as String? ?? '',
      playerCount: (data['playerCount'] as num?)?.toInt() ?? 4,
      settings: rawSettings is Map
          ? Map<String, dynamic>.from(rawSettings)
          : const <String, dynamic>{},
      status: data['status'] as String? ?? 'waiting',
      seats: _seatsFrom(rawSeats),
      state: rawState is Map
          ? Map<String, dynamic>.from(rawState)
          : const <String, dynamic>{},
      result: data['result'] is Map
          ? Map<String, dynamic>.from(data['result'] as Map)
          : null,
      createdAt: _dateTimeFrom(data['createdAt']),
      updatedAt: _dateTimeFrom(data['updatedAt']),
    );
  }

  /// 指定したユーザーが現在のゲームに着席しているか返す。
  bool isSeated(String uid) => seats.values.contains(uid);

  /// 現在着席している人数を返す。
  int get seatedCount => seats.values.whereType<String>().length;

  /// UI表示用の風（東・南・西・北）キーへ変換した座席マップを返す。
  Map<String, String?> get windSeats => {
        '東': seats['east'],
        '南': seats['south'],
        '西': seats['west'],
        '北': seats['north'],
      };

  /// 既存の GameState.fromMap に渡せる形式へ変換する。
  ///
  /// ゲームドキュメントでは対局状態と座席・進行状態を別フィールドで
  /// 管理するため、読み取り時にここで統合する。
  Map<String, dynamic> toGameStateMap() => {
        ...Map<String, dynamic>.from(state),
        'status': status,
        'seats': Map<String, String?>.from(seats),
      };

  /// Firestore ドキュメントへ保存するデータを返す。
  ///
  /// サーバー時刻を設定する場合は、呼び出し側で createdAt / updatedAt を
  /// FieldValue.serverTimestamp() に差し替える。
  Map<String, dynamic> toDocument() => {
        'tableId': tableId,
        'tableName': tableName,
        'playerCount': playerCount,
        'settings': Map<String, dynamic>.from(settings),
        'status': status,
        'seats': Map<String, String?>.from(seats),
        'state': Map<String, dynamic>.from(state),
        if (result != null) 'result': Map<String, dynamic>.from(result!),
        if (createdAt != null) 'createdAt': Timestamp.fromDate(createdAt!),
        if (updatedAt != null) 'updatedAt': Timestamp.fromDate(updatedAt!),
      };


  static Map<String, String?> _seatsFrom(Object? rawSeats) {
    final seats = <String, String?>{
      'east': null,
      'south': null,
      'west': null,
      'north': null,
    };
    if (rawSeats is Map) {
      for (final entry in rawSeats.entries) {
        seats[entry.key.toString()] = entry.value as String?;
      }
    }
    return seats;
  }

  static DateTime? _dateTimeFrom(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}
