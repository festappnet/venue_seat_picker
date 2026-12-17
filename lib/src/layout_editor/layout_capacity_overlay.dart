import 'package:material_ui/material_ui.dart';

typedef CapacityOccupancy = ({int occupied, int capacity});

/// Transient inventory annotations. All geometry is in scene coordinates so
/// the count stays upright even for a rotated area. The overview fixes the
/// proportions of the indicator, and the camera zooms it with the plan.
class LayoutCapacityOverlay {
  LayoutCapacityOverlay(this.occupancy, {this.fontFamily});

  final Map<String, CapacityOccupancy> occupancy;
  final String? fontFamily;
  final _paragraphs = <(CapacityOccupancy, Color), TextPainter>{};
  final _areas = Expando<Path>();
  final _titles = <String, Rect>{};
  Map<String, dynamic>? _scene;

  void dispose() {
    for (final text in _paragraphs.values) {
      text.dispose();
    }
    _paragraphs.clear();
  }

  Rect? titleBounds(Map<String, dynamic> scene, String id) {
    // A title outside the viewport still anchors the visible count.
    if (!identical(scene, _scene)) {
      _scene = scene;
      _titles.clear();
      for (final item in scene['items'] as List) {
        final node = item['nodeId'];
        if (!occupancy.containsKey(node) || item['id'] != '$node:text') {
          continue;
        }
        final bounds = (item['nativeInkBounds'] ?? item['bounds']) as Map;
        _titles[node as String] = Rect.fromLTWH(
          (bounds['x'] as num).toDouble(),
          (bounds['y'] as num).toDouble(),
          (bounds['width'] as num).toDouble(),
          (bounds['height'] as num).toDouble(),
        );
      }
    }
    return _titles[id];
  }

  static ({Rect count, Rect? track})? placement(
    Path area,
    Rect? label,
    Size text,
    double overviewScale,
  ) {
    final bounds = area.getBounds().deflate(12 / overviewScale);
    if (bounds.isEmpty) return null;
    bool fits(Rect rect) =>
        rect.left >= bounds.left &&
        rect.right <= bounds.right &&
        rect.top >= bounds.top &&
        rect.bottom <= bounds.bottom &&
        area.contains(rect.topLeft) &&
        area.contains(rect.topRight) &&
        area.contains(rect.bottomLeft) &&
        area.contains(rect.bottomRight);

    final center = label?.center.dx ?? bounds.center.dx;
    final count = Rect.fromLTWH(
      center - text.width / (2 * overviewScale),
      label == null
          ? bounds.center.dy - text.height / (2 * overviewScale)
          : label.bottom + 8 / overviewScale,
      text.width / overviewScale,
      text.height / overviewScale,
    );
    if (!fits(count)) return null;
    final width = 104 / overviewScale;
    final track = Rect.fromLTWH(
      center - width / 2,
      count.bottom + 5 / overviewScale,
      width,
      5 / overviewScale,
    );
    return (count: count, track: fits(track) ? track : null);
  }

  void paint(
    Canvas canvas,
    Map<String, dynamic> scene,
    Map item,
    Path path,
    Matrix4 transform,
    double overviewScale,
    Color background,
  ) {
    final id = item['id'] as String;
    final value = occupancy[id];
    if (value == null) return;
    final area = _areas[item] ??= path.transform(transform.storage);
    final dark = background.computeLuminance() < .18;
    final ink = dark ? const Color(0xffeff6ff) : const Color(0xff173d61);
    final text = _paragraphs[(value, ink)] ??= (TextPainter(
      text: TextSpan(
        text: '${value.occupied} / ${value.capacity}',
        style: TextStyle(
          color: ink,
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout());
    final layout = placement(
      area,
      titleBounds(scene, id),
      text.size,
      overviewScale,
    );
    if (layout == null) return;
    canvas.save();
    canvas.clipPath(area);
    canvas.save();
    canvas.translate(layout.count.left, layout.count.top);
    canvas.scale(1 / overviewScale);
    text.paint(canvas, Offset.zero);
    canvas.restore();
    final track = layout.track;
    if (track != null) {
      final rounded = RRect.fromRectAndRadius(
        track,
        Radius.circular(track.height / 2),
      );
      canvas.drawRRect(rounded, Paint()..color = ink.withValues(alpha: .18));
      final ratio = (value.occupied / value.capacity).clamp(0.0, 1.0);
      canvas.clipRRect(rounded);
      canvas.drawRect(
        Rect.fromLTWH(track.left, track.top, track.width * ratio, track.height),
        Paint()
          ..color = dark ? const Color(0xff7cbbef) : const Color(0xff267fbe),
      );
    }
    canvas.restore();
  }
}
