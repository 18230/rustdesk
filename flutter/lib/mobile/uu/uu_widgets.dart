// UU-Remote style session chrome, ported from the OpenParsec Android fork:
//  * a black bar on the right edge (操作 / 键盘 / 显示桌面 / 展示所有窗口)
//  * round left / right mouse buttons at the bottom centre
//  * a vertical wheel at the right centre with haptic ticks
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../models/input_model.dart';
import '../../models/model.dart';

const double kUuSideBarWidth = 64;

enum UuGlyph { menu, keyboard, desktop, windows }

class UuSideBarItem {
  final UuGlyph glyph;
  final String label;
  final void Function(BuildContext itemContext) onTap;
  UuSideBarItem(this.glyph, this.label, this.onTap);
}

class UuSideBar extends StatelessWidget {
  final List<UuSideBarItem> items;
  const UuSideBar({Key? key, required this.items}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: kUuSideBarWidth,
      color: Colors.black,
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: items
            .map((it) => Expanded(child: _UuSideBarButton(item: it)))
            .toList(),
      ),
    );
  }
}

class _UuSideBarButton extends StatefulWidget {
  final UuSideBarItem item;
  const _UuSideBarButton({required this.item});
  @override
  State<_UuSideBarButton> createState() => _UuSideBarButtonState();
}

class _UuSideBarButtonState extends State<_UuSideBarButton> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: () => widget.item.onTap(context),
      child: Opacity(
        opacity: _down ? 0.5 : 1,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
                width: 24,
                height: 24,
                child: CustomPaint(painter: _GlyphPainter(widget.item.glyph))),
            const SizedBox(height: 4),
            Text(widget.item.label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: const TextStyle(color: Colors.white, fontSize: 10)),
          ],
        ),
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  final UuGlyph glyph;
  _GlyphPainter(this.glyph);

  @override
  void paint(Canvas c, Size size) {
    final w = size.width, h = size.height;
    const s = 1.5;
    final p = Paint()
      ..color = Colors.white
      ..strokeWidth = s
      ..style = PaintingStyle.stroke
      ..isAntiAlias = true;
    final fill = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    const inset = s;
    switch (glyph) {
      case UuGlyph.menu:
        final ph = h * 0.30;
        final a = Rect.fromLTWH(inset, h * 0.14, w - 2 * inset, ph);
        final b = Rect.fromLTWH(inset, h * 0.56, w - 2 * inset, ph);
        c.drawRRect(RRect.fromRectAndRadius(a, Radius.circular(ph / 2)), p);
        c.drawRRect(RRect.fromRectAndRadius(b, Radius.circular(ph / 2)), p);
        c.drawCircle(Offset(a.left + ph / 2, a.center.dy), ph * 0.28, fill);
        c.drawCircle(Offset(b.right - ph / 2, b.center.dy), ph * 0.28, fill);
        break;
      case UuGlyph.keyboard:
        final r = Rect.fromLTRB(inset, h * 0.14, w - inset, h * 0.86);
        c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(3.5)), p);
        final kw = r.width / 6, kh = r.height / 4.5;
        for (var row = 0; row < 2; row++) {
          for (var col = 0; col < 5; col++) {
            final cx = r.left + kw * (col + 0.5) + kw * 0.5;
            final cy = r.top + kh * (row + 0.9);
            c.drawRect(Rect.fromLTRB(cx - s, cy - s, cx + s, cy + s), fill);
          }
        }
        final sy = r.top + kh * 2.9;
        c.drawRect(
            Rect.fromLTRB(r.left + kw * 1.6, sy - s / 1.5, r.right - kw * 1.6,
                sy + s / 1.5),
            fill);
        break;
      case UuGlyph.desktop:
        final r = Rect.fromLTRB(inset, h * 0.12, w - inset, h * 0.80);
        c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(3.5)), p);
        c.drawLine(Offset(w * 0.3, h * 0.92), Offset(w * 0.7, h * 0.92), p);
        for (var i = 0; i < 3; i++) {
          final y = r.top + 4 + i * 3.5;
          c.drawRect(Rect.fromLTRB(r.left + 3.5, y, r.left + 5.5, y + 1.5), fill);
          c.drawRect(Rect.fromLTRB(r.left + 7, y, r.left + 11, y + 1.5), fill);
        }
        break;
      case UuGlyph.windows:
        final r = Rect.fromLTRB(inset, h * 0.12, w - inset, h * 0.88);
        c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(3)), p);
        final ty = r.top + r.height * 0.28;
        c.drawLine(Offset(r.left, ty), Offset(r.right, ty), p);
        c.drawLine(Offset(r.center.dx, ty), Offset(r.center.dx, r.bottom), p);
        final my = r.top + r.height * 0.64;
        c.drawLine(Offset(r.left, my), Offset(r.right, my), p);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _GlyphPainter old) => old.glyph != glyph;
}

