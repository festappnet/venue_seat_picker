import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venue_seat_picker/src/layout_editor/layout_capacity_overlay.dart';
import 'package:venue_seat_picker/src/layout_editor/layout_native_text.dart';
import 'package:venue_seat_picker/venue_seat_picker.dart';

void main() {
  testWidgets('standing count follows title ink while zooming and panning', (
    tester,
  ) async {
    final id = newLayoutId();
    final document = VenueLayoutDocument(
      nodes: [
        LayoutNode(
          id: id,
          kind: 'capacityArea',
          label: 'Floor',
          x: 200,
          y: 120,
          width: 320,
          height: 120,
        ),
      ],
    );
    final native = LayoutNativeTextCache();
    addTearDown(native.dispose);
    final scene = native.update(
      {'items': [], 'issues': []},
      document,
      const {'font': TextStyle(fontFamily: 'Ahem')},
      (_) => 'font',
    );
    final overlay = LayoutCapacityOverlay({id: (occupied: 12, capacity: 30)});
    addTearDown(overlay.dispose);
    final title = overlay.titleBounds(scene, id)!;
    expect(title.height, inExclusiveRange(0, 120));
    final area = Path()
      ..addRect(
        Rect.fromCenter(center: title.bottomCenter, width: 320, height: 120),
      );
    const size = Size(72, 18);
    final full = LayoutCapacityOverlay.placement(area, title, size, 1)!;
    expect(full.count.top, title.bottom + 8);
    expect(full.count.center.dx, title.center.dx);
    expect(full.track!.top, full.count.bottom + 5);
    expect(full.track!.size, const Size(104, 5));
    const zoom = 2.0;
    final zoomed = LayoutCapacityOverlay.placement(area, title, size, zoom)!;
    expect(zoomed.count.size * zoom, full.count.size);
    expect(zoomed.track!.size * zoom, full.track!.size);

    const widerCount = Size(120, 18);
    final updated = LayoutCapacityOverlay.placement(area, title, widerCount, 1)!;
    expect(updated.track, full.track);
    final compact = LayoutCapacityOverlay.placement(area, title, size, .65)!;
    expect(compact.track, isNull);
    expect(LayoutCapacityOverlay.placement(area, title, size, .5), isNull);

    // Saved glyphs may be culled even though the count remains in view.
    final saved = <String, dynamic>{
      'items': <Map<String, dynamic>>[
        {
          'id': '$id:text',
          'nodeId': id,
          'kind': 'glyphs',
          'bounds': {
            'x': title.left,
            'y': title.top,
            'width': title.width,
            'height': title.height,
          },
        },
      ],
    };
    expect(
      cullScene(saved, {
        'x': full.count.left,
        'y': full.count.top,
        'width': 100,
        'height': 40,
      }),
      isEmpty,
    );
    expect(overlay.titleBounds(saved, id), title);
  });
}
