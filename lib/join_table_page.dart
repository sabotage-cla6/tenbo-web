import 'package:flutter/material.dart';

import 'table_lobby_page.dart';
import 'table_repository.dart';

const _ink = Color(0xFF18352E);
const _green = Color(0xFF245447);
const _gold = Color(0xFFD7B56D);
const _paper = Color(0xFFF7F5EF);

class JoinTablePage extends StatefulWidget {
  const JoinTablePage({
    this.findTableById,
    this.registerMember,
    this.membersStream,
    this.seatsStream,
    this.currentUserUid,
    this.repository,
    this.historyTableId,
    this.historyTableName,
    super.key,
  });

  /// テスト時に卓検索処理を差し替えられるようにする。
  final Future<TableInfo?> Function(String tableId)? findTableById;
  final Future<void> Function(String tableId)? registerMember;
  final Stream<List<TableMember>>? membersStream;
  final Stream<Map<String, String?>>? seatsStream;
  final String? currentUserUid;
  final TableRepository? repository;
  /// 精算後に遷移した場合、対象卓の対局履歴を表示する。
  final String? historyTableId;
  final String? historyTableName;

  @override
  State<JoinTablePage> createState() => _JoinTablePageState();
}

class _JoinTablePageState extends State<JoinTablePage> {
  final _tableId = TextEditingController();
  bool _joining = false;

  TableRepository get _repository => widget.repository ?? TableRepository();

  @override
  void initState() {
    super.initState();
    if (widget.historyTableId != null) {
      _tableId.text = widget.historyTableId!;
    }
  }

  @override
  void dispose() {
    _tableId.dispose();
    super.dispose();
  }