/// Round L / R buttons (bottom centre) and the wheel (right centre).
/// Lives above the canvas gesture region, so a finger on a button never
/// reaches the canvas; another finger on the canvas still moves the cursor,
/// which gives "hold L, drag with the other finger".
class UuMouseOverlay extends StatelessWidget {
  final FFI ffi;
  const UuMouseOverlay({Key? key, required this.ffi}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (ffi.inputModel.isPhysicalMouse.value) return const Offstage();
      return Stack(children: [
        Positioned(
          left: 0,
          right: 0,
          bottom: 20,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _UuMouseButton(ffi: ffi, left: true),
              const SizedBox(width: 36),
              _UuMouseButton(ffi: ffi, left: false),
            ],
          ),
        ),
        Positioned(
          right: 24,
          top: 0,
          bottom: 0,
          child: Center(child: _UuWheel(ffi: ffi)),
        ),
      ]);
    });
  }
}

class _UuMouseButton extends StatefulWidget {
  final FFI ffi;
  final bool left;
  const _UuMouseButton({required this.ffi, required this.left});
  @override
  State<_UuMouseButton> createState() => _UuMouseButtonState();
}

class _UuMouseButtonState extends State<_UuMouseButton> {
  bool _down = false;
  bool _sentDown = false;
  int? _pointer;

  MouseButtons get _button =>
      widget.left ? MouseButtons.left : MouseButtons.right;

  Future<void> _press() async {
    setState(() => _down = true);
    await widget.ffi.cursorModel.syncCursorPosition();
    _sentDown = true;
    await widget.ffi.inputModel.tapDown(_button);
  }

  Future<void> _release() async {
    if (mounted) setState(() => _down = false);
    if (_sentDown) {
      _sentDown = false;
      await widget.ffi.inputModel.tapUp(_button);
    }
  }

  @override
  void dispose() {
    if (_sentDown) {
      _sentDown = false;
      widget.ffi.inputModel.tapUp(_button);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        if (_pointer != null) return;
        _pointer = e.pointer;
        _press();
      },
      onPointerUp: (e) {
        if (e.pointer != _pointer) return;
        _pointer = null;
        _release();
      },
      onPointerCancel: (e) {
        if (e.pointer != _pointer) return;
        _pointer = null;
        _release();
      },
      child: SizedBox(
        width: 56,
        height: 56,
        child: CustomPaint(painter: _MouseGlyphPainter(widget.left, _down)),
      ),
    );
  }
}

class _MouseGlyphPainter extends CustomPainter {
  final bool left;
  final bool pressed;
  _MouseGlyphPainter(this.left, this.pressed);

  @override
  void paint(Canvas c, Size size) {
    final w = size.width, h = size.height;
    final r = (w < h ? w : h) / 2;
    final p = Paint()..isAntiAlias = true;
    p.color = pressed ? const Color(0xCC9CA3AF) : const Color(0x99A0A0A0);
    c.drawCircle(Offset(w / 2, h / 2), r, p);
    final bw = r * 0.8, bh = r * 1.05;
    final l = w / 2 - bw / 2, t = h / 2 - bh / 2;
    final body = RRect.fromRectAndRadius(
        Rect.fromLTWH(l, t, bw, bh), Radius.circular(bw / 2));
    p.color = const Color(0xFFF3F4F6);
    c.drawRRect(body, p);
    c.save();
    c.clipRect(left
        ? Rect.fromLTRB(l, t, w / 2, t + bh * 0.42)
        : Rect.fromLTRB(w / 2, t, l + bw, t + bh * 0.42));
    p.color = pressed ? const Color(0xFF1D4ED8) : const Color(0xFF3B82F6);
    c.drawRRect(body, p);
    c.restore();
    final st = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xFF111827);
    c.drawRRect(body, st);
    c.drawLine(Offset(w / 2, t), Offset(w / 2, t + bh * 0.42), st);
    c.drawLine(Offset(l, t + bh * 0.42), Offset(l + bw, t + bh * 0.42), st);
  }

  @override
  bool shouldRepaint(covariant _MouseGlyphPainter old) =>
      old.left != left || old.pressed != pressed;
}

