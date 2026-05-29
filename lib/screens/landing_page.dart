// landing_page.dart
import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform, debugPrint;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/assets/gambar.dart';
import 'package:funderland_indonesia/bloc/auth/auth_event.dart';
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_event.dart';
import 'package:funderland_indonesia/repositories/event_management_repository.dart';
import 'package:funderland_indonesia/screens/auth/login.dart';
import 'package:funderland_indonesia/screens/customer_auth/customer_login.dart';
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_bloc.dart';
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_state.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
import 'package:funderland_indonesia/models/event_management.dart';
import 'package:funderland_indonesia/screens/home/home_page.dart';
import 'package:funderland_indonesia/screens/customer_dashboard.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shimmer/shimmer.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

// ✅ RESPONSIVE
import 'package:funderland_indonesia/widgets/app_responsive.dart';

// ✅ SHIMMER WIDGETS
import 'package:funderland_indonesia/widgets/shimmer_widgets.dart';

import 'map_iframe_stub.dart' if (dart.library.html) 'map_iframe_web.dart';

/// ============================================================
/// IMAGE WIDGET: shimmer + fixed size + fade-in
/// ============================================================
class NetImageShimmer extends StatelessWidget {
  final String imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final Widget? errorWidget;
  final Color? backgroundColor;
  final VoidCallback? onLoaded;

  const NetImageShimmer({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.errorWidget,
    this.backgroundColor,
    this.onLoaded,
  });

  Widget _shimmerBox() {
    return Shimmer.fromColors(
      baseColor: ShimmerWidgets.baseColor,
      highlightColor: ShimmerWidgets.highlightColor,
      period: ShimmerWidgets.shimmerPeriod,
      child: Container(
        width: width,
        height: height,
        color: backgroundColor ?? Colors.white,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final img = CachedNetworkImage(
      imageUrl: imageUrl,
      width: width,
      height: height,
      fit: fit,
      fadeInDuration: const Duration(milliseconds: 220),
      fadeOutDuration: const Duration(milliseconds: 120),
      placeholderFadeInDuration: const Duration(milliseconds: 80),
      placeholder: (context, url) => _shimmerBox(),
      errorWidget: (context, url, error) =>
          errorWidget ??
          Container(
            width: width,
            height: height,
            color: Colors.grey.shade200,
            alignment: Alignment.center,
            child: const Icon(Icons.broken_image_outlined),
          ),
    );

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: img);
    }
    return img;
  }
}

/// ============================================================
/// LANDING PAGE
/// ============================================================
class LandingPage extends StatefulWidget {
  final int? pendingEventId;
  const LandingPage({super.key, this.pendingEventId});

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage> {
  final GlobalKey homeKey = GlobalKey();
  final GlobalKey eventAktifKey = GlobalKey();
  final GlobalKey siapaKamiKey = GlobalKey();
  final GlobalKey pelayananKey = GlobalKey();
  final GlobalKey portfolioKey = GlobalKey();
  final GlobalKey persebaranKey = GlobalKey();
  final GlobalKey kontakKey = GlobalKey();

  bool _isStaffLoggedIn(AuthState s) {
    return s is AuthAuthenticated ||
        s is AuthPasswordChangeSuccess ||
        s is AuthPasswordChangeFailure;
  }

  @override
  void initState() {
    super.initState();

    if (widget.pendingEventId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => CustomerLoginPage(
              redirectEventId: widget.pendingEventId, // ✅ bukan pendingEventId:
            ),
          ),
        );
      });
    }

    Future.delayed(const Duration(milliseconds: 500), () {
      if (!mounted) return;

      final authState = context.read<AuthBloc>().state;
      if (_isStaffLoggedIn(authState)) {
        Navigator.of(
          context,
        ).pushReplacement(MaterialPageRoute(builder: (_) => const HomePage()));
        return;
      }

      final a = context.read<AuthBloc>();
      if (a.state is AuthInitial) a.add(AuthAppStarted());

      final c = context.read<CustomerAuthBloc>();
      if (c.state is CustomerAuthInitial) c.add(CustomerAuthAppStarted());
    });
  }

  void scrollToSection(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 800),
        curve: Curves.easeInOut,
        alignment: 0.0,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final bool useDrawer = !ResponsiveHelper.isDesktop(context);

    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(60.0),
        child: CustomAppBar(
          onHomeTap: () => scrollToSection(homeKey),
          onEventAktifTap: () => scrollToSection(eventAktifKey),
          onAboutTap: () => scrollToSection(siapaKamiKey),
          onServicesTap: () => scrollToSection(pelayananKey),
          onPortofolio: () => scrollToSection(portfolioKey),
          onPersebaran: () => scrollToSection(persebaranKey),
          onContactTap: () => scrollToSection(kontakKey),
        ),
      ),
      drawer: useDrawer
          ? DrawerMenu(
              onHomeTap: () => scrollToSection(homeKey),
              onEventAktifTap: () => scrollToSection(eventAktifKey),
              onAboutTap: () => scrollToSection(siapaKamiKey),
              onServicesTap: () => scrollToSection(pelayananKey),
              onPortofolio: () => scrollToSection(portfolioKey),
              onPersebaran: () => scrollToSection(persebaranKey),
              onContactTap: () => scrollToSection(kontakKey),
            )
          : null,
      body: SingleChildScrollView(
        child: Column(
          children: [
            Home(key: homeKey),
            SizedBox(height: sizes.gapXl),
            EventAktifSection(key: eventAktifKey),
            SizedBox(height: sizes.gapXl),
            SiapaKami(key: siapaKamiKey),
            SizedBox(height: sizes.gapXl),
            Pelayanan(key: pelayananKey),
            SizedBox(height: sizes.gapXl),
            PortfolioSectionDinoLand(key: portfolioKey),
            const PortfolioSectionHelloFarm(),
            const PortfolioSectionSnowLand(),
            const PortfolioSectionTropicalZoo(),
            const PortfolioSectionJungleZoo(),
            const PortfolioSectionTropicalLand(),
            const PortfolioSectionDinoFriends(),
            SizedBox(height: sizes.gapXl),
            PersebaranSection(key: persebaranKey),
            SizedBox(height: sizes.gapXl),
            ContactSection(key: kontakKey),
            const FinalFooterSection(),
          ],
        ),
      ),
    );
  }
}

/// ============================================================
/// APP BAR
/// ============================================================
class CustomAppBar extends StatelessWidget {
  final VoidCallback onHomeTap;
  final VoidCallback onEventAktifTap;
  final VoidCallback onAboutTap;
  final VoidCallback onServicesTap;
  final VoidCallback onPortofolio;
  final VoidCallback onPersebaran;
  final VoidCallback onContactTap;

  const CustomAppBar({
    super.key,
    required this.onHomeTap,
    required this.onEventAktifTap,
    required this.onAboutTap,
    required this.onServicesTap,
    required this.onPortofolio,
    required this.onPersebaran,
    required this.onContactTap,
  });

  bool _isStaffLoggedIn(AuthState s) {
    return s is AuthAuthenticated ||
        s is AuthPasswordChangeSuccess ||
        s is AuthPasswordChangeFailure;
  }

  bool _isCustomerLoggedIn(CustomerAuthState s) {
    return s is CustomerAuthAuthenticated || s is CustomerAuthWarm;
  }

  bool _isStaffDecisionState(AuthState s) {
    return s is AuthAuthenticated ||
        s is AuthUnauthenticated ||
        s is AuthFailure ||
        s is AuthPasswordChangeSuccess ||
        s is AuthPasswordChangeFailure;
  }

  bool _isCustomerDecisionState(CustomerAuthState s) {
    return s is CustomerAuthAuthenticated ||
        s is CustomerAuthUnauthenticated ||
        s is CustomerAuthFailure ||
        s is CustomerAuthWarm;
  }

  Future<AuthState> _waitForStaffAuthDecision(BuildContext context) async {
    final bloc = context.read<AuthBloc>();
    final current = bloc.state;
    if (current is AuthInitial) {
      bloc.add(AuthAppStarted());
    }
    if (_isStaffDecisionState(bloc.state)) return bloc.state;
    try {
      return await bloc.stream
          .firstWhere(_isStaffDecisionState)
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      return bloc.state;
    }
  }

