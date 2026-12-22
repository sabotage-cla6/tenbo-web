import 'package:flutter/material.dart';

import 'game_info.dart';
import 'in_game_page.dart';
import 'table_repository.dart';

const _ink = Color(0xFF18352E);
const _green = Color(0xFF245447);
const _gold = Color(0xFFD7B56D);
const _paper = Color(0xFFF7F5EF);

/// 卓作成後、参加者が揃うまで待機するロビー画面。
class TableLobbyPage extends StatelessWidget {
  const TableLobbyPage({
    required this.tableId,
    this.gameId,
    required this.tableName,
    required this.playerCount,
    required this.settings,
    required this.ownerName,
    this.membersStream,
    this.seatsStream,
    this.statusStream,
    this.startGame,
    this.assignSeat,
    this.randomizeSeats,
    this.chooseDealer,
    this.currentUserUid,
    this.repository,
    super.key,
  });

  final String tableId;
  final String? gameId;
  final String tableName;
  final int playerCount;
  final Map<String, dynamic> settings;
  final String ownerName;
  final Stream<List<TableMember>>? membersStream;
  final Stream<Map<String, String?>>? seatsStream;
  final Stream<String>? statusStream;
  final Future<void> Function()? startGame;
  final Future<void> Function(String wind)? assignSeat;
  final Future<void> Function()? randomizeSeats;
  final Future<void> Function()? chooseDealer;
  final String? currentUserUid;
  final TableRepository? repository;

  TableRepository get _repository => repository ?? TableRepository();

  static const _winds = ['東', '南', '西', '北'];

  String _formatPoints(dynamic value) {
    if (value is! num) return '未設定';
    return value.toInt().toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
  }

  String _formatUma([Map<String, dynamic>? source]) {
    final effectiveSettings = source ?? settings;
    final uma = effectiveSettings['uma'];
    if (uma is List && uma.isNotEmpty) {
      return uma.map((value) => value.toString()).join(' / ');
    }
    return switch (effectiveSettings['umaType']) {
      '10-30' => '30 / 10 / -10 / -30',
      '10-20' => '20 / 10 / -10 / -20',
      '5-10' => '10 / 5 / -5 / -10',
      'none' => 'なし',
      _ => '未設定',
    };
  }

  String _formatRounding([Map<String, dynamic>? source]) => switch ((source ?? settings)['rounding']) {
        'round' => '四捨五入',
        '5cut6in' => '五捨六入',
        'none' => '丸めなし',
        'ceil' => '切り上げ',
        'floor' => '切り捨て',
        _ => '未設定',
      };

