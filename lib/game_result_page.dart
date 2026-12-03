import 'package:flutter/material.dart';

import 'table_lobby_page.dart';
import 'table_repository.dart';

const _resultInk = Color(0xFF18352E);
const _resultGreen = Color(0xFF245447);
const _resultGold = Color(0xFFD7B56D);
const _resultPaper = Color(0xFFF7F5EF);

class GameResultPage extends StatelessWidget {
  const GameResultPage({
    required this.tableId,
    required this.tableName,
    required this.repository,
    this.currentUserUid,
    super.key,
  });

  final String tableId;
  final String tableName;
  final TableRepository repository;
  final String? currentUserUid;

  String _formatScore(int value) =>
      value.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

  String _formatPoint(double value) {
    final text = value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toStringAsFixed(1);
    return value > 0 ? '+' + text : text;
  }

  Future<void> _startNextGame(BuildContext context) async {
    try {
      // 卓の状態を更新すると、結果画面を開いている全員がロビーへ切り替わる。
      await repository.returnToLobby(tableId);
    } catch (error) {
      if (!context.mounted) return;
      final message = error is StateError
          ? error.message.toString()
          : '次の対局の準備に失敗しました。';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<String>(
      stream: repository.watchStatus(tableId),
      builder: (context, statusSnapshot) {
        if (statusSnapshot.data == 'waiting') {
          return FutureBuilder<TableInfo?>(
            future: repository.findWaitingTableById(tableId),
            builder: (context, tableSnapshot) {
              if (tableSnapshot.hasError) {
                return const Scaffold(
                  body: Center(child: Text('卓情報を取得できませんでした。')),
                );
              }
              if (!tableSnapshot.hasData) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }
              final table = tableSnapshot.data!;
              return TableLobbyPage(
                tableId: table.id,
                tableName: table.name,
                playerCount: table.playerCount,
                settings: table.settings,
                ownerName: table.ownerName,
                currentUserUid: currentUserUid ?? repository.currentUserUid,
                repository: repository,
              );
            },
          );
        }
        return Scaffold(
          backgroundColor: _resultPaper,
          appBar: AppBar(
            backgroundColor: _resultPaper,
            foregroundColor: _resultInk,
            title: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.emoji_events_outlined, color: _resultGold, size: 25),
                SizedBox(width: 9),
                Text('対局結果', style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: StreamBuilder<List<GameResultRecord>>(
                  stream: repository.watchGameResults(tableId),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return const Center(child: Text('対局結果を取得できませんでした。'));
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final results = snapshot.data!;
                    if (results.isEmpty) {
                      return const Center(child: Text('対局結果はまだありません。'));
                    }
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                      children: [
                        Text(
                          tableName,
                          style: const TextStyle(
                            color: _resultInk,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '対局履歴 ' + results.length.toString() + '件',
                          style: const TextStyle(color: Colors.black54, fontSize: 13),
                        ),
                        const SizedBox(height: 16),
                        for (var index = 0; index < results.length; index++) ...[
                          _ResultCard(
                            title: '第' + (results.length - index).toString() + '回の対局',
                            record: results[index],
                            formatScore: _formatScore,
                            formatPoint: _formatPoint,
                          ),
                          const SizedBox(height: 12),
                        ],
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          onPressed: () => _startNextGame(context),
                          icon: const Icon(Icons.replay),
                          label: const Text('同じ卓で次の対局を始める'),
                          style: FilledButton.styleFrom(
                            backgroundColor: _resultGreen,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.title,
    required this.record,
    required this.formatScore,
    required this.formatPoint,
  });

  final String title;
  final GameResultRecord record;
  final String Function(int) formatScore;
  final String Function(double) formatPoint;

  @override
  Widget build(BuildContext context) {
    final players = record.players.entries.toList()
      ..sort((a, b) => a.value.rank.compareTo(b.value.rank));
    return Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE1E6DF)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: _resultInk,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (record.completedAt != null) ...[
              const SizedBox(height: 3),
              Text(
                record.completedAt!.year.toString() + '/' +
                    record.completedAt!.month.toString().padLeft(2, '0') + '/' +
                    record.completedAt!.day.toString().padLeft(2, '0'),
                style: const TextStyle(color: Colors.black45, fontSize: 12),
              ),
            ],
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                horizontalMargin: 8,
                columnSpacing: 22,
                headingRowHeight: 38,
                dataRowMinHeight: 42,
                dataRowMaxHeight: 48,
                columns: const [
                  DataColumn(label: Text('順位')),
                  DataColumn(label: Text('プレイヤー')),
                  DataColumn(label: Text('素点'), numeric: true),
                  DataColumn(label: Text('最終ポイント'), numeric: true),
                ],
                rows: [
                  for (final entry in players)
                    DataRow(
                      cells: [
                        DataCell(Text(entry.value.rank.toString() + '位')),
                        DataCell(Text(entry.value.displayName)),
                        DataCell(Text(formatScore(entry.value.score))),
                        DataCell(
                          Text(
                            formatPoint(entry.value.point),
                            style: TextStyle(
                              color: entry.value.point > 0
                                  ? _resultGreen
                                  : entry.value.point < 0
                                      ? const Color(0xFF9B4B43)
                                      : _resultInk,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
