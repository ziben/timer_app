import 'package:flutter/material.dart';

import '../../../core/design_system/app_feedback.dart';
import '../../../core/design_system/app_surfaces.dart';
import '../../../providers/records_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/time_formatter.dart';

/// 近 12 周（84 天）专注热力图，使用单层 CustomPainter + 点击坐标命中检测。
class ActivityHeatmap extends StatefulWidget {
  const ActivityHeatmap({
    super.key,
    required this.cells,
  });

  final List<HeatmapCell> cells;

  @override
  State<ActivityHeatmap> createState() => _ActivityHeatmapState();
}

class _ActivityHeatmapState extends State<ActivityHeatmap> {
  int? _selectedIndex;

  void _handleTap(Offset localPosition, double width) {
    if (widget.cells.length < 84) return;
    const cols = 12;
    const rows = 7;
    const gap = 5.0;
    final cellSize = (width - gap * (cols - 1)) / cols;
    if (cellSize <= 0) return;

    final col = (localPosition.dx / (cellSize + gap)).floor();
    final row = (localPosition.dy / (cellSize + gap)).floor();
    if (col < 0 || col >= cols || row < 0 || row >= rows) return;

    final index = col * rows + row;
    if (index >= 0 && index < widget.cells.length) {
      AppHaptics.selection();
      setState(() {
        _selectedIndex = _selectedIndex == index ? null : index;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    if (widget.cells.length < 84) return const SizedBox.shrink();

    final selectedCell = (_selectedIndex != null &&
            _selectedIndex! >= 0 &&
            _selectedIndex! < widget.cells.length)
        ? widget.cells[_selectedIndex!]
        : null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: InstrumentCard(
        borderRadius: 24,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '近 12 周热力图',
                  style: TextStyle(
                    color: palette.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                Text(
                  selectedCell != null
                      ? '${selectedCell.date.substring(5)} · ${TimeFormatter.formatDurationCompactChinese(selectedCell.durationSeconds)}'
                      : '点击格子查看详情',
                  style: TextStyle(
                    color: selectedCell != null
                        ? palette.accentStrong
                        : palette.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                const cols = 12;
                const rows = 7;
                const gap = 5.0;
                final cellSize = ((width - gap * (cols - 1)) / cols)
                    .clamp(8.0, 26.0);
                final gridWidth = cols * cellSize + (cols - 1) * gap;
                final gridHeight = rows * cellSize + (rows - 1) * gap;

                return Center(
                  child: GestureDetector(
                    onTapDown: (details) =>
                        _handleTap(details.localPosition, gridWidth),
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: Size(gridWidth, gridHeight),
                        painter: _HeatmapPainter(
                          cells: widget.cells,
                          selectedIndex: _selectedIndex,
                          cellSize: cellSize,
                          gap: gap,
                          emptyColor: palette.surfaceMuted,
                          accentColor: palette.accent,
                          selectedRingColor: palette.ink,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _HeatmapPainter extends CustomPainter {
  const _HeatmapPainter({
    required this.cells,
    required this.selectedIndex,
    required this.cellSize,
    required this.gap,
    required this.emptyColor,
    required this.accentColor,
    required this.selectedRingColor,
  });

  final List<HeatmapCell> cells;
  final int? selectedIndex;
  final double cellSize;
  final double gap;
  final Color emptyColor;
  final Color accentColor;
  final Color selectedRingColor;

  @override
  void paint(Canvas canvas, Size size) {
    const cols = 12;
    const rows = 7;
    final paints = [
      Paint()..color = emptyColor,
      Paint()..color = accentColor.withValues(alpha: 0.25),
      Paint()..color = accentColor.withValues(alpha: 0.48),
      Paint()..color = accentColor.withValues(alpha: 0.72),
      Paint()..color = accentColor,
    ];

    for (var col = 0; col < cols; col++) {
      for (var row = 0; row < rows; row++) {
        final idx = col * rows + row;
        if (idx >= cells.length) continue;
        final cell = cells[idx];
        final x = col * (cellSize + gap);
        final y = row * (cellSize + gap);
        final rrect = RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, cellSize, cellSize),
          const Radius.circular(4),
        );
        canvas.drawRRect(
          rrect,
          paints[cell.intensityLevel.clamp(0, 4)],
        );
        if (selectedIndex == idx) {
          canvas.drawRRect(
            rrect,
            Paint()
              ..color = selectedRingColor
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.6,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HeatmapPainter oldDelegate) {
    return oldDelegate.cells != cells ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.cellSize != cellSize ||
        oldDelegate.emptyColor != emptyColor ||
        oldDelegate.accentColor != accentColor;
  }
}
