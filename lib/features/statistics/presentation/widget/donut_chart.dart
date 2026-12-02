import 'dart:math' as math;

import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:flutter/material.dart';

class _DonutSlice {
  final String id;
  final Color color;
  final double proportion;
  final bool isSelected;

  const _DonutSlice({
    required this.id,
    required this.color,
    required this.proportion,
    required this.isSelected,
  });
}

class DonutChart extends StatelessWidget {
  final List<MapEntry<String, int>> entries;
  final int totalMinor;
  final Map<String, dynamic> categoryMap;
  final String? selectedId;
  final ValueChanged<String> onSelect;

  const DonutChart({
    super.key,
    required this.entries,
    required this.totalMinor,
    required this.categoryMap,
    required this.selectedId,
    required this.onSelect,
  });

  static const double _size = 220;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    String centerTitle = 'Total';
    int centerAmount = totalMinor;
    Color centerColor = cs.onSurfaceVariant;

    if (selectedId != null) {
      final selectedEntry = entries.firstWhere(
        (e) => e.key == selectedId,
        orElse: () => MapEntry(selectedId!, 0),
      );
      final cat = categoryMap[selectedId];
      centerTitle = cat?.name ?? 'Selected';
      centerAmount = selectedEntry.value;
      if (cat != null) centerColor = Color(cat.colorValue);
    }

    final slices = entries.map((e) {
      final cat = categoryMap[e.key];
      return _DonutSlice(
        id: e.key,
        color: cat != null ? Color(cat.colorValue) : Colors.blueGrey,
        proportion: totalMinor > 0 ? e.value / totalMinor : 0.0,
        isSelected: selectedId == e.key,
      );
    }).toList();

    void handleTap(Offset p) {
      const c = Offset(_size / 2, _size / 2);
      final d = p - c;
      final dist = d.distance;
      if (dist < _size / 2 - 48 || dist > _size / 2) return;
      var angle = math.atan2(d.dy, d.dx) + math.pi / 2;
      if (angle < 0) angle += 2 * math.pi;
      var acc = 0.0;
      for (final s in slices) {
        acc += s.proportion * 2 * math.pi;
        if (angle <= acc) {
          onSelect(s.id);
          return;
        }
      }
    }

    return Column(
      children: [
        Center(
          child: GestureDetector(
            onTapUp: (d) => handleTap(d.localPosition),
            child: SizedBox(
              width: _size,
              height: _size,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 800),
                    curve: Curves.easeOutCubic,
                    builder: (_, progress, __) => CustomPaint(
                      size: const Size(_size, _size),
                      painter: _DonutChartPainter(
                        slices: slices,
                        progress: progress,
                        track: cs.surfaceContainerHighest,
                      ),
                    ),
                  ),
                  IgnorePointer(
                    child: Padding(
                      padding: const EdgeInsets.all(46),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            centerTitle,
                            style: tt.labelMedium?.copyWith(
                              color: centerColor,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              CurrencyFormatter.format(centerAmount),
                              style: tt.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          if (totalMinor > 0 && selectedId != null)
                            Text(
                              '${((centerAmount / totalMinor) * 100).toStringAsFixed(1)}%',
                              style: tt.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: entries.take(6).map((e) {
            final cat = categoryMap[e.key];
            final color = cat != null ? Color(cat.colorValue) : Colors.blueGrey;
            final isSel = selectedId == e.key;

            return GestureDetector(
              onTap: () => onSelect(e.key),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: isSel
                      ? color.withValues(alpha: 0.16)
                      : cs.surfaceContainerHigh.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isSel ? color : Colors.transparent,
                    width: 1.5,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration:
                          BoxDecoration(color: color, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      cat?.name ?? 'Other',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: isSel ? FontWeight.w800 : FontWeight.w500,
                        color: cs.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _DonutChartPainter extends CustomPainter {
  final List<_DonutSlice> slices;
  final double progress;
  final Color track;

  const _DonutChartPainter({
    required this.slices,
    required this.progress,
    required this.track,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    const stroke = 24.0;
    final radius = size.width / 2 - 18;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // faint track
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track.withValues(alpha: 0.5),
    );

    final visible = slices.where((s) => s.proportion > 0).toList();
    if (visible.isEmpty) return;

    // single slice: draw a full ring without a gap
    if (visible.length == 1) {
      final s = visible.first;
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s.isSelected ? stroke + 6 : stroke
          ..color = s.color,
      );
      return;
    }

    const gap = 0.045;
    var start = -math.pi / 2;
    for (final s in visible) {
      final full = s.proportion * 2 * math.pi * progress;
      final sweep = full - gap;
      if (sweep > 0) {
        canvas.drawArc(
          rect,
          start + gap / 2,
          sweep,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = s.isSelected ? stroke + 6 : stroke
            ..strokeCap = StrokeCap.butt
            ..color = s.color,
        );
      }
      start += full;
    }
  }

  @override
  bool shouldRepaint(_DonutChartPainter old) =>
      old.progress != progress ||
      old.track != track ||
      old.slices.length != slices.length ||
      !_sameSlices(old.slices, slices);

  bool _sameSlices(List<_DonutSlice> a, List<_DonutSlice> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id ||
          a[i].proportion != b[i].proportion ||
          a[i].isSelected != b[i].isSelected) {
        return false;
      }
    }
    return true;
  }
}
