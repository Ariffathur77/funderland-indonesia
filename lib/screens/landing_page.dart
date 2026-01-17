import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/assets/gambar.dart';
import 'package:shimmer/shimmer.dart';
import 'package:funderland_indonesia/screens/auth/login.dart';
import 'package:funderland_indonesia/screens/customer_auth/customer_login.dart';
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_bloc.dart';
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_state.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
import 'package:funderland_indonesia/screens/home/home_page.dart';
import 'package:funderland_indonesia/screens/customer_dashboard.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

// ✅ IMPORT RESPONSIVE TOKEN
import 'package:funderland_indonesia/widgets/app_responsive.dart';

import 'map_iframe_stub.dart' if (dart.library.html) 'map_iframe_web.dart';

// Widget utama yang mengatur layout responsif
class LandingPage extends StatefulWidget {
  const LandingPage({super.key});

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage> {
  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);

    final GlobalKey homeKey = GlobalKey();
    final GlobalKey siapaKamiKey = GlobalKey();
    final GlobalKey pelayananKey = GlobalKey();
    final GlobalKey portfolioKey = GlobalKey();
    final GlobalKey persebaranKey = GlobalKey();
    final GlobalKey kontakKey = GlobalKey();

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

    final bool useDrawer = !ResponsiveHelper.isDesktop(context);

    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(60.0),
        child: CustomAppBar(
          onHomeTap: () => scrollToSection(homeKey),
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
            SiapaKami(key: siapaKamiKey),
            SizedBox(height: sizes.gapXl),
            Pelayanan(key: pelayananKey),
            SizedBox(height: sizes.gapXl),

            // Portfolio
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

// ============================================================
// APP BAR
// ============================================================
class CustomAppBar extends StatelessWidget {
  final VoidCallback onHomeTap;
  final VoidCallback onAboutTap;
  final VoidCallback onServicesTap;
  final VoidCallback onPortofolio;
  final VoidCallback onPersebaran;
  final VoidCallback onContactTap;

  const CustomAppBar({
    super.key,
    required this.onHomeTap,
    required this.onAboutTap,
    required this.onServicesTap,
    required this.onPortofolio,
    required this.onPersebaran,
    required this.onContactTap,
  });

  void _goJualTiket(BuildContext context) {
    final authState = context.read<AuthBloc>().state;

    final bool isLoggedIn =
        authState is AuthAuthenticated ||
        authState is AuthPasswordChangeSuccess ||
        authState is AuthPasswordChangeFailure;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => isLoggedIn ? const HomePage() : const LoginPage(),
      ),
    );
  }

  void _goBeliTiket(BuildContext context) {
    final st = context.read<CustomerAuthBloc>().state;

    final bool isLoggedIn =
        st is CustomerAuthAuthenticated || st is CustomerAuthWarm;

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
        child: CachedNetworkImage(imageUrl: Gambar.logo, height: 30),
      ),
      centerTitle: !desktop,
      actions: desktop
          ? [
              Padding(
                padding: EdgeInsets.only(right: sizes.hPadding * 0.3),
                child: Row(
                  children: [
                    _navButton('Home', onPressed: onHomeTap),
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

  Widget _navButton(String text, {required VoidCallback onPressed}) {
    return TextButton(
      onPressed: onPressed,
      child: Text(
        text,
        style: const TextStyle(color: Colors.black, fontSize: 16),
      ),
    );
  }
}

// ============================================================
// DRAWER
// ============================================================
class DrawerMenu extends StatelessWidget {
  final VoidCallback onHomeTap;
  final VoidCallback onAboutTap;
  final VoidCallback onServicesTap;
  final VoidCallback onPortofolio;
  final VoidCallback onPersebaran;
  final VoidCallback onContactTap;

  const DrawerMenu({
    super.key,
    required this.onHomeTap,
    required this.onAboutTap,
    required this.onServicesTap,
    required this.onPortofolio,
    required this.onPersebaran,
    required this.onContactTap,
  });

  void _goJualTiket(BuildContext context) {
    final authState = context.read<AuthBloc>().state;
    Navigator.of(context).pop();

    final bool isLoggedIn =
        authState is AuthAuthenticated ||
        authState is AuthPasswordChangeSuccess ||
        authState is AuthPasswordChangeFailure;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => isLoggedIn ? const HomePage() : const LoginPage(),
      ),
    );
  }

  void _goBeliTiket(BuildContext context) {
    final st = context.read<CustomerAuthBloc>().state;
    Navigator.of(context).pop();

    final bool isLoggedIn =
        st is CustomerAuthAuthenticated || st is CustomerAuthWarm;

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

    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: const BoxDecoration(color: Colors.white),
            child: CachedNetworkImage(imageUrl: Gambar.logo),
          ),
          ListTile(
            title: const Text('Home'),
            onTap: () {
              onHomeTap();
              Navigator.pop(context);
            },
          ),
          ListTile(
            title: const Text('About'),
            onTap: () {
              onAboutTap();
              Navigator.pop(context);
            },
          ),
          ListTile(
            title: const Text('Services'),
            onTap: () {
              onServicesTap();
              Navigator.pop(context);
            },
          ),
          ListTile(
            title: const Text('Portofolio'),
            onTap: () {
              onPortofolio();
              Navigator.pop(context);
            },
          ),
          ListTile(
            title: const Text('Persebaran'),
            onTap: () {
              onPersebaran();
              Navigator.pop(context);
            },
          ),
          ListTile(
            title: const Text('Contact'),
            onTap: () {
              onContactTap();
              Navigator.pop(context);
            },
          ),
          const Divider(),
          ListTile(
            title: const Text('Jual Tiket'),
            onTap: () => _goJualTiket(context),
          ),
          ListTile(
            title: const Text('Beli Tiket'),
            onTap: () => _goBeliTiket(context),
          ),
          SizedBox(height: sizes.gapLg),
        ],
      ),
    );
  }
}

