import 'dart:math' as math;

import 'package:flutter/material.dart';

void main() {
  runApp(const OmokApp());
}

enum Stone { black, white }

class OmokApp extends StatelessWidget {
  const OmokApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '오목 게임',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF8D5B2D)),
        useMaterial3: true,
      ),
      home: const OmokPage(),
    );
  }
}

class OmokPage extends StatefulWidget {
  const OmokPage({super.key});

  @override
  State<OmokPage> createState() => _OmokPageState();
}

class _OmokPageState extends State<OmokPage> {
  static const int boardSize = 15;

  late List<List<Stone?>> _board;
  final List<({int row, int col, Stone stone})> _history = [];
  Stone _currentTurn = Stone.black;
  Stone? _winner;
  bool _isDraw = false;
  List<(int, int)> _winningLine = [];

  @override
  void initState() {
    super.initState();
    _resetGame();
  }

  void _resetGame() {
    setState(() {
      _board = List.generate(
        boardSize,
        (_) => List<Stone?>.filled(boardSize, null),
      );
      _history.clear();
      _currentTurn = Stone.black;
      _winner = null;
      _isDraw = false;
      _winningLine = [];
    });
  }

  void _undo() {
    if (_history.isEmpty) return;
    setState(() {
      final last = _history.removeLast();
      _board[last.row][last.col] = null;
      _currentTurn = last.stone;
      _winner = null;
      _isDraw = false;
      _winningLine = [];
    });
  }

  void _placeStone(int row, int col) {
    if (_winner != null || _isDraw) return;
    if (_board[row][col] != null) return;

    setState(() {
      _board[row][col] = _currentTurn;
      _history.add((row: row, col: col, stone: _currentTurn));

      final line = _findWinningLine(row, col, _currentTurn);
      if (line.isNotEmpty) {
        _winner = _currentTurn;
        _winningLine = line;
      } else if (_history.length == boardSize * boardSize) {
        _isDraw = true;
      } else {
        _currentTurn = _currentTurn == Stone.black ? Stone.white : Stone.black;
      }
    });
  }

  List<(int, int)> _findWinningLine(int row, int col, Stone stone) {
    const directions = [
      (0, 1), // 가로
      (1, 0), // 세로
      (1, 1), // 대각선 (\)
      (1, -1), // 대각선 (/)
    ];

    for (final (dr, dc) in directions) {
      final line = <(int, int)>[(row, col)];

      for (var step = 1; step < boardSize; step++) {
        final r = row + dr * step;
        final c = col + dc * step;
        if (r < 0 || r >= boardSize || c < 0 || c >= boardSize) break;
        if (_board[r][c] != stone) break;
        line.add((r, c));
      }

      for (var step = 1; step < boardSize; step++) {
        final r = row - dr * step;
        final c = col - dc * step;
        if (r < 0 || r >= boardSize || c < 0 || c >= boardSize) break;
        if (_board[r][c] != stone) break;
        line.insert(0, (r, c));
      }

      if (line.length >= 5) {
        return line;
      }
    }
    return [];
  }

