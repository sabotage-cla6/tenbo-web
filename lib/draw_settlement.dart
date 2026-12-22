/// 流局時のテンパイ・ノーテン罰符を計算する純粋ロジック。
class DrawSettlement {
  const DrawSettlement({
    required this.transfers,
    required this.dealerContinues,
  });

  /// 支払者 UID -> 受取者 UID -> 支払額。
  final Map<String, Map<String, int>> transfers;
  final bool dealerContinues;

  bool get requiresPayment => transfers.isNotEmpty;

  /// テンパイ宣言を受け取り、ノーテン罰符の受け渡しを算出する。
  ///
  /// 四人麻雀は合計3,000点、三人麻雀は合計2,000点を移動する。
  /// 全員テンパイ・全員ノーテンの場合は点数移動なし。
  static DrawSettlement calculate({
    required Map<String, bool> declarations,
    required List<String> playerUids,
    required String dealerUid,
  }) {
    if (playerUids.length != 3 && playerUids.length != 4) {
      throw ArgumentError('プレイヤー数は3人または4人である必要があります。');
    }
    if (playerUids.toSet().length != playerUids.length ||
        !playerUids.contains(dealerUid)) {
      throw ArgumentError('プレイヤーまたは親の情報が不正です。');
    }
    if (declarations.length != playerUids.length ||
        !playerUids.every(declarations.containsKey)) {
      throw StateError('全員のテンパイ・ノーテン宣言が必要です。');
    }

    final tenpai = playerUids.where((uid) => declarations[uid]!).toList();
    final noten = playerUids.where((uid) => !declarations[uid]!).toList();
    final transfers = <String, Map<String, int>>{};
    if (tenpai.isNotEmpty && noten.isNotEmpty) {
      final pool = playerUids.length == 4 ? 3000 : 2000;
      final amountPerNoten = pool ~/ noten.length;
      final amountPerTenpai = pool ~/ tenpai.length;
      // 各ノーテン者の支払総額をテンパイ者へ均等配分する。
      for (final payer in noten) {
        final recipientAmounts = <String, int>{};
        for (final recipient in tenpai) {
          recipientAmounts[recipient] = amountPerTenpai ~/ noten.length;
        }
        // 各ノーテン者が同額を負担し、受取額の合計が罰符総額と一致する。
        final perPair = pool ~/ (noten.length * tenpai.length);
        recipientAmounts
          ..clear()
          ..addEntries(tenpai.map((uid) => MapEntry(uid, perPair)));
        transfers[payer] = recipientAmounts;
      }
      // 上記の均等配分が成立する組合せ（3/4人麻雀）であることを検証。
      final total = transfers.values
          .expand((amounts) => amounts.values)
          .fold<int>(0, (sum, amount) => sum + amount);
      if (total != pool) {
        throw StateError('ノーテン罰符を均等に配分できません。');
      }
      if (amountPerNoten <= 0 || amountPerTenpai <= 0) {
        throw StateError('ノーテン罰符の計算結果が不正です。');
      }
    }

    return DrawSettlement(
      transfers: transfers,
      dealerContinues: declarations[dealerUid] == true,
    );
  }
}
