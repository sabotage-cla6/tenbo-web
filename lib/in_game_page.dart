import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'table_lobby_page.dart';
import 'table_repository.dart';
import 'score_request_page.dart';

const _ink = Color(0xFF18352E);
const _green = Color(0xFF245447);
const _gold = Color(0xFFD7B56D);
const _paper = Color(0xFFF7F5EF);

/// 対局中の卓・点数・操作メニューを表示するトップ画面。
/// Firestoreの対局状態を購読し、リーチ操作を行う対局画面。
class InGamePage extends StatelessWidget {
  const InGamePage({
    required this.tableName,
    required this.players,
    this.round = '東1局',
    this.honba = 0,
    this.kyotaku = 0,
    this.startingPoints = 25000,
    this.tableId,
    this.gameId,
    this.currentUserUid,
    this.gameStateStream,
    this.repository,
    this.onRiichi,
    this.onScoreRequest,
    super.key,
  });

  final String tableName;
  final List<GamePlayer> players;
  final String round;
  final int honba;
  final int kyotaku;
  final int startingPoints;
  final String? tableId;
  final String? gameId;
  final String? currentUserUid;
  final Stream<GameState>? gameStateStream;
  final TableRepository? repository;
  final Future<void> Function()? onRiichi;
  final Future<void> Function({required bool isDealer, required bool isTsumo, required int ronPoints, required int dealerPayment, required int nonDealerPayment, required int yakumanMultiplier, required int honba})? onScoreRequest;

  TableRepository get _repository => repository ??
      (throw StateError('対局画面にはTableRepositoryの指定が必要です。'));

