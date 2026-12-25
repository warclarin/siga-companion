import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// The app's logo: an electric bill. The phone's app icons are made from the
/// same drawing by `tool/generate_icons.dart`; run that after changing it.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(size * logoCorner),
    child: CustomPaint(size: Size.square(size), painter: const _LogoPainter()),
  );
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    paintLogoBackground(canvas);
    paintLogoBill(canvas);
  }

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) => false;
}

/// Corner radius, as a share of the logo's width.
const logoCorner = 0.24;

const _square = Rect.fromLTWH(0, 0, 100, 100);

/// Fills a 100 × 100 square.
void paintLogoBackground(Canvas canvas) => canvas.drawRect(
  _square,
  Paint()
    ..shader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFFFD42E), Color(0xFFF78F1E)],
    ).createShader(_square),
);

/// Draws the bill in the middle of a 100 × 100 square. With [oneColor] it is
/// plain white with the bolt cut out, for phones that tint their icons.
void paintLogoBill(Canvas canvas, {bool oneColor = false}) {
  const left = 29.0, right = 71.0, top = 22.0, bottom = 78.0;
  const teeth = 4, tooth = (right - left) / teeth;
  final bill = Path()
    ..moveTo(left, top)
    ..lineTo(right, top)
    ..lineTo(right, bottom);
  for (var i = 0; i < teeth; i++) {
    bill
      ..lineTo(right - tooth * (i + 0.5), bottom - 7)
      ..lineTo(right - tooth * (i + 1), bottom);
  }
  bill.close();
  final bolt = Path()
    ..addPolygon(const [
      Offset(55, 25),
      Offset(38, 50.5),
      Offset(48.5, 50.5),
      Offset(45, 69),
      Offset(62, 42),
      Offset(51.5, 42),
    ], true);

  if (oneColor) {
    canvas.saveLayer(_square, Paint());
    _fill(canvas, bill, Paint()..color = Colors.white, corner: 6);
    _fill(canvas, bolt, Paint()..blendMode = BlendMode.clear, corner: 3);
    canvas.restore();
    return;
  }
  _fill(
    canvas,
    bill.shift(const Offset(0, 2.5)),
    Paint()..color = const Color(0xFFE88A1A),
    corner: 6,
  );
  _fill(canvas, bill, Paint()..color = Colors.white, corner: 6);
  _fill(canvas, bolt, Paint()..color = brandOrange, corner: 3);
}

/// Fills [path] and rounds its corners with an outline of the same colour.
void _fill(Canvas canvas, Path path, Paint paint, {required double corner}) {
  canvas
    ..drawPath(path, paint)
    ..drawPath(
      path,
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = corner
        ..strokeJoin = StrokeJoin.round,
    );
}
