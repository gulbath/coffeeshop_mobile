class AppSpacing {
  const AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double gutter = 12;
  static const double md = 16;
  static const double screenMargin = 16;
  static const double lg = 20;
  static const double xl = 24;
}

class AppRadius {
  const AppRadius._();

  static const double sm = 4;
  static const double base = 8;
  static const double input = 12;
  static const double button = 14;
  static const double card = 16;
  static const double xl = 24;
  static const double full = 9999;
}

class AppBreakpoints {
  const AppBreakpoints._();

  static const double mobileMax = 640;
  static const double tabletMax = 1024;

  static bool isMobile(double width) => width < mobileMax;
  static bool isTablet(double width) => width >= mobileMax && width <= tabletMax;
  static bool isDesktop(double width) => width > tabletMax;
}