  Future<void> _toggleRiichi(BuildContext context) async {
    try {
      if (onRiichi != null) {
        await onRiichi!();
      } else if (tableId != null) {
        await _repository.toggleRiichi(tableId!, gameId: gameId);
      } else {
        throw StateError('卓情報を取得できません。');
      }
    } catch (error) {
      if (!context.mounted) return;
      final message = error is StateError ? error.message.toString() : 'リーチ状態の変更に失敗しました。';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  void _showAction(BuildContext context, String action) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$action機能は今後実装します。')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stream = gameStateStream ?? (tableId == null ? null : _repository.watchGameState(tableId!, gameId: gameId));
    if (stream == null) return _buildPage(context, null);
    return StreamBuilder<GameState>(
      stream: stream,
      builder: (context, snapshot) => _buildPage(context, snapshot.data),
    );
  }

  List<Widget> _buildPlayerPositions({
    required List<GamePlayer> displayPlayers,
    required GamePlayer? selfPlayer,
    required int startingPoints,
    required int comparisonScore,
    required String round,
    required int honba,
    required int kyotaku,
    required BuildContext context,
    required GameState? gameState,
    required String? selfUid,
    required GlobalKey<_ActionDockState> actionDockKey,
  }) {
    final positions = List<Widget>.filled(9, const SizedBox.shrink());

    if (selfPlayer == null) {
      // UIDが特定できない場合は従来どおり東家を左、南家を手前に表示する。
      const fixedPositions = {'北': 1, '東': 3, '西': 5, '南': 7};
      for (final player in displayPlayers) {
        final position = fixedPositions[player.wind];
        if (position != null) {
          positions[position] = _PlayerPanel(
            player: player,
            comparisonScore: comparisonScore,
            pendingDelta: _pendingDelta(player, gameState),
            onConfirmPayment: _canConfirmPayment(player, gameState, selfUid)
                ? () => _confirmPayment(context, gameState: gameState)
                : null,
            onRiichi: null,
            onWin: null,
          );
        }
      }
    } else {
      const windOrder = ['東', '南', '西', '北'];
      final selfIndex = windOrder.indexOf(selfPlayer.wind);
      for (final player in displayPlayers) {
        final playerIndex = windOrder.indexOf(player.wind);
        if (playerIndex < 0 || selfIndex < 0) continue;
        final relativePosition = (playerIndex - selfIndex + 4) % 4;
        // 自分を手前に置き、風の順に右・対面・左へ配置する。
        final gridPosition = switch (relativePosition) {
          0 => 7,
          1 => 5,
          2 => 1,
          _ => 3,
        };
        positions[gridPosition] = _PlayerPanel(
          player: player,
          comparisonScore: comparisonScore,
          isSelf: player.uid == selfPlayer.uid,
          pendingDelta: _pendingDelta(player, gameState),
          onConfirmPayment: _canConfirmPayment(player, gameState, selfUid)
              ? () => _confirmPayment(context, gameState: gameState)
              : null,
          onRiichi: player.uid == selfUid && (player.isRiichi || player.score >= 1000)
              ? () => _toggleRiichi(context) : null,
          onWin: player.uid == selfUid
              ? () => actionDockKey.currentState?.openScoreRequest() : null,
        );
      }
    }

    positions[4] = _RoundPanel(
      round: round,
      honba: honba,
      kyotaku: kyotaku,
    );
    return positions;
  }

  int? _pendingDelta(GamePlayer player, GameState? state) {
    if (state == null || player.uid == null) return null;
    if (state.drawTransfers.containsKey(player.uid)) {
      return -state.drawTransfers[player.uid]!.values.fold<int>(0, (sum, value) => sum + value);
    }
    for (final transfers in state.drawTransfers.values) {
      final amount = transfers[player.uid];
      if (amount != null) return amount;
    }
    if (state.pendingWinnerUid == null) return null;
    if (player.uid == state.pendingWinnerUid) {
      final payments = state.pendingIsTsumo
          ? state.pendingPayments.values.fold<int>(0, (sum, amount) => sum + amount)
          : state.pendingPayments.values.first;
      return payments + state.pendingKyotaku;
    }
    // ロンは支払候補者全員にタップ操作を表示するが、
    // 実際に支払うのは最初に確定した一人だけなので、事前の減点表示はしない。
    if (!state.pendingIsTsumo) return null;
    final amount = state.pendingPayments[player.uid];
    return amount == null ? null : -amount;
  }

  bool _canConfirmPayment(GamePlayer player, GameState? state, String? selfUid) =>
      state != null &&
      player.uid != null &&
      player.uid == selfUid &&
      ((state.pendingWinnerUid != null && state.pendingPayments.containsKey(player.uid)) ||
          state.drawPendingPayers.contains(player.uid));

  Future<void> _showDrawDialog(BuildContext context, GameState? gameState, String? selfUid) async {
    if (tableId == null || selfUid == null) return;
    if (gameState?.pendingWinnerUid != null || gameState?.hasPendingRoundAdvance == true || gameState?.hasPendingDrawPayments == true) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('前局の処理が完了してから流局を宣言してください。')));
      return;
    }
    final previous = gameState?.drawDeclarations[selfUid];
    final result = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
      backgroundColor: const Color(0xFF102619),
      title: const Text('流局時の宣言', style: TextStyle(color: _gold, fontWeight: FontWeight.bold)),
      content: Text(previous == null ? '自分の手牌について宣言してください。' : '現在の宣言：${previous ? 'テンパイ' : 'ノーテン'}\n全員が宣言するまでは変更できます。', style: const TextStyle(color: Colors.white)),
      actions: [
        TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('キャンセル')),
        OutlinedButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('ノーテン')),
        FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('テンパイ')),
      ],
    ));
    if (result == null || !context.mounted) return;
    try { await _repository.declareDraw(tableId!, result, gameId: gameId); }
    catch (error) {
      if (!context.mounted) return;
      final message = error is StateError
          ? error.message.toString()
          : error is FirebaseException
              ? '流局の宣言に失敗しました（Firestore: ${error.code}）。'
              : '流局の宣言に失敗しました（${error.runtimeType}）。';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _advanceRound(BuildContext context) async {
    try {
      if (tableId == null) throw StateError('卓情報を取得できません。');
      await _repository.advanceRound(tableId!, gameId: gameId);
    } catch (error, stackTrace) {
      debugPrint(
        '[tenbo][InGamePage._advanceRound] failed '
        'tableId=$tableId gameId=$gameId '
        'errorType=${error.runtimeType} error=$error',
      );
      debugPrintStack(
        label: '[tenbo][InGamePage._advanceRound] stack trace',
        stackTrace: stackTrace,
      );
      if (!context.mounted) return;
      final message = error is StateError
          ? error.message.toString()
          : error is FirebaseException
              ? '次局への進行に失敗しました（Firestore: ${error.code}）。'
              : '次局への進行に失敗しました（${error.runtimeType}）。';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _settleGame(BuildContext context) async {
    try {
      if (tableId == null) throw StateError('卓情報を取得できません。');
      await _repository.settleGame(tableId!, gameId: gameId);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('精算結果を記録しました。')),
      );
    } catch (error) {
      if (!context.mounted) return;
      final message = error is StateError ? error.message.toString() : '精算に失敗しました。';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _confirmPayment(BuildContext context, {GameState? gameState}) async {
    try {
      if (tableId == null) throw StateError('卓情報を取得できません。');
      final uid = currentUserUid ?? _repository.currentUserUid;
      if (uid != null && gameState?.drawPendingPayers.contains(uid) == true) {
        await _repository.confirmDrawPayment(tableId!, gameId: gameId);
      } else {
        await _repository.confirmScorePayment(tableId!, gameId: gameId);
      }
    } catch (error) {
      if (!context.mounted) return;
      final message = error is StateError ? error.message.toString() : '点数支払の確定に失敗しました。';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Widget _buildPage(BuildContext context, GameState? gameState) {
    if (gameState?.isCompleted == true && tableId != null) {
      return TableLobbyPage(
        tableId: tableId!,
        gameId: gameId,
        tableName: tableName,
        playerCount: players.length,
        settings: {'startingPoints': startingPoints},
        ownerName: '',
        currentUserUid: currentUserUid,
        repository: _repository,
      );
    }
    final displayPlayers = players.map((player) {
      final state = player.uid == null ? null : gameState?.players[player.uid];
      var currentWind = player.wind;
      if (player.uid != null && gameState != null) {
        for (final entry in gameState.seats.entries) {
          if (entry.value == player.uid) {
            currentWind = switch (entry.key) {
              'east' => '東',
              'south' => '南',
              'west' => '西',
              'north' => '北',
              _ => player.wind,
            };
            break;
          }
        }
      }
      return GamePlayer(
        uid: player.uid, wind: currentWind, name: player.name,
        score: state?.score ?? player.score,
        isDealer: gameState?.seats.isNotEmpty == true ? currentWind == '東' : player.isDealer,
        isRiichi: state?.isRiichi ?? player.isRiichi,
        isYakitori: player.isYakitori,
      );
    }).toList();
    final roundWind = gameState?.round.wind == 'south' ? '南'
        : gameState?.round.wind == 'west' ? '西'
        : gameState?.round.wind == 'north' ? '北' : '東';
    final displayRound = gameState == null ? round : '$roundWind${gameState.round.number}局';
    final displayHonba = gameState?.round.honba ?? honba;
    final displayKyotaku = gameState == null ? kyotaku : gameState.kyotakuSticks * 1000;
    final selfUid = currentUserUid ?? (tableId == null ? null : _repository.currentUserUid);
    final selfMatches = selfUid == null ? <GamePlayer>[] : displayPlayers.where((player) => player.uid == selfUid).toList();
    final selfPlayer = selfMatches.isEmpty ? null : selfMatches.first;
    final isSanma = !displayPlayers.any((player) => player.wind == '北');
    final actionDockKey = GlobalKey<_ActionDockState>();
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(
        backgroundColor: _paper,
        foregroundColor: _ink,
        titleSpacing: 20,
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.sports_esports, color: _gold, size: 26),
            SizedBox(width: 9),
            Text('天棒', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 3)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: '卓設定',
            onPressed: () => _showAction(context, '卓設定'),
            icon: const Icon(Icons.settings_outlined),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_paper, Color(0xFFECEFE9)],
          ),
        ),
        child: SafeArea(
          top: false,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  children: [
                    _GameInfoBar(
                      tableName: tableName,
                      round: displayRound,
                      startingPoints: startingPoints,
                    ),
                    const SizedBox(height: 14),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final size = constraints.maxWidth;
                        return SizedBox(
                          width: size,
                          height: size,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: const Color(0xFF251A12),
                              borderRadius: BorderRadius.circular(22),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x33000000),
                                  blurRadius: 14,
                                  offset: Offset(0, 7),
                                ),
                              ],
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(7),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: const RadialGradient(
                                    colors: [Color(0xFF174A35), Color(0xFF0B2A1C)],
                                  ),
                                  borderRadius: BorderRadius.circular(17),
                                  border: Border.all(color: const Color(0xFF76552F), width: 2),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(7),
                                  child: GridView.count(
                                    physics: const NeverScrollableScrollPhysics(),
                                    crossAxisCount: 3,
                                    mainAxisSpacing: 7,
                                    crossAxisSpacing: 7,
                                    children: _buildPlayerPositions(
                                      displayPlayers: displayPlayers,
                                      selfPlayer: selfPlayer,
                                      startingPoints: startingPoints,
                                      comparisonScore: selfPlayer?.score ?? startingPoints,
                                      round: displayRound,
                                      honba: displayHonba,
                                      kyotaku: displayKyotaku,
                                      context: context,
                                      gameState: gameState,
                                      selfUid: selfUid,
                                      actionDockKey: actionDockKey,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    _ActionDock(
                      key: actionDockKey,
                      onCancelScoreRequest: tableId == null
                          ? null
                          : () => _repository.cancelScoreRequest(tableId!, gameId: gameId),
                      onDraw: () => _showDrawDialog(context, gameState, selfUid),
                      drawStatus: gameState == null || gameState.drawDeclarations.isEmpty
                          ? null
                          : '宣言 ${gameState.drawDeclarations.length}/${displayPlayers.length}',
                      onAction: (action) {
                        if (action == '精算') {
                          _settleGame(context);
                        } else {
                          _showAction(context, action);
                        }
                      },
                      onNextRound: tableId != null && gameState != null &&
                              gameState.pendingWinnerUid == null && !gameState.hasPendingDrawPayments && gameState.hasPendingRoundAdvance
                          ? () => _advanceRound(context)
                          : null,
                      onWin: selfPlayer == null ? () => _showAction(context, '和了') : null,
                      scoreRequestBuilder: selfPlayer == null
                          ? null
                          : ({required onCancel, required onComplete}) => ScoreRequestPage(
                              players: displayPlayers,
                              winnerUid: selfPlayer.uid!,
                              startingPoints: startingPoints,
                              round: displayRound,
                              honba: displayHonba,
                              embedded: true,
                              onCancel: onCancel,
                              onComplete: onComplete,
                              onRequest: onScoreRequest ?? ({
                                required bool isTsumo,
                                required bool isDealer,
                                required int ronPoints,
                                required int dealerPayment,
                                required int nonDealerPayment,
                                required int yakumanMultiplier,
                                required int honba,
                              }) async {
                                if (tableId == null) throw StateError('卓情報を取得できません。');
                                final payments = <String, int>{
                                  for (final player in displayPlayers)
                                    if (player.uid != null && player.uid != selfPlayer.uid)
                                      player.uid!: isTsumo
                                          ? (player.isDealer ? dealerPayment : nonDealerPayment) + honba * 100
                                          : ronPoints + honba * 300,
                                };
                                await _repository.createScoreRequest(
                                  tableId!,
                                  gameId: gameId,
                                  winnerUid: selfPlayer.uid!,
                                  payments: payments,
                                  isTsumo: isTsumo,
                                  kyotakuAmount: displayKyotaku,
                                );
                              },
                            ),
                      riichiActive: selfPlayer?.isRiichi ?? false,
                      onRiichi: selfPlayer != null && (selfPlayer.isRiichi || selfPlayer.score >= 1000)
                          ? () => _toggleRiichi(context) : null,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      isSanma ? '三人麻雀' : '四人麻雀',
                      style: const TextStyle(color: Colors.black45, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class GamePlayer {
  const GamePlayer({
    required this.wind,
    required this.name,
    required this.score,
    this.isDealer = false,
    this.isRiichi = false,
    this.isYakitori = false,
    this.uid,
  });

  final String? uid;
  final String wind;
  final String name;
  final int score;
  final bool isDealer;
  final bool isRiichi;
  final bool isYakitori;
}

class _GameInfoBar extends StatelessWidget {
  const _GameInfoBar({
    required this.tableName,
    required this.round,
    required this.startingPoints,
  });

  final String tableName;
  final String round;
  final int startingPoints;

  String _format(int value) =>
      value.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE5E1D7)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tableName, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _ink, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 3),
                  Text('$round  •  配点 ${_format(startingPoints)}点',
                      style: const TextStyle(color: Colors.black54, fontSize: 12)),
                ],
              ),
            ),
            const Icon(Icons.circle, size: 8, color: Color(0xFF4C9A69)),
            const SizedBox(width: 6),
            const Text('対局中', style: TextStyle(color: _green, fontSize: 12, fontWeight: FontWeight.bold)),
          ],
        ),
      );
}

