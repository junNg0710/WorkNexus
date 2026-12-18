import 'package:flutter/widgets.dart';
import 'package:qr/qr.dart';

/// [data] as a QR code a phone's camera reads: [ink] squares on a [paper]
/// tile with the quiet zone round them the code needs, whatever the app's
/// theme. Draws nothing when [data] is too long for one.
class QrCodeView extends StatelessWidget {
  const QrCodeView({
    super.key,
    required this.data,
    required this.size,
    required this.ink,
    required this.paper,
    this.semanticLabel,
  });

  final String data;
  final double size;
  final Color ink;
  final Color paper;
  final String? semanticLabel;

  /// The light margin round the code, in modules, as the standard asks.
  static const quietModules = 4;

  @override
  Widget build(BuildContext context) {
    final image = _imageOf(data);
    return Semantics(
      label: semanticLabel,
      image: true,
      child: SizedBox.square(
        dimension: size,
        child: image == null
            ? null
            : CustomPaint(
                painter: _QrPainter(image, ink: ink, paper: paper),
              ),
      ),
    );
  }

  static QrImage? _imageOf(String data) {
    try {
      return QrImage(
        QrCode(
          payload: QrPayload.fromString(data),
          errorCorrectLevel: QrErrorCorrectLevel.low,
        ),
      );
    } on InputTooLongException {
      return null;
    }
  }
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.image, {required this.ink, required this.paper});

  final QrImage image;
  final Color ink;
  final Color paper;

  @override
  void paint(Canvas canvas, Size size) {
    final count = image.moduleCount;
    final module = size.shortestSide / (count + 2 * QrCodeView.quietModules);
    final origin = module * QrCodeView.quietModules;
    canvas.drawRect(Offset.zero & size, Paint()..color = paper);
    final path = Path();
    for (var y = 0; y < count; y++) {
      for (var x = 0; x < count; x++) {
        if (image.isDark(y, x)) {
          path.addRect(
            Rect.fromLTWH(
              origin + x * module,
              origin + y * module,
              module,
              module,
            ),
          );
        }
      }
    }
    // Squares that touch must not show a hairline between them.
    canvas.drawPath(
      path,
      Paint()
        ..color = ink
        ..isAntiAlias = false,
    );
  }

  @override
  bool shouldRepaint(_QrPainter old) =>
      old.image != image || old.ink != ink || old.paper != paper;
}