  Future<CustomerAuthState> _waitForCustomerAuthDecision(
    BuildContext context,
  ) async {
    final bloc = context.read<CustomerAuthBloc>();
    final current = bloc.state;
    if (_isCustomerDecisionState(current)) return current;
    try {
      return await bloc.stream
          .firstWhere(_isCustomerDecisionState)
          .timeout(const Duration(seconds: 6));
    } catch (_) {
      return bloc.state;
    }
  }

  Future<void> _goJualTiket(BuildContext context) async {
    context.read<AuthBloc>().add(AuthRestoreRequested());
    final state = await _waitForStaffAuthDecision(context);
    final bool isLoggedIn = _isStaffLoggedIn(state);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => isLoggedIn ? const HomePage() : const LoginPage(),
      ),
    );
  }

  Future<void> _goBeliTiket(BuildContext context) async {
    context.read<CustomerAuthBloc>().add(CustomerAuthAppStarted());
    final state = await _waitForCustomerAuthDecision(context);
    final bool isLoggedIn = _isCustomerLoggedIn(state);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            isLoggedIn ? const CustomerDashboard() : const CustomerLoginPage(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final bool desktop = ResponsiveHelper.isDesktop(context);

    return AppBar(
      backgroundColor: Colors.white,
      elevation: 1,
      automaticallyImplyLeading: !desktop,
      iconTheme: const IconThemeData(color: Colors.black),
      titleSpacing: 0,
      title: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: desktop ? sizes.hPadding : 16,
          vertical: 8,
        ),
        child: SizedBox(
          height: 30,
          width: 140,
          child: NetImageShimmer(
            imageUrl: Gambar.logo,
            height: 30,
            width: 140,
            fit: BoxFit.contain,
          ),
        ),
      ),
      centerTitle: !desktop,
      actions: desktop
          ? [
              Padding(
                padding: EdgeInsets.only(right: sizes.hPadding * 0.3),
                child: Row(
                  children: [
                    _navButton('Home', onPressed: onHomeTap),
                    _navButton(
                      'Event Aktif',
                      onPressed: onEventAktifTap,
                      isHighlight: true,
                    ),
                    _navButton('About', onPressed: onAboutTap),
                    _navButton('Services', onPressed: onServicesTap),
                    _navButton('Portofolio', onPressed: onPortofolio),
                    _navButton('Persebaran', onPressed: onPersebaran),
                    _navButton('Contact', onPressed: onContactTap),
                    _navButton(
                      'Jual Tiket',
                      onPressed: () => _goJualTiket(context),
                    ),
                    _navButton(
                      'Beli Tiket',
                      onPressed: () => _goBeliTiket(context),
                    ),
                  ],
                ),
              ),
            ]
          : [],
    );
  }

  Widget _navButton(
    String text, {
    required VoidCallback onPressed,
    bool isHighlight = false,
  }) {
    return TextButton(
      onPressed: onPressed,
      style: isHighlight
          ? TextButton.styleFrom(foregroundColor: const Color(0xFFED51C2))
          : null,
      child: Text(
        text,
        style: TextStyle(
          color: isHighlight ? const Color(0xFFED51C2) : Colors.black,
          fontSize: 16,
          fontWeight: isHighlight ? FontWeight.w700 : FontWeight.w400,
        ),
      ),
    );
  }
}

/// ============================================================
/// DRAWER
/// ============================================================
class DrawerMenu extends StatelessWidget {
  final VoidCallback onHomeTap;
  final VoidCallback onEventAktifTap;
  final VoidCallback onAboutTap;
  final VoidCallback onServicesTap;
  final VoidCallback onPortofolio;
  final VoidCallback onPersebaran;
  final VoidCallback onContactTap;

  const DrawerMenu({
    super.key,
    required this.onHomeTap,
    required this.onEventAktifTap,
    required this.onAboutTap,
    required this.onServicesTap,
    required this.onPortofolio,
    required this.onPersebaran,
    required this.onContactTap,
  });

  bool _isStaffLoggedIn(AuthState s) {
    return s is AuthAuthenticated ||
        s is AuthPasswordChangeSuccess ||
        s is AuthPasswordChangeFailure;
  }

  bool _isCustomerLoggedIn(CustomerAuthState s) {
    return s is CustomerAuthAuthenticated || s is CustomerAuthWarm;
  }

  bool _isStaffDecisionState(AuthState s) {
    return s is AuthAuthenticated ||
        s is AuthUnauthenticated ||
        s is AuthFailure ||
        s is AuthPasswordChangeSuccess ||
        s is AuthPasswordChangeFailure;
  }

  bool _isCustomerDecisionState(CustomerAuthState s) {
    return s is CustomerAuthAuthenticated ||
        s is CustomerAuthUnauthenticated ||
        s is CustomerAuthFailure ||
        s is CustomerAuthWarm;
  }

  bool _isSuperAdmin(AuthState s) {
    if (s is AuthAuthenticated) {
      return s.user.role.name.toLowerCase() == 'superadmin' ||
          s.user.hasPermission('superadmin');
    }
    if (s is AuthPasswordChangeSuccess && s.user != null) {
      return s.user!.role.name.toLowerCase() == 'superadmin' ||
          s.user!.hasPermission('superadmin');
    }
    if (s is AuthPasswordChangeFailure && s.user != null) {
      return s.user!.role.name.toLowerCase() == 'superadmin' ||
          s.user!.hasPermission('superadmin');
    }
    return false;
  }

  Future<AuthState> _waitForStaffAuthDecision(BuildContext context) async {
    final bloc = context.read<AuthBloc>();
    final current = bloc.state;
    if (current is AuthInitial) {
      bloc.add(AuthAppStarted());
    }
    if (_isStaffDecisionState(bloc.state)) return bloc.state;
    try {
      return await bloc.stream
          .firstWhere(_isStaffDecisionState)
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      return bloc.state;
    }
  }

  Future<CustomerAuthState> _waitForCustomerAuthDecision(
    BuildContext context,
  ) async {
    final bloc = context.read<CustomerAuthBloc>();
    final current = bloc.state;
    if (_isCustomerDecisionState(current)) return current;
    try {
      return await bloc.stream
          .firstWhere(_isCustomerDecisionState)
          .timeout(const Duration(seconds: 2));
    } catch (_) {
      return bloc.state;
    }
  }

