import 'package:flutter/material.dart';

class LoadingOverlay extends StatelessWidget {
  final bool isLoading;
  final String? message;
  final Widget child;
  final bool dismissible;

  const LoadingOverlay({
    super.key,
    required this.isLoading,
    required this.child,
    this.message,
    this.dismissible = false,
  });

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;

    // breakpoint sederhana
    final bool isDesktop = w >= 1000;
    final bool isTablet = w >= 600 && w < 1000;

    final double spinnerSize = isDesktop ? 56 : (isTablet ? 48 : 42);
    final double fontSize = isDesktop ? 16 : (isTablet ? 15 : 14);
    final double cardPadding = isDesktop ? 22 : (isTablet ? 20 : 18);
    final double cardRadius = isDesktop ? 18 : 16;

    return Stack(
      children: [
        child,

        // overlay
        IgnorePointer(
          ignoring: !isLoading,
          child: AnimatedOpacity(
            opacity: isLoading ? 1 : 0,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            child: Stack(
              children: [
                // barrier
                GestureDetector(
                  onTap: dismissible ? () {} : null,
                  child: Container(color: Colors.black.withOpacity(0.35)),
                ),

                // center card
                Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: isDesktop ? 420 : (isTablet ? 380 : 320),
                    ),
                    child: Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(cardRadius),
                      elevation: 16,
                      child: Padding(
                        padding: EdgeInsets.all(cardPadding),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: spinnerSize,
                              height: spinnerSize,
                              child: const CircularProgressIndicator(
                                strokeWidth: 4,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Text(
                                message ?? 'Memuat...',
                                style: TextStyle(
                                  fontSize: fontSize,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