  Future<void> _runSeatAction(
    BuildContext context,
    Future<void> Function() action, {
    String failureMessage = '座席の更新に失敗しました。',
  }) async {
    try {
      await action();
    } catch (error) {
      if (!context.mounted) return;
      final message = error is StateError
          ? error.message.toString()
          : failureMessage;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  Widget _buildDealerButtons(
    BuildContext context,
    Map<String, String?> seats,
    int playerCount,
  ) {
    final uid = currentUserUid ?? _repository.currentUserUid;
    final canChoose = uid != null && seats.values.contains(uid);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: canChoose
                    ? () => _runSeatAction(
                          context,
                          randomizeSeats ??
                              () => _repository.randomizeSeats(
                                    tableId,
                                    playerCount,
                                    gameId: gameId,
                                  ),
                        )
                    : null,
                icon: const Icon(Icons.casino_outlined),
                label: const Text('起家・場決め'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _green,
                  side: const BorderSide(color: Color(0xFFB9C9BE)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: canChoose
                    ? () => _runSeatAction(
                          context,
                          chooseDealer ??
                              () => _repository.chooseDealer(
                                    tableId,
                                    playerCount,
                                    gameId: gameId,
                                  ),
                        )
                    : null,
                icon: const Icon(Icons.sports_esports_outlined),
                label: const Text('起家決め'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _green,
                  side: const BorderSide(color: Color(0xFFB9C9BE)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ],
        ),
        if (!canChoose)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              '起家を決めるには、先に対局者の席に入ってください。',
              style: TextStyle(color: Colors.black54, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (gameId == null) {
      return StreamBuilder<List<GameInfo>>(
        stream: _repository.watchGames(tableId),
        builder: (context, snapshot) {
          final games = snapshot.data ?? const <GameInfo>[];
          if (games.isNotEmpty) return _buildGameList(context, games);
          return _buildLobby(context);
        },
      );
    }
    return StreamBuilder<GameInfo?>(
      stream: _repository.watchGame(tableId, gameId!),
      builder: (context, snapshot) {
        final game = snapshot.data;
        if (game == null) {
          return Scaffold(
            body: Center(
              child: snapshot.hasError
                  ? const Text('ゲーム情報を取得できませんでした。')
                  : const CircularProgressIndicator(),
            ),
          );
        }
        return _buildLobby(
          context,
          lobbyPlayerCount: game.playerCount,
          lobbySettings: game.settings,
        );
      },
    );
  }

  Widget _buildGameList(BuildContext context, List<GameInfo> games) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: _paper,
        foregroundColor: _ink,
        title: const Text('ゲーム一覧'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(tableName, style: const TextStyle(color: _ink, fontSize: 22, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                for (final game in games)
                  Card(
                    color: Colors.white,
                    child: ListTile(
                      title: Text('${game.playerCount}人麻雀 ・ ${_formatPoints(game.settings['startingPoints'])}点持ち'),
                      subtitle: Text('${game.seatedCount}/${game.playerCount}人 ・ ${game.status == 'waiting' ? '参加者募集中' : game.status == 'playing' ? '対局中' : '対局終了'}'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: game.status == 'waiting'
                          ? () => Navigator.of(context).pushReplacement(
                                MaterialPageRoute<void>(
                                  builder: (_) => TableLobbyPage(
                                    tableId: tableId,
                                    gameId: game.id,
                                    tableName: tableName,
                                    playerCount: game.playerCount,
                                    settings: game.settings,
                                    ownerName: ownerName,
                                    currentUserUid: currentUserUid,
                                    repository: _repository,
                                  ),
                                ),
                              )
                          : null,
                    ),
                  ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () async {
                    try {
                      final newGameId = await _repository.createGame(tableId);
                      if (!context.mounted) return;
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute<void>(
                          builder: (_) => TableLobbyPage(
                            tableId: tableId,
                            gameId: newGameId,
                            tableName: tableName,
                            playerCount: playerCount,
                            settings: settings,
                            ownerName: ownerName,
                            currentUserUid: currentUserUid,
                            repository: _repository,
                          ),
                        ),
                      );
                    } catch (error) {
                      if (!context.mounted) return;
                      final message = error is StateError
                          ? error.message.toString()
                          : 'ゲームを作成できませんでした。';
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
                    }
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('ゲームを作成'),
                  style: FilledButton.styleFrom(backgroundColor: _green, foregroundColor: Colors.white),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLobby(
    BuildContext context, {
    int? lobbyPlayerCount,
    Map<String, dynamic>? lobbySettings,
  }) {
    final effectivePlayerCount = lobbyPlayerCount ?? playerCount;
    final effectiveSettings = lobbySettings ?? settings;
    final safePlayerCount = effectivePlayerCount == 3 ? 3 : 4;
    final rules = [
      '${safePlayerCount}人麻雀',
      '${_formatPoints(effectiveSettings['startingPoints'])}点持ち',
      '${_formatPoints(effectiveSettings['returnPoints'])}点返し',
    ].join(' ・ ');
    final details = [
      'ウマ：${_formatUma(effectiveSettings)}',
      '積み棒：${_formatPoints(effectiveSettings['honbaPoints'])}点',
      '箱下精算：${effectiveSettings['allowNegativePoints'] == true ? 'あり' : 'なし'}',
      '端数処理：${_formatRounding(effectiveSettings)}',
    ].join('  /  ');

    return Scaffold(
      appBar: AppBar(
        backgroundColor: _paper,
        foregroundColor: _ink,
        titleSpacing: 24,
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.sports_esports, color: _gold, size: 26),
            SizedBox(width: 10),
            Text(
              '天棒',
              style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 3),
            ),
          ],
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 20),
            child: Center(
              child: Text(
                '対局準備ロビー',
                style: TextStyle(color: Colors.black54, fontSize: 12),
              ),
            ),
          ),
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
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            gameId == null ? '対局開始待ち' : 'ゲーム待機ロビー',
                            style: TextStyle(
                              color: _ink,
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE6EEE8),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: const Color(0xFFC9D9CE)),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.hourglass_top, size: 15, color: _green),
                              SizedBox(width: 6),
                              Text(
                                '参加者募集中',
                                style: TextStyle(
                                  color: _green,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      '参加メンバーが揃うまで、この画面でお待ちください。',
                      style: TextStyle(color: Colors.black54, fontSize: 13),
                    ),
                    const SizedBox(height: 20),
                    _LobbyCard(
                      title: '卓情報・対局ルール',
                      icon: Icons.table_restaurant_outlined,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            tableName,
                            style: const TextStyle(
                              color: _ink,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Divider(height: 1, color: Color(0xFFECEFE9)),
                          const SizedBox(height: 12),
                          Text(
                            rules,
                            style: const TextStyle(
                              color: _ink,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            details,
                            style: const TextStyle(
                              color: Colors.black54,
                              fontSize: 12,
                              height: 1.6,
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (gameId != null) ...[
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                const Icon(Icons.grid_view_rounded, size: 16, color: Colors.black45),
                                const SizedBox(width: 6),
                                const Text('ゲームID', style: TextStyle(color: Colors.black54, fontSize: 12)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: SelectableText(
                                    gameId!,
                                    style: const TextStyle(color: _green, fontSize: 12, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          Row(
                            children: [
                              const Icon(Icons.key_outlined,
                                  size: 16, color: Colors.black45),
                              const SizedBox(width: 6),
                              const Text(
                                '卓ID',
                                style: TextStyle(
                                  color: Colors.black54,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: SelectableText(
                                  tableId,
                                  style: const TextStyle(
                                    color: _green,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    StreamBuilder<List<TableMember>>(
                      stream: membersStream ?? _repository.watchMembers(tableId),
                      initialData: [
                        TableMember(uid: 'owner', displayName: ownerName, isOwner: true),
                      ],
                      builder: (context, memberSnapshot) {
                        final loadedMembers = memberSnapshot.data ?? const <TableMember>[];
                        final hasOwner = loadedMembers.any((member) => member.isOwner);
                        final members = hasOwner
                            ? loadedMembers
                            : [
                                TableMember(uid: 'owner', displayName: ownerName, isOwner: true),
                                ...loadedMembers,
                              ];
                        final memberByUid = {for (final member in members) member.uid: member};
                        return _LobbyCard(
                          title: '参加者・対局中プレイヤー',
                          icon: Icons.groups_outlined,
                          trailing: Text(
                            '参加者 ${members.length}人',
                            style: const TextStyle(
                              color: _green,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text('参加者',
                                  style: TextStyle(color: _ink, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 8),
                              if (memberSnapshot.hasError)
                                const Text('参加者情報を取得できませんでした。',
                                    style: TextStyle(color: Colors.red)),
                              for (final member in members)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 5),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.person_outline, size: 18, color: Colors.black45),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(member.displayName,
                                            style: const TextStyle(color: _ink, fontSize: 14)),
                                      ),
                                      if (member.isOwner)
                                        const Text('オーナー',
                                            style: TextStyle(color: _green, fontSize: 11)),
                                    ],
                                  ),
                                ),
                              const SizedBox(height: 16),
                              const Divider(height: 1, color: Color(0xFFECEFE9)),
                              const SizedBox(height: 14),
                              const Text('対局中プレイヤー',
                                  style: TextStyle(color: _ink, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 8),
                              StreamBuilder<Map<String, String?>>(
                                stream: seatsStream ??
                                    gameId == null
                                        ? _repository.watchSeats(tableId)
                                        : _repository.watchSeats(tableId, gameId: gameId),
                                initialData: const {'東': null, '南': null, '西': null, '北': null},
                                builder: (context, seatSnapshot) {
                                  final seats = seatSnapshot.data ?? const <String, String?>{};
                                  return Column(
                                    children: [
                                      for (final wind in _winds.take(safePlayerCount))
                                        Padding(
                                          padding: EdgeInsets.only(
                                            bottom: wind == _winds[safePlayerCount - 1] ? 0 : 8,
                                          ),
                                          child: _PlayerSeat(
                                            wind: wind,
                                            playerName: memberByUid[seats[wind]]?.displayName,
                                            isOwner: memberByUid[seats[wind]]?.isOwner ?? false,
                                            isMine: seats[wind] == (currentUserUid ?? _repository.currentUserUid),
                                            onTap: () async {
                                              try {
                                                if (assignSeat != null) {
                                                  await assignSeat!(wind);
                                                } else if (gameId != null) {
                                                  await _repository.joinGame(tableId, gameId!, wind);
                                                } else {
                                                  await _repository.assignSeat(tableId, wind);
                                                }
                                              } catch (error) {
                                                if (!context.mounted) return;
                                                final message = error is StateError
                                                    ? error.message.toString()
                                                    : '座席の変更に失敗しました。';
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  SnackBar(content: Text(message)),
                                                );
                                              }
                                            },
                                          ),
                                        ),
                                      const SizedBox(height: 14),
                                      _buildDealerButtons(context, seats, safePlayerCount),
                                      const SizedBox(height: 18),
                                      Builder(
                                        builder: (context) {
                                          final seatedPlayers = <String, String?>{
                                            for (final wind in _winds.take(safePlayerCount))
                                              wind: memberByUid[seats[wind]]?.displayName,
                                          };
                                          final allSeatsFilled = seatedPlayers.values.every(
                                            (name) => name != null && name.trim().isNotEmpty,
                                          );
                                          final startingPoints =
                                              (settings['startingPoints'] as num?)?.toInt() ??
                                                  25000;
                                          final gamePlayers = [
                                            for (final wind in _winds.take(safePlayerCount))
                                              GamePlayer(
                                                uid: seats[wind],
                                                wind: wind,
                                                name: seatedPlayers[wind] ?? '参加者',
                                                score: startingPoints,
                                                isDealer: wind == '東',
                                              ),
                                          ];
                                          return StreamBuilder<String>(
                                            stream: statusStream ??
                                                gameId == null
                                                    ? _repository.watchStatus(tableId)
                                                    : _repository.watchStatus(tableId, gameId: gameId),
                                            initialData: 'waiting',
                                            builder: (context, statusSnapshot) {
                                              final isWaiting =
                                                  (statusSnapshot.data ?? 'waiting') == 'waiting';
                                              return _GameStatusRedirect(
                                                isPlaying: statusSnapshot.data == 'playing' && allSeatsFilled,
                                                tableName: tableName,
                                                players: gamePlayers,
                                                startingPoints: startingPoints,
                                                tableId: tableId,
                                                gameId: gameId,
                                                currentUserUid: currentUserUid ?? _repository.currentUserUid,
                                                repository: _repository,
                                                child: FilledButton.icon(
                                                  onPressed: allSeatsFilled && isWaiting
                                                      ? () => _runSeatAction(
                                                            context,
                                                            startGame ??
                                                                () => _repository.startGame(tableId, gameId: gameId),
                                                            failureMessage: '対局の開始に失敗しました。',
                                                          )
                                                      : null,
                                                  icon: const Icon(Icons.play_arrow),
                                                  label: Text(
                                                    allSeatsFilled
                                                        ? '対局を開始する'
                                                        : '参加者が揃うと対局を開始できます',
                                                  ),
                                                  style: FilledButton.styleFrom(
                                                    backgroundColor: _green,
                                                    foregroundColor: Colors.white,
                                                    disabledBackgroundColor:
                                                        const Color(0xFFB7C3BC),
                                                    disabledForegroundColor: Colors.white,
                                                    padding: const EdgeInsets.symmetric(
                                                      vertical: 16,
                                                    ),
                                                  ),
                                                ),
                                              );
                                            },
                                          );
                                        },
                                      ),
                                      _GameHistorySection(
                                        tableId: tableId,
                                        tableName: tableName,
                                        repository: _repository,
                                      ),
                                    ],
                                  );
                                },
                              ),
                              const SizedBox(height: 12),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF7F5EF),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(Icons.info_outline, size: 17, color: Colors.black45),
                                    SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        '空席をクリックすると、その席に参加できます。',
                                        style: TextStyle(color: Colors.black54, fontSize: 12),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    const SizedBox(height: 10),
                    if (gameId != null)
                      OutlinedButton.icon(
                        onPressed: () async {
                          try {
                            await _repository.leaveGame(tableId, gameId!);
                            if (context.mounted) Navigator.of(context).pop();
                          } catch (error) {
                            if (!context.mounted) return;
                            final message = error is StateError
                                ? error.message.toString()
                                : 'ゲームから退出できませんでした。';
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
                          }
                        },
                        icon: const Icon(Icons.logout),
                        label: const Text('このゲームから退出'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF8A514A),
                          side: const BorderSide(color: Color(0xFFD8BDB8)),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.home_outlined),
                      label: const Text('ロビーから退出してホームに戻る'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF8A514A),
                        side: const BorderSide(color: Color(0xFFD8BDB8)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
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

class _LobbyCard extends StatelessWidget {
  const _LobbyCard({
    required this.title,
    required this.icon,
    required this.child,
    this.trailing,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Card(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFE5E1D7)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(icon, color: _green, size: 20),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (trailing != null) trailing!,
                ],
              ),
              const SizedBox(height: 14),
              child,
            ],
          ),
        ),
      );
}

class _PlayerSeat extends StatelessWidget {
  const _PlayerSeat({
    required this.wind,
    required this.playerName,
    required this.isOwner,
    required this.isMine,
    required this.onTap,
  });

  final String wind;
  final String? playerName;
  final bool isOwner;
  final bool isMine;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final occupied = playerName != null && playerName!.trim().isNotEmpty;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: occupied ? const Color(0xFFF1F5F1) : const Color(0xFFFAF9F6),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isMine ? _gold : (occupied ? const Color(0xFFC9D9CE) : const Color(0xFFE9E5DC)),
              width: isMine ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: wind == '東' ? const Color(0xFFE9D9B5) : const Color(0xFFECEFE9),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(wind,
                    style: const TextStyle(color: _ink, fontWeight: FontWeight.bold, fontSize: 14)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  occupied ? playerName! : '空席（クリックして参加）',
                  style: TextStyle(
                    color: occupied ? _ink : Colors.black45,
                    fontSize: 14,
                    fontWeight: occupied ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
              if (isOwner && occupied)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE6EEE8),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text('オーナー',
                      style: TextStyle(color: _green, fontSize: 10, fontWeight: FontWeight.bold)),
                )
              else if (isMine)
                const Icon(Icons.check_circle, color: _green, size: 18)
              else
                const Icon(Icons.touch_app_outlined, color: Colors.black26, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}


/// Firestore上の卓状態が対局中に変わったら、この端末も対局画面へ遷移する。
class _GameStatusRedirect extends StatefulWidget {
  const _GameStatusRedirect({
    required this.isPlaying,
    required this.tableName,
    required this.players,
    required this.startingPoints,
    required this.tableId,
    this.gameId,
    required this.currentUserUid,
    required this.repository,
    required this.child,
  });

  final bool isPlaying;
  final String tableName;
  final List<GamePlayer> players;
  final int startingPoints;
  final String tableId;
  final String? gameId;
  final String? currentUserUid;
  final TableRepository? repository;
  final Widget child;

  @override
  State<_GameStatusRedirect> createState() => _GameStatusRedirectState();
}

class _GameStatusRedirectState extends State<_GameStatusRedirect> {
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();
    _navigateIfNeeded();
  }

  @override
  void didUpdateWidget(covariant _GameStatusRedirect oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !oldWidget.isPlaying) {
      _navigateIfNeeded();
    }
  }

  void _navigateIfNeeded() {
    if (!widget.isPlaying || _hasNavigated) return;
    _hasNavigated = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final destination = InGamePage(
              tableName: widget.tableName,
              players: widget.players,
              startingPoints: widget.startingPoints,
              tableId: widget.tableId,
              gameId: widget.gameId,
              currentUserUid: widget.currentUserUid,
              repository: widget.repository,
            );
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => destination),
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}


class _GameHistorySection extends StatelessWidget {
  const _GameHistorySection({
    required this.tableId,
    required this.tableName,
    required this.repository,
  });

  final String tableId;
  final String tableName;
  final TableRepository repository;

  Future<void> _startNextGame(BuildContext context) async {
    try {
      await repository.returnToLobby(tableId);
    } catch (error) {
      if (!context.mounted) return;
      final message = error is StateError
          ? error.message.toString()
          : '次の対局の準備に失敗しました。';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  String _formatPoint(double point) {
    return point == point.roundToDouble()
        ? point.toInt().toString()
        : point.toStringAsFixed(1);
  }

  Widget _historyCell(
    String value, {
    required Alignment align,
    bool bold = false,
    bool muted = false,
  }) {
    return Align(
      alignment: align,
      child: muted
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFFB9C9BE)),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                value,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.black38,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            )
          : Text(
        value,
        textAlign: align == Alignment.centerRight
            ? TextAlign.right
            : align == Alignment.center
                ? TextAlign.center
                : TextAlign.left,
        style: TextStyle(
          color: muted ? Colors.black38 : _ink,
          fontSize: 13,
          fontWeight: bold ? FontWeight.bold : FontWeight.normal,
        ),
      ),
    );
  }

  Widget _buildMatrixRow({
    required List<String> playerUids,
    required Map<String, GameResultPlayer> players,
    required String label,
    required double width,
    required bool isTotal,
    bool showEdit = false,
  }) {
    final cells = <Widget>[
      _historyCell(label, align: Alignment.centerLeft, bold: true),
      for (final uid in playerUids)
        _historyCell(
          players.containsKey(uid)
              ? _formatPoint(players[uid]!.point)
              : '-',
          align: Alignment.centerRight,
          bold: isTotal,
        ),
      _historyCell(showEdit ? '修正' : '', align: Alignment.center, muted: showEdit),
    ];
    return SizedBox(
      width: width,
      child: Table(
        columnWidths: {
          0: const FixedColumnWidth(88),
          for (var i = 0; i < playerUids.length; i++)
            i + 1: const FixedColumnWidth(112),
          playerUids.length + 1: const FixedColumnWidth(72),
        },
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          TableRow(
            decoration: BoxDecoration(
              color: isTotal ? const Color(0xFFE8EFE9) : Colors.transparent,
            ),
            children: [
              for (final cell in cells)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                  child: cell,
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<String>(
      stream: repository.watchStatus(tableId),
      builder: (context, statusSnapshot) {
        final isCompleted = statusSnapshot.data == 'completed';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),
            if (isCompleted)
              FilledButton.icon(
                onPressed: () => _startNextGame(context),
                icon: const Icon(Icons.replay),
                label: const Text('同じ卓で次の対局を始める'),
                style: FilledButton.styleFrom(
                  backgroundColor: _green,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
              ),
            const SizedBox(height: 24),
            const Text(
              '対局履歴',
              style: TextStyle(
                color: _ink,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(tableName,
                style: const TextStyle(color: Colors.black54, fontSize: 13)),
            const SizedBox(height: 12),
            StreamBuilder<List<GameResultRecord>>(
              stream: repository.watchGameResults(tableId),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Text('対局履歴を取得できませんでした。');
                }
                if (!snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final results = snapshot.data!;
                if (results.isEmpty) {
                  return const Text('対局結果はまだありません。',
                      style: TextStyle(color: Colors.black54));
                }

                // 同じ卓のプレイヤーを列として固定し、各対局のポイントを横並びにする。
                final playerUids = <String>[];
                for (final result in results) {
                  final entries = result.players.entries.toList()
                    ..sort((a, b) => a.value.rank.compareTo(b.value.rank));
                  for (final entry in entries) {
                    if (!playerUids.contains(entry.key)) {
                      playerUids.add(entry.key);
                    }
                  }
                }
                final latestPlayers = results.first.players;
                final totalPoints = <String, GameResultPlayer>{};
                for (final uid in playerUids) {
                  final matching = results
                      .map((result) => result.players[uid])
                      .whereType<GameResultPlayer>()
                      .toList();
                  if (matching.isNotEmpty) {
                    final first = matching.first;
                    totalPoints[uid] = GameResultPlayer(
                      displayName: first.displayName,
                      score: 0,
                      rank: 0,
                      point: matching.fold<double>(
                        0,
                        (sum, player) => sum + player.point,
                      ),
                    );
                  }
                }

                final tableWidth = 88.0 + playerUids.length * 112.0 + 72.0;
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: tableWidth,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // プレイヤー名と合計は履歴スクロール領域の外に置いて固定する。
                        Table(
                          columnWidths: {
                            0: const FixedColumnWidth(88),
                            for (var i = 0; i < playerUids.length; i++)
                              i + 1: const FixedColumnWidth(112),
                            playerUids.length + 1: const FixedColumnWidth(72),
                          },
                          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                          children: [
                            TableRow(
                              decoration: const BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: Color(0xFFD8E0D9)),
                                ),
                              ),
                              children: [
                                for (final cell in [
                                  _historyCell('プレイヤー', align: Alignment.centerLeft, bold: true),
                                  for (final uid in playerUids)
                                    _historyCell(
                                      latestPlayers[uid]?.displayName ??
                                          results
                                              .map((result) => result.players[uid]?.displayName)
                                              .whereType<String>()
                                              .first,
                                      align: Alignment.centerRight,
                                      bold: true,
                                    ),
                                  _historyCell('', align: Alignment.center),
                                ])
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                                    child: cell,
                                  ),
                              ],
                            ),
                          ],
                        ),
                        _buildMatrixRow(
                          playerUids: playerUids,
                          players: totalPoints,
                          label: '合計',
                          width: tableWidth,
                          isTotal: true,
                        ),
                        const Divider(height: 1, color: Color(0xFFD8E0D9)),
                        SizedBox(
                          height: 280,
                          child: SingleChildScrollView(
                            child: Column(
                              children: [
                                for (var index = 0; index < results.length; index++)
                                  Column(
                                    children: [
                                      _buildMatrixRow(
                                        playerUids: playerUids,
                                        players: results[index].players,
                                        label: '第${results.length - index}戦',
                                        width: tableWidth,
                                        isTotal: false,
                                        showEdit: true,
                                      ),
                                      const Divider(height: 1, color: Color(0xFFE7EBE7)),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}
