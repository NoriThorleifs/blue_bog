import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../functions/sound.dart';

/// Clicks whenever a tap lands on something that takes taps: a button, a
/// chip, a tab, a menu item, or anything else with an `onTap`. Wraps the
/// whole app. Disabled buttons stay silent, and so does anything inside a
/// [QuietTap], which makes its own sound instead.
class UiClicks extends StatefulWidget {
  const UiClicks({super.key, required this.child});
  final Widget child;

  @override
  State<UiClicks> createState() => _UiClicksState();
}

class _UiClicksState extends State<UiClicks> {
  /// Pointers that went down on something tappable, and where.
  final _downs = <int, Offset>{};

  void _down(PointerDownEvent e) {
    if (_tappable(e.position, e.viewId)) _downs[e.pointer] = e.position;
  }

  void _up(PointerUpEvent e) {
    final from = _downs.remove(e.pointer);
    // A drag or a scroll that started on a button isn't a tap.
    if (from != null && (e.position - from).distance < kTouchSlop) {
      SoundBoard.instance.play(Sfx.click, volume: 0.7);
    }
  }

  static bool _tappable(Offset position, int viewId) {
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, position, viewId);
    var tappable = false;
    for (final entry in result.path) {
      switch (entry.target) {
        case RenderQuietTap():
          return false;
        // Material buttons, chips, tabs and ink wells, when enabled.
        case RenderMouseRegion(cursor: SystemMouseCursors.click):
        // A plain GestureDetector with an onTap.
        case RenderSemanticsGestureHandler(onTap: _?):
          tappable = true;
      }
    }
    return tappable;
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: _down,
    onPointerUp: _up,
    onPointerCancel: (e) => _downs.remove(e.pointer),
    child: widget.child,
  );
}

/// Taps inside play their own sound, not the default click.
class QuietTap extends SingleChildRenderObjectWidget {
  const QuietTap({super.key, super.child});

  @override
  RenderQuietTap createRenderObject(BuildContext context) => RenderQuietTap();
}

class RenderQuietTap extends RenderProxyBox {}
