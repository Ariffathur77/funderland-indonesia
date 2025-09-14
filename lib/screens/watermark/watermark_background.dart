import 'package:flutter/material.dart';
import 'package:funderland_indonesia/assets/images/gambar.dart';

class WatermarkBackground extends StatelessWidget {
  final Widget child;
  const WatermarkBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // ✅ Konten utama
        child,

        // ✅ Watermark responsif di tengah
        Positioned.fill(
          child: IgnorePointer(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Opacity(
                opacity: 0.07, // transparansi
                child: FractionallySizedBox(
                  widthFactor: 0.7, // 70% dari lebar layar
                  child: Image.network(Gambar.background, fit: BoxFit.contain),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