class _PlayerPanel extends StatelessWidget {
  const _PlayerPanel({required this.player, required this.comparisonScore, this.isSelf = false, this.pendingDelta, this.onConfirmPayment, this.onRiichi, this.onWin});

  final GamePlayer? player;
  final int comparisonScore;
  final bool isSelf;
  final int? pendingDelta;
  final VoidCallback? onConfirmPayment;
  final VoidCallback? onRiichi;
  final VoidCallback? onWin;

  String _format(int value) =>
      value.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

  @override
  Widget build(BuildContext context) {
    if (player == null) return const SizedBox.shrink();
    final diff = player!.score - comparisonScore;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onConfirmPayment,
        borderRadius: BorderRadius.circular(12),
        child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xE6193828),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: player!.isDealer
              ? const Color(0xFFE39A4A)
              : isSelf ? _gold : const Color(0xFF47765A),
          width: player!.isDealer || isSelf ? 2 : 1,
        ),
        boxShadow: const [
          BoxShadow(color: Color(0x33000000), blurRadius: 5, offset: Offset(0, 2)),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 20,
                height: 20,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: player!.isDealer ? const Color(0xFFE39A4A) : Colors.white24,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(player!.wind,
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(player!.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(_format(player!.score),
                      style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                ),
              ),
              const SizedBox(width: 3),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('(${diff >= 0 ? '+' : ''}${_format(diff)})',
                      style: TextStyle(color: diff >= 0 ? const Color(0xFF73D69A) : const Color(0xFFFF9992),
                          fontSize: 10, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
          if (pendingDelta != null)
            Text(
              '${pendingDelta! >= 0 ? '+' : ''}${_format(pendingDelta!)}点',
              style: TextStyle(
                color: pendingDelta! >= 0 ? const Color(0xFF73D69A) : const Color(0xFFFF9992),
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
          if (onConfirmPayment != null)
            const Text(
              'タップして支払',
              style: TextStyle(color: Color(0xFFF1C978), fontSize: 9, fontWeight: FontWeight.bold),
            ),
          const SizedBox(height: 4),
          if (onRiichi != null || onWin != null || onConfirmPayment != null)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (onRiichi != null)
                  _TileActionButton(label: 'リーチ', color: const Color(0xFFB97719), onPressed: onRiichi),
                if (onWin != null) ...[
                  if (onRiichi != null) const SizedBox(width: 3),
                  _TileActionButton(label: '和了', color: const Color(0xFFB9443D), onPressed: onWin),
                ],
                if (onConfirmPayment != null) ...[
                  if (onRiichi != null || onWin != null) const SizedBox(width: 3),
                  _TileActionButton(label: '支払', color: const Color(0xFF347BA5), onPressed: onConfirmPayment),
                ],
              ],
            ),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 3,
            children: [
              if (player!.isRiichi) const _StatusTag(label: '⚡ 立直', color: Color(0xFFB93B35)),
              if (player!.isYakitori) const _StatusTag(label: '🍢 焼き鳥', color: Color(0xFFB85B2C)),
              if (player!.isDealer) const _StatusTag(label: '親', color: Color(0xFFB86D2D)),
            ],
          ),
        ],
      ),
        ),
      ),
    );
  }
}