  void _handleBoardTap(TapUpDetails details, double sideLength) {
    final cellSize = sideLength / (boardSize + 1);
    final col = ((details.localPosition.dx / cellSize) - 1).round();
    final row = ((details.localPosition.dy / cellSize) - 1).round();

    if (row >= 0 && row < boardSize && col >= 0 && col < boardSize) {
      _placeStone(row, col);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lastMove = _history.isNotEmpty ? _history.last : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('오목 게임 (15×15)'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: '한 수 무르기',
            onPressed: _history.isEmpty ? null : _undo,
            icon: const Icon(Icons.undo),
          ),
          IconButton(
            tooltip: '새 게임',
            onPressed: _resetGame,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              _StatusBanner(
                currentTurn: _currentTurn,
                winner: _winner,
                isDraw: _isDraw,
                moveCount: _history.length,
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Center(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final side = math.min(
                        constraints.maxWidth,
                        constraints.maxHeight,
                      );
                      return SizedBox(
                        width: side,
                        height: side,
                        child: GestureDetector(
                          onTapUp: (details) => _handleBoardTap(details, side),
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFDEB887),
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: const [
                                BoxShadow(
                                  color: Colors.black26,
                                  blurRadius: 10,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: CustomPaint(
                              painter: _OmokBoardPainter(
                                boardSize: boardSize,
                                board: _board,
                                lastMove: lastMove,
                                winningLine: _winningLine,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: _history.isEmpty ? null : _undo,
                    icon: const Icon(Icons.undo),
                    label: const Text('무르기'),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    onPressed: _resetGame,
                    icon: const Icon(Icons.refresh),
                    label: const Text('새 게임'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.currentTurn,
    required this.winner,
    required this.isDraw,
    required this.moveCount,
  });

  final Stone currentTurn;
  final Stone? winner;
  final bool isDraw;
  final int moveCount;

  @override
  Widget build(BuildContext context) {
    final String message;
    final Stone? displayStone;

    if (winner != null) {
      message = winner == Stone.black ? '흑돌 승리!' : '백돌 승리!';
      displayStone = winner;
    } else if (isDraw) {
      message = '무승부입니다!';
      displayStone = null;
    } else {
      message = currentTurn == Stone.black ? '흑돌 차례' : '백돌 차례';
      displayStone = currentTurn;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: winner != null
            ? Theme.of(context).colorScheme.primaryContainer
            : Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              if (displayStone != null) ...[
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: displayStone == Stone.black
                        ? Colors.black
                        : Colors.white,
                    border: Border.all(color: Colors.black54),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Text(
                message,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ],
          ),
          Text(
            '$moveCount수',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _OmokBoardPainter extends CustomPainter {
  const _OmokBoardPainter({
    required this.boardSize,
    required this.board,
    required this.lastMove,
    required this.winningLine,
  });

  final int boardSize;
  final List<List<Stone?>> board;
  final ({int row, int col, Stone stone})? lastMove;
  final List<(int, int)> winningLine;

  @override
  void paint(Canvas canvas, Size size) {
    final cellSize = size.width / (boardSize + 1);
    final linePaint = Paint()
      ..color = const Color(0xFF5D4037)
      ..strokeWidth = 1.1;

    for (var i = 0; i < boardSize; i++) {
      final offset = cellSize * (i + 1);
      canvas.drawLine(
        Offset(cellSize, offset),
        Offset(cellSize * boardSize, offset),
        linePaint,
      );
      canvas.drawLine(
        Offset(offset, cellSize),
        Offset(offset, cellSize * boardSize),
        linePaint,
      );
    }

    // 화점 (3, 7, 11 교차점)
    final starPaint = Paint()..color = const Color(0xFF4E342E);
    const starIndices = [3, 7, 11];
    for (final r in starIndices) {
      for (final c in starIndices) {
        if ((r == 7 && c == 7) || (r != 7 && c != 7)) {
          canvas.drawCircle(
            Offset(cellSize * (c + 1), cellSize * (r + 1)),
            3.2,
            starPaint,
          );
        }
      }
    }

    final stoneRadius = cellSize * 0.42;
    for (var r = 0; r < boardSize; r++) {
      for (var c = 0; c < boardSize; c++) {
        final stone = board[r][c];
        if (stone == null) continue;

        final center = Offset(cellSize * (c + 1), cellSize * (r + 1));

        canvas.drawCircle(
          center + const Offset(1.5, 2.0),
          stoneRadius,
          Paint()..color = Colors.black26,
        );

        final stonePaint = Paint()
          ..color = stone == Stone.black ? const Color(0xFF1A1A1A) : Colors.white;
        canvas.drawCircle(center, stoneRadius, stonePaint);

        if (stone == Stone.white) {
          canvas.drawCircle(
            center,
            stoneRadius,
            Paint()
              ..color = Colors.black38
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.0,
          );
        }

        if (lastMove != null && lastMove!.row == r && lastMove!.col == c) {
          canvas.drawCircle(
            center,
            stoneRadius * 0.25,
            Paint()..color = Colors.redAccent,
          );
        }
      }
    }

    if (winningLine.length >= 5) {
      final first = winningLine.first;
      final last = winningLine.last;
      final winPaint = Paint()
        ..color = Colors.redAccent.withValues(alpha: 0.75)
        ..strokeWidth = 4.0
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(
        Offset(cellSize * (first.$2 + 1), cellSize * (first.$1 + 1)),
        Offset(cellSize * (last.$2 + 1), cellSize * (last.$1 + 1)),
        winPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _OmokBoardPainter oldDelegate) => true;
}