  void _message(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _join() async {
    if (_joining) return;

    final tableId = _tableId.text.trim();
    if (tableId.isEmpty) {
      _message('卓IDを入力してください。');
      return;
    }

    setState(() => _joining = true);
    try {
      final findTable = widget.findTableById ??
          _repository.findWaitingTableById;
      final table = await findTable(tableId);
      if (!mounted) return;

      if (table == null) {
        _message('参加できる卓が見つかりません。卓IDを確認してください。');
        return;
      }

      final registerMember =
          widget.registerMember ?? _repository.joinWaitingTable;
      await registerMember(table.id);
      if (!mounted) return;

      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => TableLobbyPage(
            tableId: table.id,
            tableName: table.name,
            playerCount: table.playerCount,
            settings: table.settings,
            ownerName: table.ownerName,
            membersStream: widget.membersStream,
            seatsStream: widget.seatsStream,
            currentUserUid: widget.currentUserUid,
            repository: _repository,
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      if (error is StateError) {
        _message(error.message.toString());
      } else {
        _message('卓への参加に失敗しました。通信状態とFirestoreの設定を確認してください。');
      }
      debugPrint('Table join failed: $error');
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  Future<void> _startNextGame() async {
    final tableId = widget.historyTableId;
    if (tableId == null) return;
    try {
      await _repository.returnToLobby(tableId);
    } catch (error) {
      if (!mounted) return;
      _message(error is StateError
          ? error.message.toString()
          : '次の対局の準備に失敗しました。');
    }
  }

  Widget _buildHistorySection() {
    final tableId = widget.historyTableId;
    if (tableId == null) return const SizedBox.shrink();
    return StreamBuilder<List<GameResultRecord>>(
      stream: _repository.watchGameResults(tableId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Padding(
            padding: EdgeInsets.only(top: 24),
            child: Text('対局履歴を取得できませんでした。'),
          );
        }
        if (!snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final results = snapshot.data!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 28),
            const Text(
              '対局履歴',
              style: TextStyle(
                color: _ink,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (widget.historyTableName != null) ...[
              const SizedBox(height: 4),
              Text(widget.historyTableName!,
                  style: const TextStyle(color: Colors.black54, fontSize: 13)),
            ],
            const SizedBox(height: 12),
            if (results.isEmpty)
              const Text('対局結果はまだありません。',
                  style: TextStyle(color: Colors.black54)),
            for (var index = 0; index < results.length; index++)
              _buildGameResultCard(results[index], results.length - index),
          ],
        );
      },
    );
  }

  Widget _buildGameResultCard(GameResultRecord record, int gameNumber) {
    final players = record.players.entries.toList()
      ..sort((a, b) => a.value.rank.compareTo(b.value.rank));
    String formatScore(int score) => score.toString().replaceAllMapped(
      RegExp(r'\\B(?=(\\d{3})+(?!\\d))'),
      (_) => ',',
    );
    String formatPoint(double point) {
      final value = point == point.roundToDouble()
          ? point.toInt().toString()
          : point.toStringAsFixed(1);
      return point > 0 ? '+$value' : value;
    }

    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE1E6DF)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '第${gameNumber}回の対局',
              style: const TextStyle(
                color: _ink,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (record.completedAt != null)
              Text(
                '${record.completedAt!.year}/${record.completedAt!.month.toString().padLeft(2, '0')}/${record.completedAt!.day.toString().padLeft(2, '0')}',
                style: const TextStyle(color: Colors.black45, fontSize: 12),
              ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                horizontalMargin: 4,
                columnSpacing: 16,
                columns: const [
                  DataColumn(label: Text('順位')),
                  DataColumn(label: Text('プレイヤー')),
                  DataColumn(label: Text('素点'), numeric: true),
                  DataColumn(label: Text('最終ポイント'), numeric: true),
                ],
                rows: [
                  for (final entry in players)
                    DataRow(cells: [
                      DataCell(Text('${entry.value.rank}位')),
                      DataCell(Text(entry.value.displayName)),
                      DataCell(Text(formatScore(entry.value.score))),
                      DataCell(Text(formatPoint(entry.value.point))),
                    ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.historyTableId != null) {
      return StreamBuilder<String>(
        stream: _repository.watchStatus(widget.historyTableId!),
        builder: (context, statusSnapshot) {
          if (statusSnapshot.data == 'waiting') {
            return FutureBuilder<TableInfo?>(
              future: _repository.findWaitingTableById(widget.historyTableId!),
              builder: (context, tableSnapshot) {
                final table = tableSnapshot.data;
                if (table == null) {
                  return const Scaffold(
                    body: Center(child: CircularProgressIndicator()),
                  );
                }
                return TableLobbyPage(
                  tableId: table.id,
                  tableName: table.name,
                  playerCount: table.playerCount,
                  settings: table.settings,
                  ownerName: table.ownerName,
                  currentUserUid: widget.currentUserUid ?? _repository.currentUserUid,
                  repository: _repository,
                );
              },
            );
          }
          return _buildJoinScaffold();
        },
      );
    }
    return _buildJoinScaffold();
  }

  Widget _buildJoinScaffold() => Scaffold(
        appBar: AppBar(
          backgroundColor: _paper,
          foregroundColor: _ink,
          titleSpacing: 24,
          leading: IconButton(
            tooltip: 'ホームに戻る',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back),
          ),
          title: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.sports_esports, color: _gold, size: 26),
              SizedBox(width: 10),
              Text(
                '天棒',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  letterSpacing: 3,
                ),
              ),
            ],
          ),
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
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 40),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        '卓に参加',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _ink,
                          fontSize: 25,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        '参加する卓のIDを入力してください。',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.black54,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 28),
                      Card(
                        color: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: const BorderSide(color: Color(0xFFE5E1D7)),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                '卓ID',
                                style: TextStyle(
                                  color: _ink,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _tableId,
                                textInputAction: TextInputAction.search,
                                onSubmitted: (_) => _join(),
                                decoration: InputDecoration(
                                  hintText: 'ロビーに表示された卓IDを入力',
                                  filled: true,
                                  fillColor: _paper,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 18),
                              FilledButton.icon(
                                onPressed: _joining ? null : _join,
                                icon: _joining
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.login),
                                label: Text(
                                  _joining ? '検索中...' : '卓に参加する',
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: _green,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (widget.historyTableId != null) ...[
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: _startNextGame,
                          icon: const Icon(Icons.replay),
                          label: const Text('同じ卓で次の対局を始める'),
                          style: FilledButton.styleFrom(
                            backgroundColor: _green,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                          ),
                        ),
                        _buildHistorySection(),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