  Future<void> _goJualTiket(BuildContext context) async {
    Navigator.of(context).pop();
    context.read<AuthBloc>().add(AuthRestoreRequested());
    final state = await _waitForStaffAuthDecision(context);
    final bool isLoggedIn = _isStaffLoggedIn(state);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => isLoggedIn ? const HomePage() : const LoginPage(),
      ),
    );
  }

  Future<void> _goBeliTiket(BuildContext context) async {
    Navigator.of(context).pop();
    final state = await _waitForCustomerAuthDecision(context);
    final bool isLoggedIn = _isCustomerLoggedIn(state);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            isLoggedIn ? const CustomerDashboard() : const CustomerLoginPage(),
      ),
    );
  }

  Future<void> _goToDashboard(BuildContext context) async {
    Navigator.of(context).pop();
    final state = await _waitForStaffAuthDecision(context);
    if (!_isStaffLoggedIn(state)) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
      );
      return;
    }
    if (_isSuperAdmin(state)) {
      Navigator.pushNamed(context, '/superadmin');
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const HomePage()),
      );
    }
  }

  Future<void> _logoutStaff(BuildContext context) async {
    Navigator.of(context).pop();
    context.read<AuthBloc>().add(LogoutRequested());
  }

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: const BoxDecoration(color: Colors.white),
            child: NetImageShimmer(
              imageUrl: Gambar.logo,
              height: 40,
              fit: BoxFit.contain,
            ),
          ),
          _buildNavItem(context, 'Home', onHomeTap),
          ListTile(
            leading: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: const Color(0xFFED51C2).withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.local_activity_rounded,
                size: 18,
                color: Color(0xFFED51C2),
              ),
            ),
            title: const Text(
              'Event Aktif',
              style: TextStyle(
                color: Color(0xFFED51C2),
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
            onTap: () {
              onEventAktifTap();
              Navigator.pop(context);
            },
          ),
          _buildNavItem(context, 'About', onAboutTap),
          _buildNavItem(context, 'Services', onServicesTap),
          _buildNavItem(context, 'Portofolio', onPortofolio),
          _buildNavItem(context, 'Persebaran', onPersebaran),
          _buildNavItem(context, 'Contact', onContactTap),
          BlocBuilder<AuthBloc, AuthState>(
            builder: (context, authState) {
              if (_isStaffLoggedIn(authState)) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListTile(
                      leading: const Icon(Icons.dashboard, color: Colors.blue),
                      title: const Text('Dashboard'),
                      onTap: () => _goToDashboard(context),
                    ),
                    if (_isSuperAdmin(authState)) ...[
                      const Divider(),
                      const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Text(
                          'SuperAdmin Menu',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.blue,
                          ),
                        ),
                      ),
                      _buildAdminNavItem(
                        context,
                        'Manajemen User',
                        Icons.people,
                        '/superadmin/users',
                      ),
                      _buildAdminNavItem(
                        context,
                        'Manajemen Role',
                        Icons.security,
                        '/superadmin/roles',
                      ),
                      _buildAdminNavItem(
                        context,
                        'Pengaturan',
                        Icons.settings,
                        '/superadmin/settings',
                      ),
                    ],
                    const Divider(),
                    ListTile(
                      leading: Icon(Icons.logout, color: Colors.red.shade700),
                      title: Text(
                        'Keluar (${authState is AuthAuthenticated ? authState.user.name : 'User'})',
                        style: TextStyle(color: Colors.red.shade700),
                      ),
                      onTap: () => _logoutStaff(context),
                    ),
                  ],
                );
              }
              return Column(
                children: [
                  const Divider(),
                  ListTile(
                    title: const Text('Jual Tiket'),
                    onTap: () {
                      Navigator.of(context).pop();
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const LoginPage()),
                      );
                    },
                  ),
                ],
              );
            },
          ),
          const Divider(),
          ListTile(
            title: const Text('Beli Tiket'),
            onTap: () => _goBeliTiket(context),
          ),
          BlocBuilder<AuthBloc, AuthState>(
            builder: (context, authState) {
              if (_isStaffLoggedIn(authState)) {
                return ListTile(
                  leading: const Icon(
                    Icons.point_of_sale,
                    color: Colors.purple,
                  ),
                  title: const Text('Jual Tiket'),
                  onTap: () => _goJualTiket(context),
                );
              }
              return const SizedBox.shrink();
            },
          ),
          SizedBox(height: sizes.gapLg),
        ],
      ),
    );
  }

  Widget _buildNavItem(BuildContext context, String title, VoidCallback onTap) {
    return ListTile(
      title: Text(title, style: const TextStyle(color: Colors.black87)),
      onTap: () {
        onTap();
        Navigator.pop(context);
      },
    );
  }

  Widget _buildAdminNavItem(
    BuildContext context,
    String title,
    IconData icon,
    String routeName,
  ) {
    return ListTile(
      leading: Icon(icon, color: Colors.blue.shade700),
      title: Text(title, style: const TextStyle(color: Colors.black87)),
      trailing: const Icon(
        Icons.arrow_forward_ios,
        size: 16,
        color: Colors.grey,
      ),
      onTap: () {
        Navigator.of(context).pop();
        Navigator.pushNamed(context, routeName);
      },
    );
  }
}

