import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Draws [child] off screen at [size] (logical pixels, times [pixelRatio])
/// and returns it as a PNG. The child gets the look (theme, text direction)
/// of [context] but is never shown, so it must not animate or load anything:
/// it is drawn once, as it first builds.
Future<Uint8List> widgetToPng(
  BuildContext context,
  Widget child, {
  required Size size,
  double pixelRatio = 3,
}) async {
  final boundary = RenderRepaintBoundary();
  final view = RenderView(
    view: View.of(context),
    configuration: ViewConfiguration(
      logicalConstraints: BoxConstraints.tight(size),
      physicalConstraints: BoxConstraints.tight(size * pixelRatio),
      devicePixelRatio: pixelRatio,
    ),
    child: boundary,
  );
  final pipeline = PipelineOwner()..rootNode = view;
  view.prepareInitialFrame();
  final focus = FocusManager();
  final owner = BuildOwner(focusManager: focus);
  Widget tree(Widget child) => MediaQuery(
    // The player's font size setting would break the fixed layout.
    data: MediaQueryData(size: size, devicePixelRatio: pixelRatio),
    child: Directionality(
      textDirection: Directionality.of(context),
      child: InheritedTheme.captureAll(context, child),
    ),
  );
  final root = RenderObjectToWidgetAdapter<RenderBox>(
    container: boundary,
    child: tree(child),
  ).attachToRenderTree(owner);
  try {
    owner
      ..buildScope(root)
      ..finalizeTree();
    pipeline
      ..flushLayout()
      ..flushCompositingBits()
      ..flushPaint();
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  } finally {
    // An empty tree unmounts the widgets.
    RenderObjectToWidgetAdapter<RenderBox>(container: boundary)
        .attachToRenderTree(owner, root);
    owner
      ..buildScope(root)
      ..finalizeTree();
    pipeline.rootNode = null;
    view.dispose();
    focus.dispose();
  }
}
