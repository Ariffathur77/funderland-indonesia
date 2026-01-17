import 'package:flutter/material.dart';

/// =============================================================
/// 1️⃣ ENUM DEVICE SIZE
/// =============================================================
enum DeviceSize { mobileSmall, mobile, tablet, desktop }

/// =============================================================
/// 2️⃣ BREAKPOINT HELPER
/// =============================================================
class ResponsiveHelper {
  static DeviceSize deviceSize(BuildContext context) {
    final double w = MediaQuery.of(context).size.width;

    if (w < 360) {
      return DeviceSize.mobileSmall;
    } else if (w < 600) {
      return DeviceSize.mobile;
    } else if (w < 1024) {
      return DeviceSize.tablet;
    } else {
      return DeviceSize.desktop;
    }
  }

  static bool isMobileSmall(BuildContext context) =>
      deviceSize(context) == DeviceSize.mobileSmall;

  static bool isMobile(BuildContext context) =>
      deviceSize(context) == DeviceSize.mobile;

  static bool isTablet(BuildContext context) =>
      deviceSize(context) == DeviceSize.tablet;

  static bool isDesktop(BuildContext context) =>
      deviceSize(context) == DeviceSize.desktop;
}

/// =============================================================
/// 3️⃣ DESIGN TOKENS (UKURAN GLOBAL APP)
/// =============================================================
class AppSizes {
  final DeviceSize device;

  AppSizes._(this.device);

  /// Ambil ukuran sesuai device aktif
  static AppSizes of(BuildContext context) {
    return AppSizes._(ResponsiveHelper.deviceSize(context));
  }

  // -------------------------------------------------------------
  // 🔤 FONT SIZES
  // -------------------------------------------------------------
  double get h1 {
    switch (device) {
      case DeviceSize.mobileSmall:
        return 28;
      case DeviceSize.mobile:
        return 32;
      case DeviceSize.tablet:
        return 40;
      case DeviceSize.desktop:
        return 48;
    }
  }

  double get h2 {
    switch (device) {
      case DeviceSize.mobileSmall:
        return 22;
      case DeviceSize.mobile:
        return 26;
      case DeviceSize.tablet:
        return 32;
      case DeviceSize.desktop:
        return 36;
    }
  }

  double get h3 {
    switch (device) {
      case DeviceSize.mobileSmall:
        return 18;
      case DeviceSize.mobile:
        return 20;
      case DeviceSize.tablet:
        return 24;
      case DeviceSize.desktop:
        return 28;
    }
  }

  double get body {
    switch (device) {
      case DeviceSize.mobileSmall:
        return 13;
      case DeviceSize.mobile:
        return 14;
      case DeviceSize.tablet:
        return 15;
      case DeviceSize.desktop:
        return 16;
    }
  }

  double get caption {
    switch (device) {
      case DeviceSize.mobileSmall:
        return 11;
      case DeviceSize.mobile:
        return 12;
      case DeviceSize.tablet:
        return 13;
      case DeviceSize.desktop:
        return 14;
    }
  }

  // -------------------------------------------------------------
  // 📐 PADDING & SPACING
  // -------------------------------------------------------------
  double get hPadding {
    switch (device) {
      case DeviceSize.mobileSmall:
        return 16;
      case DeviceSize.mobile:
        return 24;
      case DeviceSize.tablet:
        return 40;
      case DeviceSize.desktop:
        return 80;
    }
  }

  double get vPadding {
    switch (device) {
      case DeviceSize.mobileSmall:
        return 40;
      case DeviceSize.mobile:
        return 60;
      case DeviceSize.tablet:
        return 80;
      case DeviceSize.desktop:
        return 100;
    }
  }

  double get gapSm => 8;
  double get gapMd => 16;
  double get gapLg => 32;
  double get gapXl => 48;

  // -------------------------------------------------------------
  // 🧱 CARD / CONTAINER
  // -------------------------------------------------------------
  double? get cardWidth {
    switch (device) {
      case DeviceSize.mobileSmall:
      case DeviceSize.mobile:
        return null; // full width
      case DeviceSize.tablet:
        return 320;
      case DeviceSize.desktop:
        return 360;
    }
  }

  double get cardPadding {
    switch (device) {
      case DeviceSize.mobileSmall:
        return 12;
      case DeviceSize.mobile:
        return 16;
      case DeviceSize.tablet:
        return 20;
      case DeviceSize.desktop:
        return 24;
    }
  }

  double get cardMinHeight {
    switch (device) {
      case DeviceSize.mobileSmall:
        return 220;
      case DeviceSize.mobile:
        return 260;
      case DeviceSize.tablet:
        return 300;
      case DeviceSize.desktop:
        return 320;
    }
  }

  // -------------------------------------------------------------
  // 🖼 IMAGE HEIGHTS
  // -------------------------------------------------------------
  double get heroImageHeight {
    switch (device) {
      case DeviceSize.mobileSmall:
        return 260;
      case DeviceSize.mobile:
        return 320;
      case DeviceSize.tablet:
        return 420;
      case DeviceSize.desktop:
        return 520;
    }
  }

  double get sectionImageHeight {
    switch (device) {
      case DeviceSize.mobileSmall:
        return 220;
      case DeviceSize.mobile:
        return 260;
      case DeviceSize.tablet:
        return 320;
      case DeviceSize.desktop:
        return 400;
    }
  }

  double get mapHeight {
    switch (device) {
      case DeviceSize.mobileSmall:
        return 240;
      case DeviceSize.mobile:
        return 300;
      case DeviceSize.tablet:
        return 360;
      case DeviceSize.desktop:
        return 400;
    }
  }

  // -------------------------------------------------------------
  // 🔘 BUTTON
  // -------------------------------------------------------------
  EdgeInsets get buttonPadding {
    switch (device) {
      case DeviceSize.mobileSmall:
        return const EdgeInsets.symmetric(horizontal: 20, vertical: 12);
      case DeviceSize.mobile:
        return const EdgeInsets.symmetric(horizontal: 28, vertical: 14);
      case DeviceSize.tablet:
        return const EdgeInsets.symmetric(horizontal: 36, vertical: 16);
      case DeviceSize.desktop:
        return const EdgeInsets.symmetric(horizontal: 40, vertical: 18);
    }
  }

  double get buttonFontSize {
    switch (device) {
      case DeviceSize.mobileSmall:
        return 14;
      case DeviceSize.mobile:
        return 16;
      case DeviceSize.tablet:
        return 17;
      case DeviceSize.desktop:
        return 18;
    }
  }

  double get radius {
    switch (device) {
      case DeviceSize.mobileSmall:
        return 10;
      case DeviceSize.mobile:
        return 12;
      case DeviceSize.tablet:
        return 14;
      case DeviceSize.desktop:
        return 16;
    }
  }

  // -------------------------------------------------------------
  // 📊 GRID
  // -------------------------------------------------------------
  int get gridColumn {
    switch (device) {
      case DeviceSize.mobileSmall:
        return 1;
      case DeviceSize.mobile:
        return 2;
      case DeviceSize.tablet:
        return 3;
      case DeviceSize.desktop:
        return 4;
    }
  }
}