/// ============================================================
/// HERO SECTION
/// ============================================================
class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with SingleTickerProviderStateMixin {
  bool _imageLoaded = false;
  late AnimationController _animationController;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.5), end: Offset.zero).animate(
          CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
        );
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted && !_imageLoaded) _setImageLoaded();
    });
  }

  void _setImageLoaded() {
    setState(() => _imageLoaded = true);
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final double h = MediaQuery.of(context).size.height;
    return SizedBox(
      width: double.infinity,
      height: h,
      child: Stack(
        fit: StackFit.expand,
        children: [
          NetImageShimmer(
            imageUrl: Gambar.bg,
            height: h,
            width: double.infinity,
            fit: BoxFit.cover,
            onLoaded: () {
              if (mounted && !_imageLoaded) _setImageLoaded();
            },
          ),
          SlideTransition(
            position: _slideAnimation,
            child: FadeTransition(
              opacity: _animationController,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: sizes.hPadding,
                  vertical: sizes.vPadding * 0.4,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Selamat Datang di',
                      style: TextStyle(
                        fontSize: sizes.h2,
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: sizes.gapSm),
                    SizedBox(
                      width: double.infinity,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'FUNDERLAND\nINDONESIA',
                          textAlign: TextAlign.left,
                          style: GoogleFonts.openSans(
                            fontSize: sizes.h1 + 24,
                            color: const Color(0xFF3B0A4C),
                            fontWeight: FontWeight.w800,
                            height: 1.0,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: sizes.gapSm),
                    Text(
                      'Menghadirkan Hiburan Spektakuler untuk Semua',
                      style: TextStyle(
                        fontSize: sizes.body,
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// ============================================================
/// BLOB CLIPPER
/// ============================================================
class BlobClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    path.moveTo(size.width * 0.4, 0);
    path.quadraticBezierTo(
      size.width * 0.1,
      size.height * 0.1,
      size.width * 0.1,
      size.height * 0.4,
    );
    path.quadraticBezierTo(
      size.width * 0.05,
      size.height * 0.8,
      size.width * 0.3,
      size.height * 0.95,
    );
    path.quadraticBezierTo(
      size.width * 0.6,
      size.height * 1.1,
      size.width * 0.8,
      size.height * 0.9,
    );
    path.quadraticBezierTo(
      size.width,
      size.height * 0.7,
      size.width * 0.9,
      size.height * 0.4,
    );
    path.quadraticBezierTo(
      size.width * 0.8,
      size.height * 0.1,
      size.width * 0.6,
      0,
    );
    path.close();
    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}

// ============================================================
// EVENT AKTIF SECTION — Elegant Carousel (Responsive Fix)
// ============================================================
class EventAktifSection extends StatefulWidget {
  const EventAktifSection({super.key});

  @override
  State<EventAktifSection> createState() => _EventAktifSectionState();
}

class _EventAktifSectionState extends State<EventAktifSection> {
  List<EventManagement> _events = [];
  bool _isLoading = true;

  // Satu controller yang di-manage dengan benar
  PageController? _activeController;
  double _lastViewportFraction = 0;

  int _currentPage = 0;
  Timer? _autoTimer;
  static const int _kInfiniteOffset = 10000;

  /// Hitung viewportFraction berdasarkan lebar layar
  double _calcViewportFraction(double width) {
    if (width >= 1024) return 0.27; // desktop: 3-4 kartu
    if (width >= 600) return 0.50; // tablet: 2 kartu
    return 0.85; // mobile: 1 kartu penuh
  }

  /// Buat atau rebuild controller jika viewportFraction berubah
  PageController _getController(double width) {
    final vf = _calcViewportFraction(width);
    if (_activeController == null || _lastViewportFraction != vf) {
      _activeController?.dispose();
      _activeController = PageController(
        viewportFraction: vf,
        initialPage: _currentPage,
      );
      _lastViewportFraction = vf;
    }
    return _activeController!;
  }

  @override
  void initState() {
    super.initState();
    _currentPage = _kInfiniteOffset;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadEvents();
    });
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _activeController?.dispose();
    super.dispose();
  }

  Future<void> _loadEvents() async {
    final repo = context.read<EventManagementRepository>();

    try {
      final result = await repo.getEvents(page: 1, perPage: 50, noAuth: true);

      if (!mounted) return;

      final rawList = result['events'];
      if (rawList == null) {
        setState(() => _isLoading = false);
        return;
      }

      final now = DateTime.now();
      final events = (rawList as List<EventManagement>).where((e) {
        final start = DateTime(
          e.startDate.year,
          e.startDate.month,
          e.startDate.day,
        );
        final end = DateTime(
          e.endDate.year,
          e.endDate.month,
          e.endDate.day,
          23,
          59,
          59,
        );
        return !now.isBefore(start) && now.isBefore(end);
      }).toList();

      setState(() {
        _events = events;
        _isLoading = false;
      });

      if (events.length > 1) _startAutoPlay();
    } catch (e, st) {
      debugPrint('[EventAktif] Error: $e');
      debugPrint('[EventAktif] StackTrace: $st');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _startAutoPlay() {
    _autoTimer?.cancel();
    _autoTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || _events.isEmpty) return;
      // Pakai _activeController yang selalu up-to-date
      _activeController?.nextPage(
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  void _pauseAndResume() {
    _autoTimer?.cancel();
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted && _events.length > 1) _startAutoPlay();
    });
  }

  void _onEventTap(EventManagement event) {
    final customerState = context.read<CustomerAuthBloc>().state;
    final bool isLoggedIn =
        customerState is CustomerAuthAuthenticated ||
        customerState is CustomerAuthWarm;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => isLoggedIn
            ? CustomerDashboard(initialTab: 0, initialEvent: event)
            : CustomerLoginPage(redirectEvent: event),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);

    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: EdgeInsets.symmetric(vertical: sizes.vPadding * 0.8),
      child: Column(
        children: [
          // ── Header
          Padding(
            padding: EdgeInsets.symmetric(horizontal: sizes.hPadding),
            child: Column(
              children: [
                RichText(
                  textAlign: TextAlign.center,
                  text: TextSpan(
                    style: GoogleFonts.openSans(
                      fontSize: sizes.h1,
                      fontWeight: FontWeight.w800,
                    ),
                    children: const [
                      TextSpan(
                        text: 'Event ',
                        style: TextStyle(color: Color(0xFF000887)),
                      ),
                      TextSpan(
                        text: 'Aktif',
                        style: TextStyle(color: Color(0xFFED51C2)),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: sizes.gapSm),
                Text(
                  'Berikut adalah event yang sedang berlangsung hari ini',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.openSans(
                    fontSize: sizes.body,
                    color: Colors.black.withOpacity(0.55),
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: sizes.gapXl),

          // ── Carousel / Loading / Empty
          if (_isLoading)
            _buildShimmer()
          else if (_events.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Tidak ada event aktif saat ini',
                style: GoogleFonts.openSans(
                  fontSize: sizes.body,
                  color: Colors.black38,
                ),
              ),
            )
          else ...[
            LayoutBuilder(
              builder: (ctx, constraints) {
                final w = constraints.maxWidth;
                final isMobile = w < 600;
                final cardH = isMobile ? 320.0 : 280.0;
                final hMargin = isMobile ? 8.0 : 18.0;

                // Dapatkan controller yang sesuai dengan lebar saat ini
                final controller = _getController(w);

                return SizedBox(
                  height: cardH,
                  child: PageView.builder(
                    controller: controller,
                    itemCount: null, // infinite scroll
                    onPageChanged: (i) => setState(() => _currentPage = i),
                    itemBuilder: (ctx, i) {
                      final event = _events[i % _events.length];
                      final isActive = i == _currentPage;
                      return GestureDetector(
                        onTapDown: (_) => _pauseAndResume(),
                        onTap: () => _onEventTap(event),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 400),
                          curve: Curves.easeOutCubic,
                          margin: EdgeInsets.symmetric(
                            horizontal: hMargin,
                            vertical: isActive ? 0 : 16,
                          ),
                          child: _EventCarouselCard(
                            event: event,
                            isActive: isActive,
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),

            SizedBox(height: sizes.gapMd),

            // ── Dot indicators
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_events.length, (i) {
                final active = i == (_currentPage % _events.length);
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOutCubic,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: active ? 24 : 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: active
                        ? const Color(0xFF000887)
                        : const Color(0xFF000887).withOpacity(0.18),
                    borderRadius: BorderRadius.circular(4),
                  ),
                );
              }),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildShimmer() {
    return LayoutBuilder(
      builder: (ctx, constraints) {
        final w = constraints.maxWidth;
        final isMobile = w < 600;
        return SizedBox(
          height: isMobile ? 320 : 200,
          child: PageView.builder(
            itemCount: 3,
            controller: PageController(
              viewportFraction: _calcViewportFraction(w),
            ),
            itemBuilder: (_, i) => Container(
              margin: EdgeInsets.symmetric(
                horizontal: isMobile ? 8 : 10,
                vertical: 24,
              ),
              child: Shimmer.fromColors(
                baseColor: ShimmerWidgets.baseColor,
                highlightColor: ShimmerWidgets.highlightColor,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ============================================================
// CAROUSEL CARD — Satu card event
// ============================================================
class _EventCarouselCard extends StatelessWidget {
  final EventManagement event;
  final bool isActive;

  const _EventCarouselCard({required this.event, required this.isActive});

  String _formatPrice(int price) {
    return 'Rp ${price.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';
  }

  // ✅ Sama persis dengan _EventSaleCard di penjualan_tiket_content.dart
  bool _isPremiumDay(DateTime date) {
    return date.weekday == DateTime.saturday || date.weekday == DateTime.sunday;
    // Catatan: holiday check via API tidak dilakukan di landing page
    // karena ini halaman publik tanpa auth. Weekend sudah cukup.
  }

  bool _promoActive(EventManagement e, DateTime date) {
    if (!e.promoEnabled) return false;
    if (e.promoStartDate == null || e.promoEndDate == null) return false;
    return !date.isBefore(e.promoStartDate!) && !date.isAfter(e.promoEndDate!);
  }

  /// Sama dengan _regularBasePrice di _EventSaleCard
  int _regularBasePrice(EventManagement e, DateTime date) {
    final isWeekend = _isPremiumDay(date);
    final dayType = isWeekend ? 'weekend' : 'weekday';

    // 1) Cek saleEvents dulu
    if (e.saleEvents.isNotEmpty) {
      for (final se in e.saleEvents) {
        final t = se.ticketType.toUpperCase();
        final d = se.dayType.toLowerCase();
        if (t.contains('REGULAR') && d.contains(dayType) && se.price > 0) {
          return se.price;
        }
      }
    }

    // 2) Fallback ke field lama
    final weekday = e.ticketPrice ?? 0;
    final weekend = e.weekendPrice ?? 0;
    return isWeekend
        ? (weekend > 0 ? weekend : weekday)
        : (weekday > 0 ? weekday : weekend);
  }

  /// Sama dengan _regularEffectivePrice di _EventSaleCard
  int _effectivePrice() {
    final today = DateUtils.dateOnly(DateTime.now());
    final isWeekend = _isPremiumDay(today);

    // 1) Cek priceSchedules aktif dulu
    if (event.priceSchedules != null && event.priceSchedules!.isNotEmpty) {
      final activeSchedule = event.priceSchedules!.firstWhereOrNull(
        (s) =>
            s.isActive &&
            !today.isBefore(s.startDate) &&
            !today.isAfter(s.endDate),
      );
      if (activeSchedule != null) {
        return activeSchedule.weekendPrice ?? 0;
      }
    }

    // 2) Base price dari saleEvents / fallback fields
    final base = _regularBasePrice(event, today);

    // 3) Promo override
    if (_promoActive(event, today)) {
      final pNormal = event.promoPrice ?? 0;
      final pWeekend = event.promoWeekendPrice ?? 0;
      final promoFinal = isWeekend
          ? (pWeekend > 0 ? pWeekend : pNormal)
          : pNormal;
      if (promoFinal > 0) return promoFinal;
    }

    return base;
  }

  @override
  Widget build(BuildContext context) {
    final price = _effectivePrice();
    final bannerUrl = (event.bannerImage ?? '').trim();
    final hasBanner = bannerUrl.isNotEmpty && bannerUrl.startsWith('http');

    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: isActive
            ? [
                BoxShadow(
                  color: const Color(0xFF000887).withOpacity(0.13),
                  blurRadius: 32,
                  offset: const Offset(0, 12),
                  spreadRadius: 2,
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // ── Banner image
            hasBanner
                ? Image.network(
                    bannerUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _placeholder(),
                  )
                : _placeholder(),

            // ── Dark gradient overlay bawah
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                height: 150,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      Colors.black.withOpacity(0.88),
                      Colors.black.withOpacity(0.5),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.5, 1.0],
                  ),
                ),
              ),
            ),

            // ── Badge promo (kiri atas)
            if (event.promoEnabled && _promoActive(event, DateTime.now()))
              Positioned(
                top: 16,
                left: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFED51C2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'PROMO',
                    style: GoogleFonts.openSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ),

            // ── Konten bawah
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Nama event
                    Text(
                      event.name,
                      style: GoogleFonts.openSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        height: 1.2,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),

                    // Lokasi & tanggal
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on,
                          color: Colors.white70,
                          size: 14,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            event.location.name,
                            style: GoogleFonts.openSans(
                              fontSize: 11,
                              color: Colors.white70,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Icon(
                          Icons.calendar_today,
                          color: Colors.white54,
                          size: 12,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${event.startDate.day}/${event.startDate.month}'
                          ' – ${event.endDate.day}/${event.endDate.month}',
                          style: GoogleFonts.openSans(
                            fontSize: 10,
                            color: Colors.white54,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 14),

                    // Harga + CTA button
                    Row(
                      children: [
                        // Harga
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Mulai dari',
                              style: GoogleFonts.openSans(
                                fontSize: 11,
                                color: Colors.white60,
                              ),
                            ),
                            Text(
                              _formatPrice(price),
                              style: GoogleFonts.openSans(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),

                        const Spacer(),

                        // Tombol beli tiket
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: isActive
                                ? const Color(0xFFED51C2)
                                : Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Beli Tiket',
                                style: GoogleFonts.openSans(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.arrow_forward_rounded,
                                color: Colors.white,
                                size: 14,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder() {
    return Container(
      color: const Color(0xFFEEEDFE),
      child: Center(
        child: Icon(
          Icons.festival_rounded,
          size: 64,
          color: const Color(0xFF534AB7).withOpacity(0.3),
        ),
      ),
    );
  }
}

/// ============================================================
/// SIAPA KAMI
/// ============================================================
class SiapaKami extends StatelessWidget {
  const SiapaKami({super.key});

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final bool desktop = ResponsiveHelper.isDesktop(context);

    if (desktop) {
      return Container(
        padding: EdgeInsets.symmetric(
          horizontal: sizes.hPadding,
          vertical: sizes.vPadding * 0.7,
        ),
        color: Colors.white,
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: _buildTextContent(context, CrossAxisAlignment.start),
            ),
            SizedBox(width: sizes.gapXl),
            Expanded(flex: 3, child: _buildImageContent(context)),
          ],
        ),
      );
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: sizes.hPadding,
        vertical: sizes.vPadding * 0.6,
      ),
      color: Colors.white,
      child: Column(
        children: [
          _buildTextContent(context, CrossAxisAlignment.center),
          SizedBox(height: sizes.gapXl),
          _buildImageContent(context),
        ],
      ),
    );
  }

  Widget _buildTextContent(
    BuildContext context,
    CrossAxisAlignment crossAxisAlignment,
  ) {
    final sizes = AppSizes.of(context);

    return Column(
      crossAxisAlignment: crossAxisAlignment,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: crossAxisAlignment == CrossAxisAlignment.start
              ? MainAxisAlignment.start
              : MainAxisAlignment.center,
          children: [
            Text(
              'Siapa ',
              style: GoogleFonts.openSans(
                fontSize: sizes.h2,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF000887),
              ),
            ),
            Text(
              'Kami?',
              style: GoogleFonts.openSans(
                fontSize: sizes.h2,
                fontWeight: FontWeight.bold,
                color: const Color(0xFFED51C2),
              ),
            ),
          ],
        ),
        SizedBox(height: sizes.gapMd),
        Text(
          'Kami adalah perusahaan yang berdedikasi untuk menciptakan pengalaman bermain yang tak terlupakan bagi Anda dan keluarga. Dengan visi untuk menjadi pemimpin dalam industri hiburan dan rekreasi, kami menghadirkan taman bermain inovatif dan kreatif serta menyediakan berbagai showcase patung dan robot hewan untuk memeriahkan setiap event.',
          textAlign: crossAxisAlignment == CrossAxisAlignment.start
              ? TextAlign.start
              : TextAlign.center,
          style: TextStyle(
            fontSize: sizes.body,
            height: 1.6,
            color: Colors.black.withOpacity(0.7),
          ),
        ),
      ],
    );
  }

  Widget _buildImageContent(BuildContext context) {
    final sizes = AppSizes.of(context);

    return ClipPath(
      clipper: BlobClipper(),
      child: NetImageShimmer(
        imageUrl: Gambar.tz8,
        height: sizes.sectionImageHeight,
        fit: BoxFit.cover,
      ),
    );
  }
}

/// ============================================================
/// SERVICE CARD
/// ============================================================
class ServiceCard extends StatelessWidget {
  final String imagePath;
  final String title;
  final String description;

  const ServiceCard({
    super.key,
    required this.imagePath,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);

    final bool isMobile =
        ResponsiveHelper.isMobile(context) ||
        ResponsiveHelper.isMobileSmall(context);

    final double iconSize = isMobile ? 90 : 120;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(sizes.cardPadding),
      constraints: BoxConstraints(
        minHeight: isMobile ? 0 : sizes.cardMinHeight,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          NetImageShimmer(
            imageUrl: imagePath,
            height: iconSize,
            width: iconSize,
            fit: BoxFit.contain,
            borderRadius: BorderRadius.circular(18),
            backgroundColor: Colors.white,
          ),
          SizedBox(height: sizes.gapMd),
          Text(
            title,
            textAlign: TextAlign.center,
            style: GoogleFonts.openSans(
              fontSize: sizes.h3,
              fontWeight: FontWeight.bold,
              color: const Color(0xFFED51C2),
            ),
          ),
          SizedBox(height: sizes.gapSm),
          Text(
            description,
            textAlign: TextAlign.center,
            style: GoogleFonts.openSans(
              fontSize: sizes.body,
              color: Colors.white,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

/// ============================================================
/// PELAYANAN
/// ============================================================
class Pelayanan extends StatelessWidget {
  const Pelayanan({super.key});

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);

    final bool isDesktop = ResponsiveHelper.isDesktop(context);
    final bool isTablet = ResponsiveHelper.isTablet(context);

    final int cols = (isDesktop || isTablet) ? 2 : 1;

    const items = <ServiceCard>[
      ServiceCard(
        imagePath: Gambar.balon,
        title: 'Event Yang Tak Terlupakan',
        description:
            'Kami ciptakan event spektakuler untuk setiap kesempatan, memastikan momen yang tak terlupakan untuk Anda.',
      ),
      ServiceCard(
        imagePath: Gambar.wahana,
        title: 'Taman Bermain Kreatif',
        description:
            'Temukan taman bermain kreatif kami, dilengkapi dengan permainan untuk segala usia dan minat.',
      ),
      ServiceCard(
        imagePath: Gambar.dino,
        title: 'Sensasi Showcase Beragam',
        description:
            'Telusuri showcase yang menakjubkan dengan replika dinosaurus, animatronik, dan interaksi hewan eksotis yang mendidik.',
      ),
      ServiceCard(
        imagePath: Gambar.love,
        title: 'Pelayanan Profesional',
        description:
            'Tim kami siap membantu merencanakan dan melaksanakan setiap detail event Anda dengan pelayanan ramah dan profesional.',
      ),
    ];

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        image: DecorationImage(
          image: CachedNetworkImageProvider(Gambar.bg2),
          fit: BoxFit.cover,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: sizes.hPadding,
          vertical: sizes.vPadding * 0.8,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                Text(
                  'Apa yang Kami ',
                  style: GoogleFonts.openSans(
                    fontSize: sizes.h1,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                Text(
                  'Tawarkan?',
                  style: GoogleFonts.openSans(
                    fontSize: sizes.h1,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFFED51C2),
                  ),
                ),
              ],
            ),
            SizedBox(height: sizes.gapMd),
            Text(
              'Kami menawarkan beragam layanan untuk memenuhi kebutuhan hiburan\ndan rekreasi Anda',
              textAlign: TextAlign.center,
              style: GoogleFonts.openSans(
                fontSize: sizes.body,
                color: Colors.white.withOpacity(0.9),
              ),
            ),
            SizedBox(height: sizes.gapXl),
            if (cols == 1) ...[
              for (int i = 0; i < items.length; i++) ...[
                items[i],
                if (i != items.length - 1) SizedBox(height: sizes.gapXl),
              ],
            ] else ...[
              LayoutBuilder(
                builder: (context, constraints) {
                  final double gap = sizes.gapXl;
                  final double totalW = constraints.maxWidth;
                  final double itemW = (totalW - gap) / 2;
                  final double clampedW = itemW.clamp(320.0, 600.0);

                  return Center(
                    child: Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final card in items)
                          SizedBox(width: clampedW, child: card),
                      ],
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// ============================================================
/// PORTFOLIO SECTIONS
/// ============================================================
class PortfolioSectionDinoLand extends StatelessWidget {
  final List<String> portfolioImages = const [
    Gambar.dl1,
    Gambar.dl2,
    Gambar.dl3,
    Gambar.dl4,
    Gambar.dl5,
    Gambar.dl6,
    Gambar.dl7,
    Gambar.dl8,
  ];

  const PortfolioSectionDinoLand({super.key});

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final int crossAxisCount = ResponsiveHelper.isDesktop(context) ? 4 : 2;

    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: EdgeInsets.symmetric(
        horizontal: sizes.hPadding,
        vertical: sizes.vPadding * 0.4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              style: GoogleFonts.openSans(
                fontSize: sizes.h1,
                fontWeight: FontWeight.w800,
              ),
              children: const <TextSpan>[
                TextSpan(
                  text: 'Portofolio ',
                  style: TextStyle(color: Color(0xFFED51C2)),
                ),
                TextSpan(
                  text: 'Kami',
                  style: TextStyle(color: Color(0xFF000887)),
                ),
              ],
            ),
          ),
          SizedBox(height: sizes.gapMd),
          Text(
            'Dengan detail dan kreativitas yang diperhatikan secara cermat, kami telah\nberhasil menyelenggarakan berbagai event di berbagai kota.',
            textAlign: TextAlign.center,
            style: GoogleFonts.openSans(
              fontSize: sizes.body,
              color: Colors.black54,
              height: 1.5,
            ),
          ),
          SizedBox(height: sizes.gapLg),
          NetImageShimmer(
            imageUrl: Gambar.dinoland,
            height: sizes.sectionImageHeight * 0.35,
            fit: BoxFit.contain,
          ),
          SizedBox(height: sizes.gapXl),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: ResponsiveHelper.isDesktop(context)
                  ? sizes.hPadding * 0.5
                  : 0,
            ),
            child: GridView.builder(
              itemCount: portfolioImages.length,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: sizes.gapMd,
                mainAxisSpacing: sizes.gapMd,
                childAspectRatio: 1.0,
              ),
              itemBuilder: (context, index) {
                return NetImageShimmer(
                  imageUrl: portfolioImages[index],
                  fit: BoxFit.cover,
                  borderRadius: BorderRadius.circular(sizes.radius),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class PortfolioSectionHelloFarm extends StatelessWidget {
  final List<String> portfolioImages = const [
    Gambar.hf1,
    Gambar.hf2,
    Gambar.hf3,
    Gambar.hf4,
    Gambar.hf5,
    Gambar.hf6,
    Gambar.hf7,
    Gambar.hf8,
  ];

  const PortfolioSectionHelloFarm({super.key});

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final int crossAxisCount = ResponsiveHelper.isDesktop(context) ? 4 : 2;

    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: EdgeInsets.symmetric(
        horizontal: sizes.hPadding,
        vertical: sizes.vPadding * 0.25,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          NetImageShimmer(
            imageUrl: Gambar.helloFarm,
            height: sizes.sectionImageHeight * 0.35,
            fit: BoxFit.contain,
          ),
          SizedBox(height: sizes.gapXl),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: ResponsiveHelper.isDesktop(context)
                  ? sizes.hPadding * 0.5
                  : 0,
            ),
            child: GridView.builder(
              itemCount: portfolioImages.length,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: sizes.gapMd,
                mainAxisSpacing: sizes.gapMd,
                childAspectRatio: 1.0,
              ),
              itemBuilder: (context, index) {
                return NetImageShimmer(
                  imageUrl: portfolioImages[index],
                  fit: BoxFit.cover,
                  borderRadius: BorderRadius.circular(sizes.radius),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class PortfolioSectionSnowLand extends StatelessWidget {
  final List<String> portfolioImages = const [
    Gambar.sl1,
    Gambar.sl2,
    Gambar.sl3,
    Gambar.sl4,
    Gambar.sl5,
    Gambar.sl6,
    Gambar.sl6,
    Gambar.sl7,
  ];

  const PortfolioSectionSnowLand({super.key});

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final int crossAxisCount = ResponsiveHelper.isDesktop(context) ? 4 : 2;

    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: EdgeInsets.symmetric(
        horizontal: sizes.hPadding,
        vertical: sizes.vPadding * 0.25,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          NetImageShimmer(
            imageUrl: Gambar.snowLand,
            height: sizes.sectionImageHeight * 0.35,
            fit: BoxFit.contain,
          ),
          SizedBox(height: sizes.gapXl),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: ResponsiveHelper.isDesktop(context)
                  ? sizes.hPadding * 0.5
                  : 0,
            ),
            child: GridView.builder(
              itemCount: portfolioImages.length,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: sizes.gapMd,
                mainAxisSpacing: sizes.gapMd,
                childAspectRatio: 1.0,
              ),
              itemBuilder: (context, index) {
                return NetImageShimmer(
                  imageUrl: portfolioImages[index],
                  fit: BoxFit.cover,
                  borderRadius: BorderRadius.circular(sizes.radius),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class PortfolioSectionTropicalZoo extends StatelessWidget {
  final List<String> portfolioImages = const [
    Gambar.tz1,
    Gambar.tz2,
    Gambar.tz3,
    Gambar.tz4,
    Gambar.tz5,
    Gambar.tz6,
    Gambar.tz7,
    Gambar.tz8,
  ];

  const PortfolioSectionTropicalZoo({super.key});

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final int crossAxisCount = ResponsiveHelper.isDesktop(context) ? 4 : 2;

    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: EdgeInsets.symmetric(
        horizontal: sizes.hPadding,
        vertical: sizes.vPadding * 0.25,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          NetImageShimmer(
            imageUrl: Gambar.tropicalZoo,
            height: sizes.sectionImageHeight * 0.35,
            fit: BoxFit.contain,
          ),
          SizedBox(height: sizes.gapXl),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: ResponsiveHelper.isDesktop(context)
                  ? sizes.hPadding * 0.5
                  : 0,
            ),
            child: GridView.builder(
              itemCount: portfolioImages.length,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: sizes.gapMd,
                mainAxisSpacing: sizes.gapMd,
                childAspectRatio: 1.0,
              ),
              itemBuilder: (context, index) {
                return NetImageShimmer(
                  imageUrl: portfolioImages[index],
                  fit: BoxFit.cover,
                  borderRadius: BorderRadius.circular(sizes.radius),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class PortfolioSectionJungleZoo extends StatelessWidget {
  final List<String> portfolioImages = const [
    Gambar.jz1,
    Gambar.jz2,
    Gambar.jz3,
    Gambar.jz4,
    Gambar.jz5,
    Gambar.jz6,
    Gambar.jz7,
    Gambar.jz8,
  ];

  const PortfolioSectionJungleZoo({super.key});

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final int crossAxisCount = ResponsiveHelper.isDesktop(context) ? 4 : 2;

    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: EdgeInsets.symmetric(
        horizontal: sizes.hPadding,
        vertical: sizes.vPadding * 0.25,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          NetImageShimmer(
            imageUrl: Gambar.jungleZoo,
            height: sizes.sectionImageHeight * 0.35,
            fit: BoxFit.cover,
          ),
          SizedBox(height: sizes.gapXl),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: ResponsiveHelper.isDesktop(context)
                  ? sizes.hPadding * 0.5
                  : 0,
            ),
            child: GridView.builder(
              itemCount: portfolioImages.length,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: sizes.gapMd,
                mainAxisSpacing: sizes.gapMd,
                childAspectRatio: 1.0,
              ),
              itemBuilder: (context, index) {
                return NetImageShimmer(
                  imageUrl: portfolioImages[index],
                  fit: BoxFit.cover,
                  borderRadius: BorderRadius.circular(sizes.radius),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class PortfolioSectionTropicalLand extends StatelessWidget {
  final List<String> portfolioImages = const [
    Gambar.tl1,
    Gambar.tl2,
    Gambar.tl3,
    Gambar.tl4,
    Gambar.tl5,
    Gambar.tl6,
    Gambar.tl7,
    Gambar.tl8,
  ];

  const PortfolioSectionTropicalLand({super.key});

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final int crossAxisCount = ResponsiveHelper.isDesktop(context) ? 4 : 2;

    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: EdgeInsets.symmetric(
        horizontal: sizes.hPadding,
        vertical: sizes.vPadding * 0.25,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          NetImageShimmer(
            imageUrl: Gambar.tropicalLand,
            height: sizes.sectionImageHeight * 0.35,
            fit: BoxFit.contain,
          ),
          SizedBox(height: sizes.gapXl),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: ResponsiveHelper.isDesktop(context)
                  ? sizes.hPadding * 0.5
                  : 0,
            ),
            child: GridView.builder(
              itemCount: portfolioImages.length,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: sizes.gapMd,
                mainAxisSpacing: sizes.gapMd,
                childAspectRatio: 1.0,
              ),
              itemBuilder: (context, index) {
                return NetImageShimmer(
                  imageUrl: portfolioImages[index],
                  fit: BoxFit.cover,
                  borderRadius: BorderRadius.circular(sizes.radius),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class PortfolioSectionDinoFriends extends StatelessWidget {
  final List<String> portfolioImages = const [
    Gambar.df1,
    Gambar.df2,
    Gambar.df3,
    Gambar.df4,
    Gambar.df5,
    Gambar.df6,
    Gambar.df7,
    Gambar.df8,
  ];

  const PortfolioSectionDinoFriends({super.key});

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final int crossAxisCount = ResponsiveHelper.isDesktop(context) ? 4 : 2;

    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: EdgeInsets.symmetric(
        horizontal: sizes.hPadding,
        vertical: sizes.vPadding * 0.25,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          NetImageShimmer(
            imageUrl: Gambar.dinoFriend,
            height: sizes.sectionImageHeight * 0.35,
            fit: BoxFit.cover,
          ),
          SizedBox(height: sizes.gapXl),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: ResponsiveHelper.isDesktop(context)
                  ? sizes.hPadding * 0.5
                  : 0,
            ),
            child: GridView.builder(
              itemCount: portfolioImages.length,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: sizes.gapMd,
                mainAxisSpacing: sizes.gapMd,
                childAspectRatio: 1.0,
              ),
              itemBuilder: (context, index) {
                return NetImageShimmer(
                  imageUrl: portfolioImages[index],
                  fit: BoxFit.cover,
                  borderRadius: BorderRadius.circular(sizes.radius),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// ============================================================
/// PERSEBARAN SECTION
/// ============================================================
class PersebaranSection extends StatelessWidget {
  const PersebaranSection({super.key});

  final Map<String, List<String>> eventData = const {
    'Aceh': ['Dino and Friends | Ulee Park Banda Aceh : 1 Juni - 17 Juli 2024'],
    'Sumatera Utara': [
      'Story Of Ice Cream | Sun Plaza Medan : 31 Mei - 31 Juni 2024',
      'Hello Farm | Tebing Tinggi : 22 Mei - 22 Juni 2024',
      'Jungle Zoo | Rantau Perapat : 15 Juni - 15 Juli 2024',
    ],
    'Riau': ['Dino and Friends | Dumai : 22 Mei - 22 Juni 2024'],
    'Kalimantan': [
      'Dino and Friends | Singkawang : 15 Juni - 15 Juli 2024',
      'Snowland | Pontianak : 17 Juni - 17 Juli',
      'Splash Water | Pontianak : 17 Juni - 17 Juli',
    ],
    'Sulawesi': ['Dino and Friends | Makassar : 15 Juni - 15 Juli 2024'],
    'Nusa Tenggara Barat': [
      'Dino and Friends | Lombok : 19 Mei - 15 Juni 2024',
    ],
  };

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);

    return Container(
      width: double.infinity,
      color: const Color(0xFF3B2F5C),
      padding: EdgeInsets.symmetric(
        horizontal: sizes.hPadding,
        vertical: sizes.vPadding * 0.8,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              children: [
                TextSpan(
                  text: 'Persebaran ',
                  style: GoogleFonts.openSans(
                    fontSize: sizes.h1,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                TextSpan(
                  text: 'Event',
                  style: GoogleFonts.openSans(
                    fontSize: sizes.h1,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFFED51C2),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: sizes.gapMd),
          Text(
            'Berikut persebaran event yang sedang kami lakukan, tersebar di berbagai wilayah di Indonesia, dan akan terus berkembang.',
            textAlign: TextAlign.center,
            style: GoogleFonts.openSans(
              fontSize: sizes.body,
              color: Colors.white70,
              height: 1.5,
            ),
          ),
          SizedBox(height: sizes.gapXl),
          NetImageShimmer(
            imageUrl: Gambar.peta,
            fit: BoxFit.contain,
            borderRadius: BorderRadius.circular(sizes.radius),
          ),
          SizedBox(height: sizes.gapXl),
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: sizes.hPadding * 0.3,
              vertical: sizes.vPadding * 0.6,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: eventData.entries.map((entry) {
                final province = entry.key;
                final events = entry.value;

                return Padding(
                  padding: EdgeInsets.only(bottom: sizes.gapXl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        province,
                        style: GoogleFonts.openSans(
                          fontSize: sizes.h2,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFED51C2),
                        ),
                      ),
                      SizedBox(height: sizes.gapMd),
                      ...events.map((eventDescription) {
                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: sizes.gapSm,
                            left: sizes.gapMd,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '• ',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: sizes.body,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  eventDescription,
                                  style: GoogleFonts.openSans(
                                    fontSize: sizes.body,
                                    color: Colors.white,
                                    height: 1.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

/// ============================================================
/// CONTACT SECTION
/// ============================================================
class ContactSection extends StatefulWidget {
  const ContactSection({super.key});

  @override
  State<ContactSection> createState() => _ContactSectionState();
}

class _ContactSectionState extends State<ContactSection> {
  WebViewController? _controller;

  final String _mapUrl =
      'https://www.google.com/maps/embed?pb=!1m14!1m8!1m3!1d63476.52001161643!2d106.74951400000002!3d-6.092596!3m2!1i1024!2i768!4f13.1!3m3!1m2!1s0x2e6a1ce0d0e5c85f%3A0xc60c3b36a3d513af!2sRukan%20Golf%20Island%2C%20Jl.%20Pulau%20Maju%20Bersama%20No.10%2C%20Kecamatan%20Penjaringan%2C%20Daerah%20Khusus%20Ibukota%20Jakarta%2014470%2C%20Indonesia!5e0!3m2!1sid!2sus!4v1760903326541!5m2!1sid!2sus';

  bool get _isMobilePlatform {
    if (kIsWeb) return false;
    final p = defaultTargetPlatform;
    return p == TargetPlatform.android || p == TargetPlatform.iOS;
  }

  bool get _isIOS {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.iOS;
  }

  bool get _isAndroidOrWindows {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.windows;
  }

  @override
  void initState() {
    super.initState();
    _initializeWebView();
  }

  Future<void> _initializeWebView() async {
    if (_isMobilePlatform) {
      try {
        _controller = WebViewController();
        _controller!.setJavaScriptMode(JavaScriptMode.unrestricted);
        await _controller!.loadRequest(Uri.parse(_mapUrl));
      } catch (e) {
        debugPrint('WebView initialization failed: $e');
        _controller = null;
      }
    }
  }

  Future<void> _launchWhatsApp(BuildContext context) async {
    final url = Uri.parse('https://wa.me/6282191385877');
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tidak dapat membuka WhatsApp.')),
        );
      }
    }
  }

  Future<void> _launchGoogleMaps(BuildContext context) async {
    final url = Uri.parse("https://maps.app.goo.gl/6oFZs1e3eCVUA2Gz7");
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tidak dapat membuka Google Maps.')),
        );
      }
    }
  }

  Widget _buildMapWidget() {
    if (kIsWeb) {
      return MapIframe(mapUrl: _mapUrl);
    } else if (_isIOS) {
      if (_controller != null) return WebViewWidget(controller: _controller!);
      return Shimmer.fromColors(
        baseColor: ShimmerWidgets.baseColor,
        highlightColor: ShimmerWidgets.highlightColor,
        period: ShimmerWidgets.shimmerPeriod,
        child: Container(color: Colors.grey.shade200),
      );
    } else if (_isAndroidOrWindows) {
      return Container(
        color: Colors.grey[200],
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            Icon(Icons.map, size: 48, color: Colors.grey),
            SizedBox(height: 12),
            Text(
              'Peta Lokasi',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
    } else {
      return const Center(child: Text('Platform tidak didukung'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);

    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: EdgeInsets.symmetric(vertical: sizes.vPadding * 0.8),
      child: Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: sizes.hPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              RichText(
                textAlign: TextAlign.center,
                text: TextSpan(
                  style: GoogleFonts.openSans(
                    fontSize: sizes.h1,
                    fontWeight: FontWeight.w800,
                  ),
                  children: const [
                    TextSpan(
                      text: 'Kontak ',
                      style: TextStyle(color: Color(0xFF000887)),
                    ),
                    TextSpan(
                      text: 'Kami',
                      style: TextStyle(color: Color(0xFFED51C2)),
                    ),
                  ],
                ),
              ),
              SizedBox(height: sizes.gapLg),
              Text(
                'Tertarik untuk bekerja sama dengan Kami? Anda bisa menghubungi kami melalui tombol di bawah ini.',
                textAlign: TextAlign.center,
                style: GoogleFonts.openSans(
                  fontSize: sizes.body,
                  color: Colors.black54,
                  height: 1.5,
                ),
              ),
              SizedBox(height: sizes.gapLg),
              ElevatedButton(
                onPressed: () => _launchWhatsApp(context),
                style: ButtonStyle(
                  backgroundColor: WidgetStateProperty.resolveWith<Color>(
                    (states) => states.contains(WidgetState.hovered)
                        ? const Color(0xFFED51C2)
                        : const Color(0xFF000887),
                  ),
                  foregroundColor: WidgetStateProperty.all(Colors.white),
                  padding: WidgetStateProperty.all(sizes.buttonPadding),
                  shape: WidgetStateProperty.all(
                    RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                ),
                child: Text(
                  'Hubungi via WhatsApp',
                  style: TextStyle(
                    fontSize: sizes.buttonFontSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              SizedBox(height: sizes.gapXl),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: sizes.hPadding * 0.2),
                child: RichText(
                  textAlign: TextAlign.center,
                  text: TextSpan(
                    style: TextStyle(
                      color: Colors.black,
                      fontSize: sizes.body,
                      height: 1.5,
                    ),
                    children: [
                      const TextSpan(
                        text:
                            'Atau bisa datang ke Marketing Office kami pada alamat\n',
                        style: TextStyle(fontWeight: FontWeight.w500),
                      ),
                      TextSpan(
                        text:
                            'Rukan Golf Island, Jl. Pulau Maju Bersama No. 10 Blok H, Kec. Penjaringan, DKI Jakarta 14470',
                        style: GoogleFonts.openSans(
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF000887),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: sizes.gapXl),
              Container(
                height: sizes.mapHeight,
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(sizes.radius),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(sizes.radius),
                  child: _buildMapWidget(),
                ),
              ),
              SizedBox(height: sizes.gapMd),
              ElevatedButton(
                onPressed: () => _launchGoogleMaps(context),
                style: ButtonStyle(
                  backgroundColor: WidgetStateProperty.resolveWith<Color>(
                    (states) => states.contains(WidgetState.hovered)
                        ? const Color(0xFFED51C2)
                        : const Color(0xFF000887),
                  ),
                  foregroundColor: WidgetStateProperty.all(Colors.white),
                  padding: WidgetStateProperty.all(sizes.buttonPadding),
                  shape: WidgetStateProperty.all(
                    RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                ),
                child: Text(
                  'Lihat peta lebih besar',
                  style: TextStyle(
                    fontSize: sizes.caption,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ============================================================
/// FOOTER
/// ============================================================
class FinalFooterSection extends StatelessWidget {
  const FinalFooterSection({super.key});

  void _launchUrl(String urlString) async {
    final url = Uri.parse(urlString);
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      debugPrint('Could not launch $urlString');
    }
  }

  Widget _buildContactInfoRow(
    IconData icon,
    String text, {
    required double fontSize,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFF000887), size: 18),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.openSans(
                fontSize: fontSize,
                color: Colors.black,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final bool desktop = ResponsiveHelper.isDesktop(context);

    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: EdgeInsets.symmetric(
        horizontal: sizes.hPadding,
        vertical: sizes.vPadding * 0.5,
      ),
      child: desktop
          ? _buildDesktopFooter(context)
          : _buildMobileFooter(context),
    );
  }

  Widget _buildDesktopFooter(BuildContext context) {
    final sizes = AppSizes.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: Alignment.topLeft,
          child: NetImageShimmer(
            imageUrl: Gambar.logo,
            height: 42,
            fit: BoxFit.contain,
          ),
        ),
        SizedBox(width: sizes.gapXl),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Marketing Office',
                style: GoogleFonts.openSans(
                  fontSize: sizes.h3,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFED51C2),
                ),
              ),
              SizedBox(height: sizes.gapMd),
              _buildContactInfoRow(
                Icons.location_on,
                'Rukan Golf Island, Jl. Pulau Maju Bersama No. 10 Blok H,\nKec. Penjaringan, DKI Jakarta 14470',
                fontSize: sizes.body,
              ),
              _buildContactInfoRow(
                Icons.phone,
                '+62 821-8138-5877',
                fontSize: sizes.body,
              ),
              _buildContactInfoRow(
                Icons.email,
                'funderland.indo@gmail.com',
                fontSize: sizes.body,
              ),
            ],
          ),
        ),
        Align(
          alignment: Alignment.topRight,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              HoverIconButton(
                onPressed: () =>
                    _launchUrl('https://web.facebook.com/funderlandindonesia/'),
                icon: const Icon(Icons.facebook, size: 26),
              ),
              SizedBox(width: sizes.gapSm),
              HoverIconButton(
                onPressed: () => _launchUrl(
                  'https://www.instagram.com/funderlandindonesia/',
                ),
                icon: NetImageShimmer(
                  imageUrl: Gambar.instagram,
                  height: 22,
                  width: 22,
                  fit: BoxFit.contain,
                ),
              ),
              SizedBox(width: sizes.gapSm),
              HoverIconButton(
                onPressed: () =>
                    _launchUrl('https://www.tiktok.com/@funderlandindonesia'),
                icon: NetImageShimmer(
                  imageUrl: Gambar.tiktok,
                  height: 22,
                  width: 22,
                  fit: BoxFit.contain,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMobileFooter(BuildContext context) {
    final sizes = AppSizes.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        NetImageShimmer(imageUrl: Gambar.logo, height: 30, fit: BoxFit.contain),
        SizedBox(height: sizes.gapMd),
        Text(
          'Marketing Office',
          textAlign: TextAlign.center,
          style: GoogleFonts.openSans(
            fontSize: sizes.h3,
            fontWeight: FontWeight.bold,
            color: const Color(0xFFED51C2),
          ),
        ),
        SizedBox(height: sizes.gapMd),
        _buildContactInfoRow(
          Icons.location_on,
          'Rukan Golf Island, Jl. Pulau Maju Bersama No. 10 Blok H, Kec. Penjaringan, DKI Jakarta 14470',
          fontSize: sizes.body,
        ),
        _buildContactInfoRow(
          Icons.phone,
          '+62 821-8138-5877',
          fontSize: sizes.body,
        ),
        _buildContactInfoRow(
          Icons.email,
          'funderland.indo@gmail.com',
          fontSize: sizes.body,
        ),
        SizedBox(height: sizes.gapMd),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            HoverIconButton(
              onPressed: () =>
                  _launchUrl('https://web.facebook.com/funderlandindonesia/'),
              icon: const Icon(Icons.facebook, size: 28),
            ),
            HoverIconButton(
              onPressed: () =>
                  _launchUrl('https://www.instagram.com/funderlandindonesia/'),
              icon: NetImageShimmer(
                imageUrl: Gambar.instagram,
                height: 24,
                width: 24,
                fit: BoxFit.contain,
              ),
            ),
            HoverIconButton(
              onPressed: () =>
                  _launchUrl('https://www.tiktok.com/@funderlandindonesia'),
              icon: NetImageShimmer(
                imageUrl: Gambar.tiktok,
                height: 24,
                width: 24,
                fit: BoxFit.contain,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// ============================================================
/// HOVER ICON BUTTON
/// ============================================================
class HoverIconButton extends StatefulWidget {
  final VoidCallback onPressed;
  final Widget icon;
  final double hoverScale;
  final Color defaultColor;
  final Color hoverColor;

  const HoverIconButton({
    super.key,
    required this.onPressed,
    required this.icon,
    this.hoverScale = 1.1,
    this.defaultColor = const Color(0xFF000887),
    this.hoverColor = const Color(0xFFED51C2),
  });

  @override
  State<HoverIconButton> createState() => _HoverIconButtonState();
}

class _HoverIconButtonState extends State<HoverIconButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedScale(
        scale: _isHovered ? widget.hoverScale : 1.0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        child: IconButton(
          onPressed: widget.onPressed,
          icon: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: ColorFiltered(
              key: ValueKey(_isHovered),
              colorFilter: ColorFilter.mode(
                _isHovered ? widget.hoverColor : widget.defaultColor,
                BlendMode.srcIn,
              ),
              child: widget.icon,
            ),
          ),
        ),
      ),
    );
  }
}