class _TileActionButton extends StatelessWidget {
  const _TileActionButton({required this.label, required this.color, required this.onPressed});

  final String label;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Material(
          color: onPressed == null ? Colors.white12 : color,
          borderRadius: BorderRadius.circular(5),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(5),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(label, textAlign: TextAlign.center,
                  style: TextStyle(color: onPressed == null ? Colors.white38 : Colors.white,
                      fontSize: 9, fontWeight: FontWeight.bold)),
            ),
          ),
        ),
      );
}

class _StatusTag extends StatelessWidget {
  const _StatusTag({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
        child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold)),
      );
}

class _RoundPanel extends StatelessWidget {
  const _RoundPanel({required this.round, required this.honba, required this.kyotaku});

  final String round;
  final int honba;
  final int kyotaku;

  String _format(int value) =>
      value.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: const Color(0xF20A2115),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _gold, width: 1.5),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(round, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
            ),
            const SizedBox(height: 4),
            Text('$honba 本場',
                style: const TextStyle(color: Color(0xFFF1C978), fontSize: 11, fontWeight: FontWeight.bold)),
            const SizedBox(height: 7),
            const Icon(Icons.horizontal_rule, color: Colors.white, size: 20),
            const SizedBox(height: 2),
            const Text('供託', style: TextStyle(color: Colors.white60, fontSize: 9)),
            Text('${_format(kyotaku)}点',
                style: const TextStyle(color: Color(0xFFF1C978), fontSize: 12, fontWeight: FontWeight.bold)),
          ],
        ),
      );
}

