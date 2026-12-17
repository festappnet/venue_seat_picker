import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venue_layout_core/venue_layout_core.dart' show compileScene;
import 'package:venue_seat_picker/src/layout_editor/layout_capacity_overlay.dart';
import 'package:venue_seat_picker/src/layout_editor/layout_native_text.dart';
import 'package:venue_seat_picker/src/layout_editor/widgets/layout_scene_surface.dart';
import 'package:venue_seat_picker/venue_seat_picker.dart';

void main() {
  testWidgets('standing count is anchored below the title ink', (tester) async {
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

    const widerCount = Size(120, 18);
    final updated = LayoutCapacityOverlay.placement(
      area,
      title,
      widerCount,
      1,
    )!;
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

  testWidgets(
    'standing count scales with the plan camera from its overview size',
    (tester) async {
      final id = newLayoutId();
      final scene = compileScene(
        VenueLayoutDocument(
          nodes: [
            LayoutNode(
              id: id,
              kind: 'capacityArea',
              x: 200,
              y: 200,
              width: 400,
              height: 300,
            ),
          ],
        ),
      );
      final overlay = LayoutCapacityOverlay({
        id: (occupied: 6, capacity: 128),
      }, fontFamily: 'Ahem');
      final camera = TransformationController();
      addTearDown(overlay.dispose);
      addTearDown(camera.dispose);
      final painter = LayoutScenePainter(
        scene: scene,
        resources: const {},
        selected: const {},
        scale: .5,
        offset: Offset.zero,
        canvasColor: Colors.white,
        selectionColor: Colors.blue,
        camera: camera,
        capacityOverlay: overlay,
      );

      Future<int> inkHeight() async {
        const size = 300;
        final recorder = ui.PictureRecorder();
        painter.paint(Canvas(recorder), const Size(300, 300));
        final picture = recorder.endRecording();
        final image = await picture.toImage(size, size);
        final pixels = (await image.toByteData())!;
        image.dispose();
        picture.dispose();
        final inkRows = <int>{};
        for (var y = 0; y < size; y++) {
          for (var x = 0; x < size; x++) {
            if (pixels.getUint32((y * size + x) * 4) == 0x173d61ff) {
              inkRows.add(y);
              break;
            }
          }
        }
        return inkRows.length;
      }

      final overview = (await tester.runAsync(inkHeight))!;
      camera.value = Matrix4.diagonal3Values(2, 2, 1);
      final zoomed = (await tester.runAsync(inkHeight))!;
      expect(overview, greaterThan(0));
      expect(zoomed, closeTo(overview * 2, 1));
    },
  );
}