/// Press-and-drag wheel: dragging moves the host's scroll wheel one tick per
/// 8 px with a haptic click and the wheel rolls along; a quick tap is a
/// middle click.
class _UuWheel extends StatefulWidget {
  final FFI ffi;
  const _UuWheel({required this.ffi});
  @override
  State<_UuWheel> createState() => _UuWheelState();
}

class _UuWheelState extends State<_UuWheel> {
  static const double _pxPerTick = 8;
  static const int _middleClickMaxMs = 220;
  bool _down = false;
  double _accum = 0;
  bool _scrolled = false;
  int _downAt = 0;
  double _nudge = 0;
  Timer? _spring;
  int? _pointer;

  void _roll(int ticks) {
    _spring?.cancel();
    setState(() {
      _nudge = (_nudge + (ticks > 0 ? 3 : -3)).clamp(-10.0, 10.0);
    });
    _spring = Timer(const Duration(milliseconds: 90), _springBack);
  }

  void _springBack() {
    if (!mounted) return;
    setState(() {
      _nudge *= 0.5;
      if (_nudge.abs() < 1) _nudge = 0;
    });
    if (_nudge != 0) {
      _spring = Timer(const Duration(milliseconds: 16), _springBack);
    }
  }

  @override
  void dispose() {
    _spring?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        if (_pointer != null) return;
        _pointer = e.pointer;
        setState(() => _down = true);
        _accum = 0;
        _scrolled = false;
        _downAt = DateTime.now().millisecondsSinceEpoch;
      },
      onPointerMove: (e) {
        if (e.pointer != _pointer) return;
        _accum += e.delta.dy;
        final ticks = (_accum / _pxPerTick).truncate();
        if (ticks != 0) {
          _accum -= ticks * _pxPerTick;
          _scrolled = true;
          // Finger down = page down (touchpad convention); RustDesk's wheel
          // uses negative y for scrolling down.
          widget.ffi.inputModel.scroll(-ticks);
          HapticFeedback.selectionClick();
          _roll(ticks);
        }
      },
      onPointerUp: (e) {
        if (e.pointer != _pointer) return;
        _pointer = null;
        setState(() => _down = false);
        final quick =
            DateTime.now().millisecondsSinceEpoch - _downAt < _middleClickMaxMs;
        if (!_scrolled && quick) {
          widget.ffi.inputModel.tap(MouseButtons.wheel);
        }
      },
      onPointerCancel: (e) {
        if (e.pointer != _pointer) return;
        _pointer = null;
        setState(() => _down = false);
      },
      child: SizedBox(
        width: 34,
        height: 140,
        child: CustomPaint(painter: _WheelPainter(_down, _nudge)),
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  final bool pressed;
  final double nudge;
  _WheelPainter(this.pressed, this.nudge);

  @override
  void paint(Canvas c, Size size) {
    final w = size.width, h = size.height;
    final p = Paint()..isAntiAlias = true;
    p.color = pressed ? const Color(0xD0B0B0B4) : const Color(0xB0A8A8AC);
    c.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(0, 0, w, h), Radius.circular(w / 2)),
        p);
    final ww = w - 4, wh = h * 0.46;
    final wl = (w - ww) / 2, wt = (h - wh) / 2 + nudge;
    final body = RRect.fromRectAndRadius(
        Rect.fromLTWH(wl, wt, ww, wh), const Radius.circular(8));
    p.color = const Color(0xFFF3F4F6);
    c.drawRRect(body, p);
    // ribs
    final rib = Paint()
      ..color = const Color(0x33111827)
      ..strokeWidth = 1;
    for (var y = wt + 6.0; y < wt + wh - 4; y += 6) {
      c.drawLine(Offset(wl + 5, y), Offset(wl + ww - 5, y), rib);
    }
    final st = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xFF111827);
    c.drawRRect(body, st);
    p.color = const Color(0xFF3B82F6);
    final cx = wl + ww / 2, ah = ww * 0.22;
    final upY = wt + wh * 0.16, dnY = wt + wh - wh * 0.16;
    c.drawPath(
        Path()
          ..moveTo(cx, upY)
          ..lineTo(cx - ah, upY + ah)
          ..lineTo(cx + ah, upY + ah)
          ..close(),
        p);
    c.drawPath(
        Path()
          ..moveTo(cx, dnY)
          ..lineTo(cx - ah, dnY - ah)
          ..lineTo(cx + ah, dnY - ah)
          ..close(),
        p);
    c.drawCircle(Offset(cx, wt + wh / 2), ww * 0.14, p);
  }

  @override
  bool shouldRepaint(covariant _WheelPainter old) =>
      old.pressed != pressed || old.nudge != nudge;
}