class _ActionDock extends StatefulWidget {
  const _ActionDock({
    required this.onAction,
    this.onCancelScoreRequest,
    this.onDraw,
    this.drawStatus,
    this.onWin,
    this.onNextRound,
    this.scoreRequestBuilder,
    this.riichiActive = false,
    this.onRiichi,
    super.key,
  });

  final ValueChanged<String> onAction;
  final Future<void> Function()? onCancelScoreRequest;
  final VoidCallback? onDraw;
  final String? drawStatus;
  final VoidCallback? onWin;
  final VoidCallback? onNextRound;
  final Widget Function({
    required VoidCallback onCancel,
    required VoidCallback onComplete,
  })? scoreRequestBuilder;
  final bool riichiActive;
  final VoidCallback? onRiichi;

  @override
  State<_ActionDock> createState() => _ActionDockState();
}

class _ActionDockState extends State<_ActionDock> {
  void openScoreRequest() {
    if (widget.scoreRequestBuilder == null) return;
    _openScoreRequest();
  }

  void _openScoreRequest() {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        backgroundColor: const Color(0xFF050906),
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 420,
            maxHeight: MediaQuery.of(dialogContext).size.height * 0.9,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(8),
            child: widget.scoreRequestBuilder!(
              onCancel: () async {
                try {
                  await widget.onCancelScoreRequest?.call();
                  if (dialogContext.mounted) Navigator.of(dialogContext).pop();
                } catch (error) {
                  if (!dialogContext.mounted) return;
                  final message = error is StateError
                      ? error.message.toString()
                      : '点数請求の取消に失敗しました。';
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    SnackBar(content: Text(message)),
                  );
                }
              },
              onComplete: () => Navigator.of(dialogContext).pop(),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {

    const actions = [
      _ActionItem('流局', 'ノーテン罰符', Icons.autorenew, Color(0xFF526477)),
      _ActionItem('次局へ', '局・親更新', Icons.skip_next, Color(0xFF39865B)),
      _ActionItem('精算', '対局終了', Icons.flag_outlined, Color(0xFF80509A)),
    ];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 1.55,
      children: [
        for (final action in actions)
          Material(
            color: ((action.title == '次局へ' || action.title == '精算') && widget.onNextRound == null)
                ? Colors.grey
                : action.color,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              onTap: action.title == '流局'
                  ? widget.onDraw
                  : (action.title == '次局へ' || action.title == '精算') && widget.onNextRound == null
                      ? null
                      : action.title == '次局へ'
                          ? widget.onNextRound
                          : () => widget.onAction(action.title),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(action.icon, color: Colors.white, size: 21),
                    const SizedBox(height: 3),
                    Text(action.title, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                    Text(
                      action.title == '流局' && widget.drawStatus != null ? widget.drawStatus! : action.subtitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70, fontSize: 9),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ActionItem {
  const _ActionItem(this.title, this.subtitle, this.icon, this.color);

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
}