// ============================================================
// HERO SECTION
// ============================================================
class Home extends StatelessWidget {
  const Home({super.key});

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final double h = MediaQuery.of(context).size.height;

    return Container(
      width: double.infinity,
      height: h, // tetap 1 layar
      decoration: BoxDecoration(
        image: DecorationImage(
          image: CachedNetworkImageProvider(Gambar.bg),
          fit: BoxFit.cover,
        ),
      ),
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
            Text(
              'FUNDERLAND\nINDONESIA',
              style: GoogleFonts.openSans(
                fontSize: sizes.h1 + 24,
                color: const Color(0xFF3B0A4C),
                fontWeight: FontWeight.w800,
                height: 1.0,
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
    );
  }
}

// ============================================================
// BLOB CLIPPER
// ============================================================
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
// SIAPA KAMI
// ============================================================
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
      child: CachedNetworkImage(
        imageUrl: Gambar.tz8,
        height: sizes.sectionImageHeight,
        fit: BoxFit.cover,
        placeholder: (context, url) =>
            const Center(child: CircularProgressIndicator()),
        errorWidget: (context, url, error) =>
            const Icon(Icons.broken_image_outlined),
      ),
    );
  }
}

// ============================================================
// SERVICE CARD
// ============================================================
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
      width: sizes.cardWidth, // null di mobile -> full width
      padding: EdgeInsets.all(sizes.cardPadding),
      // ❌ jangan pakai minHeight di mobile, bikin rawan overflow
      constraints: isMobile
          ? null
          : BoxConstraints(minHeight: sizes.cardMinHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CachedNetworkImage(
            imageUrl: imagePath,
            height: iconSize,
            width: iconSize,
            placeholder: (context, url) => const CircularProgressIndicator(),
            errorWidget: (context, url, error) => const Icon(Icons.error),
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

// ============================================================
// PELAYANAN
// ============================================================
class Pelayanan extends StatelessWidget {
  const Pelayanan({super.key});

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);

    final bool isDesktop = ResponsiveHelper.isDesktop(context);
    final bool isTablet = ResponsiveHelper.isTablet(context);
    final int gridCols = isDesktop ? 2 : (isTablet ? 2 : 1);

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

            // ✅ FIX UTAMA: MOBILE pakai Column, bukan GridView
            if (gridCols == 1) ...[
              const ServiceCard(
                imagePath: Gambar.balon,
                title: 'Event Yang Tak Terlupakan',
                description:
                    'Kami ciptakan event spektakuler untuk setiap kesempatan, memastikan momen yang tak terlupakan untuk Anda.',
              ),
              SizedBox(height: sizes.gapXl),
              const ServiceCard(
                imagePath: Gambar.wahana,
                title: 'Taman Bermain Kreatif',
                description:
                    'Temukan taman bermain kreatif kami, dilengkapi dengan permainan untuk segala usia dan minat.',
              ),
              SizedBox(height: sizes.gapXl),
              const ServiceCard(
                imagePath: Gambar.dino,
                title: 'Sensasi Showcase Beragam',
                description:
                    'Telusuri showcase yang menakjubkan dengan replika dinosaurus, animatronik, dan interaksi hewan eksotis yang mendidik.',
              ),
              SizedBox(height: sizes.gapXl),
              const ServiceCard(
                imagePath: Gambar.love,
                title: 'Pelayanan Profesional',
                description:
                    'Tim kami siap membantu merencanakan dan melaksanakan setiap detail event Anda dengan pelayanan ramah dan profesional.',
              ),
            ] else ...[
              // ✅ Tablet/Desktop tetap GridView
              GridView.count(
                crossAxisCount: gridCols,
                crossAxisSpacing: sizes.gapXl,
                mainAxisSpacing: sizes.gapXl,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),

                // 🔥 bikin tile LEBIH TINGGI agar aman
                // (angka kecil -> tile makin tinggi)
                childAspectRatio: isDesktop ? 1.15 : 1.05,

                children: const [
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
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ============================================================
// PORTFOLIO SECTIONS (refactor minimal: padding & font ikut token)
// ============================================================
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
          CachedNetworkImage(
            imageUrl: Gambar.dinoland,
            height: sizes.sectionImageHeight * 0.35,
            placeholder: (context, url) => const CircularProgressIndicator(),
            errorWidget: (context, url, error) => const Icon(Icons.error),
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
                return ClipRRect(
                  borderRadius: BorderRadius.circular(sizes.radius),
                  child: CachedNetworkImage(
                    imageUrl: portfolioImages[index],
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Shimmer.fromColors(
                      baseColor: Colors.grey[300]!,
                      highlightColor: Colors.grey[100]!,
                      child: Container(color: Colors.white),
                    ),
                    errorWidget: (context, url, error) =>
                        const Icon(Icons.error),
                  ),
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
          CachedNetworkImage(
            imageUrl: Gambar.helloFarm,
            height: sizes.sectionImageHeight * 0.35,
            placeholder: (context, url) => const CircularProgressIndicator(),
            errorWidget: (context, url, error) => const Icon(Icons.error),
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
                return ClipRRect(
                  borderRadius: BorderRadius.circular(sizes.radius),
                  child: CachedNetworkImage(
                    imageUrl: portfolioImages[index],
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Shimmer.fromColors(
                      baseColor: Colors.grey[300]!,
                      highlightColor: Colors.grey[100]!,
                      child: Container(color: Colors.white),
                    ),
                    errorWidget: (context, url, error) =>
                        const Icon(Icons.error),
                  ),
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
          CachedNetworkImage(
            imageUrl: Gambar.snowLand,
            height: sizes.sectionImageHeight * 0.35,
            placeholder: (context, url) => const CircularProgressIndicator(),
            errorWidget: (context, url, error) => const Icon(Icons.error),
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
                return ClipRRect(
                  borderRadius: BorderRadius.circular(sizes.radius),
                  child: CachedNetworkImage(
                    imageUrl: portfolioImages[index],
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Shimmer.fromColors(
                      baseColor: Colors.grey[300]!,
                      highlightColor: Colors.grey[100]!,
                      child: Container(color: Colors.white),
                    ),
                    errorWidget: (context, url, error) =>
                        const Icon(Icons.error),
                  ),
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
          CachedNetworkImage(
            imageUrl: Gambar.tropicalZoo,
            height: sizes.sectionImageHeight * 0.35,
            placeholder: (context, url) => const CircularProgressIndicator(),
            errorWidget: (context, url, error) => const Icon(Icons.error),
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
                return ClipRRect(
                  borderRadius: BorderRadius.circular(sizes.radius),
                  child: CachedNetworkImage(
                    imageUrl: portfolioImages[index],
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Shimmer.fromColors(
                      baseColor: Colors.grey[300]!,
                      highlightColor: Colors.grey[100]!,
                      child: Container(color: Colors.white),
                    ),
                    errorWidget: (context, url, error) =>
                        const Icon(Icons.error),
                  ),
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
          CachedNetworkImage(
            imageUrl: Gambar.jungleZoo,
            height: sizes.sectionImageHeight * 0.35,
            placeholder: (context, url) => const CircularProgressIndicator(),
            errorWidget: (context, url, error) => const Icon(Icons.error),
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
                return ClipRRect(
                  borderRadius: BorderRadius.circular(sizes.radius),
                  child: CachedNetworkImage(
                    imageUrl: portfolioImages[index],
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Shimmer.fromColors(
                      baseColor: Colors.grey[300]!,
                      highlightColor: Colors.grey[100]!,
                      child: Container(color: Colors.white),
                    ),
                    errorWidget: (context, url, error) =>
                        const Icon(Icons.error),
                  ),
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
          CachedNetworkImage(
            imageUrl: Gambar.tropicalLand,
            height: sizes.sectionImageHeight * 0.35,
            placeholder: (context, url) => const CircularProgressIndicator(),
            errorWidget: (context, url, error) => const Icon(Icons.error),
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
                return ClipRRect(
                  borderRadius: BorderRadius.circular(sizes.radius),
                  child: CachedNetworkImage(
                    imageUrl: portfolioImages[index],
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Shimmer.fromColors(
                      baseColor: Colors.grey[300]!,
                      highlightColor: Colors.grey[100]!,
                      child: Container(color: Colors.white),
                    ),
                    errorWidget: (context, url, error) =>
                        const Icon(Icons.error),
                  ),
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
          CachedNetworkImage(
            imageUrl: Gambar.dinoFriend,
            height: sizes.sectionImageHeight * 0.35,
            placeholder: (context, url) => const CircularProgressIndicator(),
            errorWidget: (context, url, error) => const Icon(Icons.error),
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
                return ClipRRect(
                  borderRadius: BorderRadius.circular(sizes.radius),
                  child: CachedNetworkImage(
                    imageUrl: portfolioImages[index],
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Shimmer.fromColors(
                      baseColor: Colors.grey[300]!,
                      highlightColor: Colors.grey[100]!,
                      child: Container(color: Colors.white),
                    ),
                    errorWidget: (context, url, error) =>
                        const Icon(Icons.error),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// PERSEBARAN SECTION (refactor token)
// ============================================================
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
          CachedNetworkImage(
            imageUrl: Gambar.peta,
            fit: BoxFit.contain,
            placeholder: (context, url) => Shimmer.fromColors(
              baseColor: Colors.grey[300]!,
              highlightColor: Colors.grey[100]!,
              child: Container(color: Colors.white),
            ),
            errorWidget: (context, url, error) => const Icon(Icons.error),
          ),
          SizedBox(height: sizes.gapXl),

          // list event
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

// ============================================================
// CONTACT SECTION (token)
// ============================================================
class ContactSection extends StatefulWidget {
  const ContactSection({super.key});

  @override
  State<ContactSection> createState() => _ContactSectionState();
}

class _ContactSectionState extends State<ContactSection> {
  WebViewController? _controller;

  final String _mapUrl =
      'https://www.google.com/maps/embed?pb=!1m14!1m8!1m3!1d63476.52001161643!2d106.74951400000002!3d-6.092596!3m2!1i1024!2i768!4f13.1!3m3!1m2!1s0x2e6a1ce0d0e5c85f%3A0xc60c3b36a3d513af!2sRukan%20Golf%20Island%2C%20Jl.%20Pulau%20Maju%20Bersama%20No.10%2C%20Kecamatan%20Penjaringan%2C%20Daerah%20Khusus%20Ibukota%20Jakarta%2014470%2C%20Indonesia!5e0!3m2!1sid!2sus!4v1760903326541!5m2!1sid!2sus';

  @override
  void initState() {
    super.initState();
    _initializeWebView();
  }

  Future<void> _initializeWebView() async {
    if (!kIsWeb && (Platform.isIOS || Platform.isAndroid)) {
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
    } else if (Platform.isIOS) {
      if (_controller != null) {
        return WebViewWidget(controller: _controller!);
      }
      return Container(
        color: Colors.grey[200],
        child: const Center(child: CircularProgressIndicator()),
      );
    } else if (Platform.isAndroid || Platform.isWindows) {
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

// ============================================================
// FOOTER (token)
// ============================================================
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
        horizontal: desktop ? sizes.hPadding : sizes.hPadding,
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
        // =======================
        // 1) KIRI: LOGO
        // =======================
        Align(
          alignment: Alignment.topLeft,
          child: CachedNetworkImage(
            imageUrl: Gambar.logo,
            height: 42, // sesuaikan biar mirip screenshot
            fit: BoxFit.contain,
          ),
        ),

        SizedBox(width: sizes.gapXl), // jarak logo ke tengah
        // =======================
        // 2) TENGAH: MARKETING OFFICE + INFO
        // =======================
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
                'Rukan Golf Island, Jl. Pulau Maju Bersama No. 10 Blok H,\n'
                'Kec. Penjaringan, DKI Jakarta 14470',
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

        // =======================
        // 3) KANAN: SOSMED TOP-RIGHT
        // =======================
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
                icon: CachedNetworkImage(
                  imageUrl: Gambar.instagram,
                  height: 22,
                ),
              ),
              SizedBox(width: sizes.gapSm),
              HoverIconButton(
                onPressed: () =>
                    _launchUrl('https://www.tiktok.com/@funderlandindonesia'),
                icon: CachedNetworkImage(imageUrl: Gambar.tiktok, height: 22),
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
        CachedNetworkImage(imageUrl: Gambar.logo, height: 30),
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
              onPressed: () => _launchUrl('https://www.facebook.com/yourpage'),
              icon: const Icon(Icons.facebook, size: 28),
            ),
            HoverIconButton(
              onPressed: () => _launchUrl('https://www.instagram.com/yourpage'),
              icon: const Icon(Icons.camera_alt_outlined, size: 28),
            ),
            HoverIconButton(
              onPressed: () => _launchUrl('https://www.tiktok.com/@yourpage'),
              icon: CachedNetworkImage(imageUrl: Gambar.tiktok, height: 24),
            ),
          ],
        ),
      ],
    );
  }
}

// ============================================================
// HOVER ICON BUTTON (tetap)
// ============================================================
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
