import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/assets/gambar.dart';
import 'package:shimmer/shimmer.dart';
import 'package:funderland_indonesia/bloc/auth/auth_event.dart';
import 'package:funderland_indonesia/screens/auth/login.dart';
import 'package:funderland_indonesia/screens/customer_auth/customer_login.dart';
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_bloc.dart';
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_event.dart';
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_state.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
import 'package:funderland_indonesia/screens/home/home_page.dart';
import 'package:funderland_indonesia/screens/customer_dashboard.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'map_iframe_stub.dart' if (dart.library.html) 'map_iframe_web.dart';

// Widget utama yang mengatur layout responsif
class LandingPage extends StatefulWidget {
  const LandingPage({super.key});

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage> {
  @override
  void initState() {
    super.initState();
    // Check authentication status when landing page loads
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAuthStatus();
    });
  }

  void _checkAuthStatus() {
    final authState = context.read<AuthBloc>().state;
    final customerAuthState = context.read<CustomerAuthBloc>().state;

    // If admin/staff is authenticated, go to HomePage
    if (authState is AuthAuthenticated ||
        authState is AuthPasswordChangeSuccess ||
        authState is AuthPasswordChangeFailure) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (context) => const HomePage()),
      );
    }
    // If customer is authenticated, go to CustomerDashboard
    else if (customerAuthState is CustomerAuthAuthenticated) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (context) => const CustomerDashboard()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final GlobalKey homeKey = GlobalKey();
    final GlobalKey siapaKamiKey = GlobalKey();
    final GlobalKey pelayananKey = GlobalKey();
    final GlobalKey portfolioKey = GlobalKey();
    final GlobalKey persebaranKey = GlobalKey();
    final GlobalKey kontakKey = GlobalKey();

    void scrollToSection(GlobalKey key) {
      final context = key.currentContext;
      if (context != null) {
        Scrollable.ensureVisible(
          context,
          duration: const Duration(seconds: 1), // Durasi animasi scroll
          curve: Curves.easeInOut,
          alignment: 0.0, // Align to top of viewport
        );
      }
    }

    return BlocListener<CustomerAuthBloc, CustomerAuthState>(
      listener: (context, state) {
        if (state is CustomerAuthAuthenticated) {
          // Navigate to customer dashboard when customer logs in
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (context) => const CustomerDashboard()),
          );
        }
      },
      child: Scaffold(
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(60.0),
          // 3. Kirim fungsi dan keys ke AppBar
          child: CustomAppBar(
            onHomeTap: () => scrollToSection(homeKey),
            onAboutTap: () => scrollToSection(siapaKamiKey),
            onServicesTap: () => scrollToSection(pelayananKey),
            onPortofolio: () => scrollToSection(portfolioKey),
            onPersebaran: () => scrollToSection(persebaranKey),
            onContactTap: () => scrollToSection(kontakKey),
          ),
        ),
        drawer: MediaQuery.of(context).size.width < 800
            // 4. Kirim fungsi dan keys ke Drawer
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
              // 5. Pasang Key pada setiap widget section
              Home(key: homeKey),
              const SizedBox(height: 40),
              SiapaKami(key: siapaKamiKey),
              const SizedBox(height: 40),
              Pelayanan(key: pelayananKey),
              const SizedBox(height: 40),
              // Portfolio bisa dianggap satu section besar
              PortfolioSectionDinoLand(key: portfolioKey),
              const PortfolioSectionHelloFarm(),
              const PortfolioSectionSnowLand(),
              const PortfolioSectionTropicalZoo(),
              const PortfolioSectionJungleZoo(),
              const PortfolioSectionTropicalLand(),
              const PortfolioSectionDinoFriends(),
              const SizedBox(height: 40),
              PersebaranSection(key: persebaranKey),
              const SizedBox(height: 40),
              ContactSection(key: kontakKey),
              const FinalFooterSection(),
            ],
          ),
        ),
      ),
    );
  }
}

// 1. AppBar (Navigation Bar)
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

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    return AppBar(
      backgroundColor: Colors.white,
      elevation: 1,
      automaticallyImplyLeading: screenWidth < 800,
      iconTheme: const IconThemeData(color: Colors.black),
      titleSpacing: 0, // biar padding lebih presisi
      title: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 8.0),
        child: CachedNetworkImage(
          imageUrl: Gambar.logo,
          height: 30,
          placeholder: (context, url) => const SizedBox(
            width: 30,
            height: 30,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          errorWidget: (context, url, error) => const Icon(Icons.broken_image),
        ),
      ),
      centerTitle: screenWidth < 800 ? true : false,
      actions: screenWidth >= 800
          ? [
              Padding(
                padding: const EdgeInsets.only(
                  right: 24.0,
                ), // jarak dari tepi kanan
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
                      onPressed: () {
                        // Auto-login attempt before navigating to login page
                        context.read<AuthBloc>().add(AuthAppStarted());
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const LoginPage(),
                          ),
                        );
                      },
                    ),
                    _navButton(
                      'Beli Tiket',
                      onPressed: () {
                        // Auto-login attempt before navigating to login page
                        context.read<CustomerAuthBloc>().add(
                          CustomerAuthAppStarted(),
                        );
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const CustomerLoginPage(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ]
          : [],
    );
  }

  // Modifikasi _navButton untuk menerima onPressed
  Widget _navButton(String text, {required VoidCallback onPressed}) {
    return TextButton(
      onPressed: onPressed, // Gunakan fungsi yang dikirim
      child: Text(
        text,
        style: const TextStyle(color: Colors.black, fontSize: 16),
      ),
    );
  }
}

// Menu di dalam Drawer untuk tampilan mobile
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

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: BoxDecoration(color: Colors.white),
            // child: Image.network(Gambar.bg),
            child: CachedNetworkImage(
              imageUrl: Gambar.logo,
              placeholder: (context, url) => const SizedBox(
                width: 30,
                height: 30,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              errorWidget: (context, url, error) =>
                  const Icon(Icons.broken_image),
            ),
          ),
          // Hubungkan setiap ListTile dengan fungsi onTap yang sesuai
          ListTile(
            title: const Text('Home'),
            onTap: () {
              onHomeTap();
              Navigator.of(context).pop();
            },
          ),
          ListTile(
            title: const Text('About'),
            onTap: () {
              onAboutTap();
              Navigator.of(context).pop();
            },
          ),
          ListTile(
            title: const Text('Services'),
            onTap: () {
              onServicesTap();
              Navigator.of(context).pop();
            },
          ),
          ListTile(
            title: const Text('Portofolio'),
            onTap: () {
              onPortofolio();
              Navigator.of(context).pop();
            },
          ),
          ListTile(
            title: const Text('Persebaran'),
            onTap: () {
              onPersebaran();
              Navigator.of(context).pop();
            },
          ),
          ListTile(
            title: const Text('Contact'),
            onTap: () {
              onContactTap();
              Navigator.of(context).pop();
            },
          ),
          ListTile(
            title: const Text('Jual Tiket'),
            onTap: () {
              Navigator.of(context).pop();
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const LoginPage()),
              );
            },
          ),
          ListTile(
            title: const Text('Beli Tiket'),
            onTap: () {
              Navigator.of(context).pop();
              // Auto-login attempt before navigating to login page
              context.read<CustomerAuthBloc>().add(CustomerAuthAppStarted());
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const CustomerLoginPage(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

// 2. Hero Section (Bagian paling atas)
class Home extends StatelessWidget {
  const Home({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth > 800) {
          return _buildDesktopHome(context); // Tampilan Desktop
        } else {
          return _buildMobileHome(context); // Tampilan Mobile & Tablet
        }
      },
    );
  }

  // Hero untuk Desktop (Teks di kiri, gambar di kanan)
  Widget _buildDesktopHome(BuildContext context) {
    // Mendapatkan ukuran layar
    double h = MediaQuery.of(context).size.height;
    double w = MediaQuery.of(context).size.width;

    return Container(
      width: double.infinity,
      height: (w > 1024) ? h * 1 : h * 1,
      decoration: BoxDecoration(
        image: DecorationImage(
          image: CachedNetworkImageProvider(Gambar.bg),
          fit: BoxFit.cover,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Selamat Datang di',
              style: TextStyle(
                fontSize: (w > 1024) ? 48 : 28,
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              'FUNDERLAND\nINDONESIA',
              style: GoogleFonts.openSans(
                fontSize: (w > 1024) ? 80 : 28,
                color: Color(0xFF3B0A4C),
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              'Menghadirkan Hiburan Spektakuler untuk Semua',
              style: TextStyle(
                fontSize: (w > 1024) ? 18 : 18,
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Home untuk Mobile (Teks di atas, gambar di bawah)
  Widget _buildMobileHome(BuildContext context) {
    // Mendapatkan ukuran layar
    double h = MediaQuery.of(context).size.height;
    double w = MediaQuery.of(context).size.width;

    return Container(
      width: double.infinity,
      height: (w > 1024) ? h * 1 : h * 1,
      decoration: BoxDecoration(
        image: DecorationImage(
          image: CachedNetworkImageProvider(Gambar.bg),
          fit: BoxFit.cover,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Selamat Datang di',
              style: TextStyle(
                fontSize: (w > 1024) ? 48 : 28,
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              'FUNDERLAND\nINDONESIA',
              style: GoogleFonts.openSans(
                fontSize: (w > 1024) ? 80 : 40,
                color: Color(0xFF3B0A4C),
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              'Menghadirkan Hiburan Spektakuler untuk Semua',
              style: TextStyle(
                fontSize: (w > 1024) ? 18 : 12,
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

class BlobClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    // Path ini digambar menggunakan kurva bezier untuk menciptakan bentuk organik.
    // Anda bisa mengubah angka-angka di bawah ini untuk mendapatkan bentuk blob yang berbeda.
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

// 2. WIDGET PENGGANTI UNTUK FEATURE SECTION ANDA
class SiapaKami extends StatelessWidget {
  const SiapaKami({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Tentukan layout berdasarkan lebar layar
        bool isDesktop = constraints.maxWidth > 800;
        if (isDesktop) {
          return _buildDesktopLayout(context);
        } else {
          return _buildMobileLayout(context);
        }
      },
    );
  }

  // Layout untuk Desktop & Tablet (berdampingan)
  Widget _buildDesktopLayout(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 80, vertical: 60),
      color: Colors.white,
      child: Row(
        children: [
          Expanded(
            flex: 2, // Beri ruang lebih untuk teks
            child: _buildTextContent(context, CrossAxisAlignment.start),
          ),
          const SizedBox(width: 50),
          Expanded(
            flex: 3, // Beri ruang lebih untuk gambar
            child: _buildImageContent(context),
          ),
        ],
      ),
    );
  }

  // Layout untuk Mobile (bertumpuk)
  Widget _buildMobileLayout(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      color: Colors.white,
      child: Column(
        children: [
          _buildTextContent(context, CrossAxisAlignment.center),
          const SizedBox(height: 40),
          _buildImageContent(context),
        ],
      ),
    );
  }

  // Widget untuk konten teks (agar tidak duplikasi kode)
  Widget _buildTextContent(
    BuildContext context,
    CrossAxisAlignment crossAxisAlignment,
  ) {
    double w = MediaQuery.of(context).size.width;
    return Column(
      crossAxisAlignment: crossAxisAlignment,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          children: [
            Text(
              'Siapa ',
              style: GoogleFonts.openSans(
                fontSize: (w > 1024) ? 32 : 32,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF000887),
              ),
            ),
            Text(
              'Kami?',
              style: GoogleFonts.openSans(
                fontSize: (w > 1024) ? 32 : 32,
                fontWeight: FontWeight.bold,
                color: const Color(0xFFED51C2),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text(
          'Kami adalah perusahaan yang berdedikasi untuk menciptakan pengalaman bermain yang tak terlupakan bagi Anda dan keluarga. Dengan visi untuk menjadi pemimpin dalam industri hiburan dan rekreasi, kami menghadirkan taman bermain inovatif dan kreatif serta menyediakan berbagai showcase patung dan robot hewan untuk memeriahkan setiap event.',
          textAlign: crossAxisAlignment == CrossAxisAlignment.start
              ? TextAlign.start
              : TextAlign.center,
          style: TextStyle(
            fontSize: 16,
            height: 1.6, // Jarak antar baris
            // ignore: deprecated_member_use
            color: Colors.black.withOpacity(0.7),
          ),
        ),
      ],
    );
  }

  // Widget untuk konten gambar yang sudah dipotong
  Widget _buildImageContent(BuildContext context) {
    return ClipPath(
      clipper: BlobClipper(), // Menggunakan clipper yang sudah kita buat
      child: CachedNetworkImage(
        imageUrl: Gambar.tz8,
        height: 400,
        fit: BoxFit.cover,
        placeholder: (context, url) => const CircularProgressIndicator(),
        errorWidget: (context, url, error) =>
            const Icon(Icons.broken_image_outlined),
      ),
    );
  }
}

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
    return Container(
      width: 320,
      padding: const EdgeInsets.all(20),
      constraints: const BoxConstraints(minHeight: 300),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CachedNetworkImage(
            imageUrl: imagePath,
            height: 120,
            width: 120,
            placeholder: (context, url) => const CircularProgressIndicator(),
            errorWidget: (context, url, error) => const Icon(Icons.error),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: GoogleFonts.openSans(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: const Color(0xFFED51C2), // Warna pink
            ),
          ),
          const SizedBox(height: 12),
          // WIDGET EXPANDED SUDAH DIHAPUS DARI SINI
          Text(
            description,
            textAlign: TextAlign.center,
            style: GoogleFonts.openSans(
              fontSize: 14,
              color: Colors.white,
              height: 1.4, // Jarak antar baris
            ),
          ),
        ],
      ),
    );
  }
}

// CLASS UTAMA YANG DIPERBAIKI
class Pelayanan extends StatelessWidget {
  const Pelayanan({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth > 800) {
          return _buildDesktopPelayanan(context); // Tampilan Desktop
        } else {
          return _buildMobilePelayanan(context); // Tampilan Mobile & Tablet
        }
      },
    );
  }

  // Versi Desktop yang disempurnakan
  Widget _buildDesktopPelayanan(BuildContext context) {
    double w = MediaQuery.of(context).size.width;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        image: DecorationImage(
          image: CachedNetworkImageProvider(
            Gambar.bg2,
          ), // Pastikan path ini benar
          fit: BoxFit.cover,
        ),
      ),
      child: Padding(
        // Menggunakan padding yang lebih responsif
        padding: EdgeInsets.symmetric(
          horizontal: w * 0.08, // 8% dari lebar layar di sisi kiri dan kanan
          vertical: 80,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Bagian Judul (Tetap sama, sudah bagus)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Apa yang Kami ',
                  style: GoogleFonts.openSans(
                    fontSize: (w > 1024) ? 50 : 40,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                Text(
                  'Tawarkan?',
                  style: GoogleFonts.openSans(
                    fontSize: (w > 1024) ? 50 : 40,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFFED51C2),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              'Kami menawarkan beragam layanan untuk memenuhi kebutuhan hiburan\ndan rekreasi Anda',
              textAlign: TextAlign.center,
              style: GoogleFonts.openSans(
                fontSize: (w > 1024) ? 18 : 16,
                // ignore: deprecated_member_use
                color: Colors.white.withOpacity(0.9),
              ),
            ),
            const SizedBox(height: 80),

            // GridView yang disempurnakan
            GridView.count(
              crossAxisCount: 2, // 👈 Kunci utamanya di sini: 2 kolom
              crossAxisSpacing: 50,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              // 💡 TAMBAHAN: Mengatur rasio aspek kartu (lebar / tinggi)
              // Ini membuat kartu tidak terlalu tinggi dan lebih proporsional.
              childAspectRatio: 1.2,
              children: const [
                ServiceCard(
                  imagePath: Gambar.balon,
                  title: 'Event Yang Tak Terlupakan',
                  description:
                      'Kami ciptakan event spektakuler untuk setiap\nkesempatan, memastikan momen yang tak\nterlupakan untuk Anda.',
                ),
                ServiceCard(
                  imagePath: Gambar.wahana,
                  title: 'Taman Bermain Kreatif',
                  description:
                      'Temukan taman bermain kreatif kami, dilengkapi\ndengan permainan untuk segala usia dan minat.',
                ),
                ServiceCard(
                  imagePath: Gambar.dino,
                  title: 'Sensasi Showcase Beragam',
                  description:
                      'Telusuri showcase yang menakjubkan dengan replika\ndinosaurus, animatronik, dan interaksi hewan eksotis\nyang mendidik.',
                ),
                ServiceCard(
                  imagePath: Gambar.love,
                  title: 'Pelayanan Profesional',
                  description:
                      'Tim kami siap membantu merencanakan dan\nmelaksanakan setiap detail event Anda dengan\npelayanan ramah dan profesional.',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Versi Mobile yang diperbaiki
  Widget _buildMobilePelayanan(BuildContext context) {
    double w = MediaQuery.of(context).size.width;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 60),
      decoration: BoxDecoration(
        image: DecorationImage(
          image: AssetImage(Gambar.bg2), // Ganti dengan background yang sesuai
          fit: BoxFit.cover,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              Text(
                'Apa yang Kami',
                textAlign: TextAlign.center,
                style: GoogleFonts.openSans(
                  fontSize: (w > 1024) ? 60 : 40,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              Text(
                'Tawarkan?',
                textAlign: TextAlign.center,
                style: GoogleFonts.openSans(
                  fontSize: (w > 1024) ? 60 : 40,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFFED51C2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Kami menawarkan beragam layanan untuk memenuhi kebutuhan hiburan dan rekreasi Anda',
            textAlign: TextAlign.center,
            style: GoogleFonts.openSans(
              fontSize: (w > 1024) ? 16 : 14,
              // ignore: deprecated_member_use
              color: Colors.white.withOpacity(0.9),
            ),
          ),
          const SizedBox(height: 60),
          // Kartu disusun secara vertikal di mobile
          const ServiceCard(
            imagePath: Gambar.balon,
            title: 'Event Yang Tak Terlupakan',
            description:
                'Kami ciptakan event spektakuler untuk setiap kesempatan, memastikan momen yang tak terlupakan untuk Anda.',
          ),
          const SizedBox(height: 40),
          const ServiceCard(
            imagePath: Gambar.wahana,
            title: 'Taman Bermain Kreatif',
            description:
                'Temukan taman bermain kreatif kami, dilengkapi dengan permainan untuk segala usia dan minat.',
          ),
          const SizedBox(height: 40),
          const ServiceCard(
            imagePath: Gambar.dino,
            title: 'Sensasi Showcase Beragam',
            description:
                'Telusuri showcase yang menakjubkan dengan replika dinosaurus, animatronik, dan interaksi hewan eksotis yang mendidik.',
          ),
          const SizedBox(height: 40),
          const ServiceCard(
            imagePath: Gambar.love,
            title: 'Pelayanan Profesional',
            description:
                'Tim kami siap membantu merencanakan dan melaksanakan setiap detail event Anda dengan pelayanan ramah dan profesional.',
          ),
        ],
      ),
    );
  }
}

// Portofolio 1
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
    // 1. Dapatkan lebar layar untuk menentukan jumlah kolom
    final double screenWidth = MediaQuery.of(context).size.width;

    // 2. Tentukan jumlah kolom: 4 untuk desktop (> 800px), 2 untuk mobile
    final int crossAxisCount = screenWidth > 800 ? 4 : 2;

    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Judul, Deskripsi, dan Logo (tidak ada perubahan)
          RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              style: GoogleFonts.openSans(
                fontSize: 48,
                fontWeight: FontWeight.w800,
              ),
              children: const <TextSpan>[
                TextSpan(
                  text: 'Portofolio ',
                  style: TextStyle(color: Color(0xFFED51C2)), // Warna Pink
                ),
                TextSpan(
                  text: 'Kami',
                  style: TextStyle(color: Color(0xFF000887)), // Warna Biru
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Dengan detail dan kreativitas yang diperhatikan secara cermat, kami telah\nberhasil menyelenggarakan berbagai event di berbagai kota.',
            textAlign: TextAlign.center,
            style: GoogleFonts.openSans(
              fontSize: 16,
              color: Colors.black54,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 32),
          CachedNetworkImage(
            imageUrl: Gambar.dinoland,
            height: 130,
            placeholder: (context, url) => const CircularProgressIndicator(),
            errorWidget: (context, url, error) => const Icon(Icons.error),
          ),

          const SizedBox(height: 40),

          // 3. GridView yang sudah dimodifikasi
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: GridView.builder(
              itemCount: portfolioImages.length,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              // ❗ PERUBAHAN UTAMA DI SINI
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount:
                    crossAxisCount, // Menggunakan variabel yang sudah ditentukan
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio:
                    1.0, // Membuat item menjadi kotak (opsional, bisa disesuaikan)
              ),
              itemBuilder: (context, index) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(8.0),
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

// Portofolio 2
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
    // 1. Dapatkan lebar layar untuk menentukan jumlah kolom
    final double screenWidth = MediaQuery.of(context).size.width;

    // 2. Tentukan jumlah kolom: 4 untuk desktop (> 800px), 2 untuk mobile
    final int crossAxisCount = screenWidth > 800 ? 4 : 2;

    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: 32),
          CachedNetworkImage(
            imageUrl: Gambar.helloFarm,
            height: 130,
            placeholder: (context, url) => const CircularProgressIndicator(),
            errorWidget: (context, url, error) => const Icon(Icons.error),
          ),
          const SizedBox(height: 40),

          // 3. GridView yang sudah dimodifikasi
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: GridView.builder(
              itemCount: portfolioImages.length,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              // ❗ PERUBAHAN UTAMA DI SINI
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount:
                    crossAxisCount, // Menggunakan variabel yang sudah ditentukan
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio:
                    1.0, // Membuat item menjadi kotak (opsional, bisa disesuaikan)
              ),
              itemBuilder: (context, index) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(8.0),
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

// Portofolio 3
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
    // 1. Dapatkan lebar layar untuk menentukan jumlah kolom
    final double screenWidth = MediaQuery.of(context).size.width;

    // 2. Tentukan jumlah kolom: 4 untuk desktop (> 800px), 2 untuk mobile
    final int crossAxisCount = screenWidth > 800 ? 4 : 2;

    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: 32),
          CachedNetworkImage(
            imageUrl: Gambar.snowLand,
            height: 130,
            placeholder: (context, url) => const CircularProgressIndicator(),
            errorWidget: (context, url, error) => const Icon(Icons.error),
          ),
          const SizedBox(height: 40),

          // 3. GridView yang sudah dimodifikasi
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: GridView.builder(
              itemCount: portfolioImages.length,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              // ❗ PERUBAHAN UTAMA DI SINI
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount:
                    crossAxisCount, // Menggunakan variabel yang sudah ditentukan
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio:
                    1.0, // Membuat item menjadi kotak (opsional, bisa disesuaikan)
              ),
              itemBuilder: (context, index) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(8.0),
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

// Portofolio 4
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
    // 1. Dapatkan lebar layar untuk menentukan jumlah kolom
    final double screenWidth = MediaQuery.of(context).size.width;

    // 2. Tentukan jumlah kolom: 4 untuk desktop (> 800px), 2 untuk mobile
    final int crossAxisCount = screenWidth > 800 ? 4 : 2;

    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: 32),
          CachedNetworkImage(
            imageUrl: Gambar.tropicalZoo,
            height: 130,
            placeholder: (context, url) => const CircularProgressIndicator(),
            errorWidget: (context, url, error) => const Icon(Icons.error),
          ),
          const SizedBox(height: 40),

          // 3. GridView yang sudah dimodifikasi
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: GridView.builder(
              itemCount: portfolioImages.length,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              // ❗ PERUBAHAN UTAMA DI SINI
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount:
                    crossAxisCount, // Menggunakan variabel yang sudah ditentukan
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio:
                    1.0, // Membuat item menjadi kotak (opsional, bisa disesuaikan)
              ),
              itemBuilder: (context, index) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(8.0),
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

// Portofolio 5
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
    // 1. Dapatkan lebar layar untuk menentukan jumlah kolom
    final double screenWidth = MediaQuery.of(context).size.width;

    // 2. Tentukan jumlah kolom: 4 untuk desktop (> 800px), 2 untuk mobile
    final int crossAxisCount = screenWidth > 800 ? 4 : 2;

    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: 32),
          CachedNetworkImage(
            imageUrl: Gambar.jungleZoo,
            height: 130,
            placeholder: (context, url) => const CircularProgressIndicator(),
            errorWidget: (context, url, error) => const Icon(Icons.error),
          ),
          const SizedBox(height: 40),

          // 3. GridView yang sudah dimodifikasi
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: GridView.builder(
              itemCount: portfolioImages.length,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              // ❗ PERUBAHAN UTAMA DI SINI
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount:
                    crossAxisCount, // Menggunakan variabel yang sudah ditentukan
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio:
                    1.0, // Membuat item menjadi kotak (opsional, bisa disesuaikan)
              ),
              itemBuilder: (context, index) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(8.0),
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

// Portofolio 6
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
    // 1. Dapatkan lebar layar untuk menentukan jumlah kolom
    final double screenWidth = MediaQuery.of(context).size.width;

    // 2. Tentukan jumlah kolom: 4 untuk desktop (> 800px), 2 untuk mobile
    final int crossAxisCount = screenWidth > 800 ? 4 : 2;

    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: 32),
          CachedNetworkImage(
            imageUrl: Gambar.tropicalLand,
            height: 130,
            placeholder: (context, url) => const CircularProgressIndicator(),
            errorWidget: (context, url, error) => const Icon(Icons.error),
          ),
          const SizedBox(height: 40),

          // 3. GridView yang sudah dimodifikasi
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: GridView.builder(
              itemCount: portfolioImages.length,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              // ❗ PERUBAHAN UTAMA DI SINI
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount:
                    crossAxisCount, // Menggunakan variabel yang sudah ditentukan
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio:
                    1.0, // Membuat item menjadi kotak (opsional, bisa disesuaikan)
              ),
              itemBuilder: (context, index) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(8.0),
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

// Portofolio 7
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
    // 1. Dapatkan lebar layar untuk menentukan jumlah kolom
    final double screenWidth = MediaQuery.of(context).size.width;

    // 2. Tentukan jumlah kolom: 4 untuk desktop (> 800px), 2 untuk mobile
    final int crossAxisCount = screenWidth > 800 ? 4 : 2;

    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: 32),
          CachedNetworkImage(
            imageUrl: Gambar.dinoFriend,
            height: 130,
            placeholder: (context, url) => const CircularProgressIndicator(),
            errorWidget: (context, url, error) => const Icon(Icons.error),
          ),
          const SizedBox(height: 40),

          // 3. GridView yang sudah dimodifikasi
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: GridView.builder(
              itemCount: portfolioImages.length,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              // ❗ PERUBAHAN UTAMA DI SINI
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount:
                    crossAxisCount, // Menggunakan variabel yang sudah ditentukan
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio:
                    1.0, // Membuat item menjadi kotak (opsional, bisa disesuaikan)
              ),
              itemBuilder: (context, index) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(8.0),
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
    // Menggunakan LayoutBuilder untuk memilih tampilan
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth > 800) {
          return _buildDesktopLayout(context); // Tampilan untuk Desktop
        } else {
          return _buildMobileLayout(context); // Tampilan untuk Mobile
        }
      },
    );
  }

  // Metode build khusus untuk Desktop
  Widget _buildDesktopLayout(BuildContext context) {
    return Container(
      width: double.infinity,
      color: const Color(0xFF3B2F5C), // Warna latar belakang ungu tua
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 80),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: 'Persebaran ',
                  style: GoogleFonts.openSans(
                    fontSize: 48, // Ukuran font besar untuk desktop
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                TextSpan(
                  text: 'Event',
                  style: GoogleFonts.openSans(
                    fontSize: 48, // Ukuran font besar untuk desktop
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFFED51C2),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Berikut persebaran event yang sedang kami lakukan, tersebar di berbagai\nwilayah di Indonesia, dan akan terus berkembang.',
            textAlign: TextAlign.center,
            style: GoogleFonts.openSans(
              fontSize: 16,
              color: Colors.white70,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 60),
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
          Container(
            width: double.infinity,
            color: const Color(0xFF3B2F5C), // Warna latar belakang ungu tua
            padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 80),
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start, // Ratakan teks ke kiri
              children: eventData.entries.map((entry) {
                final String province = entry.key;
                final List<String> events = entry.value;

                // Widget untuk setiap grup provinsi
                return Padding(
                  padding: const EdgeInsets.only(
                    bottom: 32.0,
                  ), // Jarak antar provinsi
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Judul Provinsi
                      Text(
                        province,
                        style: GoogleFonts.openSans(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFED51C2), // Warna pink
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Daftar event di bawah provinsi
                      ...events.map((eventDescription) {
                        return Padding(
                          padding: const EdgeInsets.only(
                            bottom: 8.0,
                            left: 16.0,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '• ',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  eventDescription,
                                  style: GoogleFonts.openSans(
                                    fontSize: 16,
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

  // Metode build khusus untuk Mobile
  Widget _buildMobileLayout(BuildContext context) {
    return Container(
      width: double.infinity,
      color: const Color(0xFF3B2F5C),
      padding: const EdgeInsets.symmetric(
        horizontal: 24,
        vertical: 60,
      ), // Padding lebih kecil
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: 'Persebaran ',
                  style: GoogleFonts.openSans(
                    fontSize: 48, // Ukuran font besar untuk desktop
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                TextSpan(
                  text: 'Event',
                  style: GoogleFonts.openSans(
                    fontSize: 48, // Ukuran font besar untuk desktop
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFFED51C2),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Berikut persebaran event yang sedang kami lakukan, tersebar di berbagai wilayah di Indonesia, dan akan terus berkembang.',
            textAlign: TextAlign.center,
            style: GoogleFonts.openSans(
              fontSize: 14, // Font deskripsi lebih kecil
              color: Colors.white70,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 40),
          CachedNetworkImage(imageUrl: Gambar.peta, fit: BoxFit.contain),
          Container(
            width: double.infinity,
            color: const Color(0xFF3B2F5C), // Warna latar belakang ungu tua
            padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 80),
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start, // Ratakan teks ke kiri
              children: eventData.entries.map((entry) {
                final String province = entry.key;
                final List<String> events = entry.value;

                // Widget untuk setiap grup provinsi
                return Padding(
                  padding: const EdgeInsets.only(
                    bottom: 32.0,
                  ), // Jarak antar provinsi
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Judul Provinsi
                      Text(
                        province,
                        style: GoogleFonts.openSans(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFED51C2), // Warna pink
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Daftar event di bawah provinsi
                      ...events.map((eventDescription) {
                        return Padding(
                          padding: const EdgeInsets.only(
                            bottom: 8.0,
                            left: 16.0,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '• ',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  eventDescription,
                                  style: GoogleFonts.openSans(
                                    fontSize: 16,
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

    // Initialize WebViewController safely
    _initializeWebView();
  }

  Future<void> _initializeWebView() async {
    // Only initialize WebViewController for platforms that support it
    if (!kIsWeb && (Platform.isIOS || Platform.isAndroid)) {
      try {
        _controller = WebViewController();
        _controller!.setJavaScriptMode(JavaScriptMode.unrestricted);
        await _controller!.loadRequest(Uri.parse(_mapUrl));
      } catch (e) {
        // Handle WebView initialization error gracefully
        debugPrint('WebView initialization failed: $e');
        _controller = null;
      }
    }
  }

  // 🔹 Fungsi buka WhatsApp
  Future<void> _launchWhatsApp(BuildContext context) async {
    final url = Uri.parse('https://wa.me/6282181385877');
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tidak dapat membuka WhatsApp.')),
        );
      }
    }
  }

  // 🔹 Fungsi buka Google Maps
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

  // 🔹 Widget map adaptif berdasarkan platform
  Widget _buildMapWidget() {
    if (kIsWeb) {
      return MapIframe(mapUrl: _mapUrl);
    } else if (Platform.isIOS) {
      if (_controller != null) {
        return WebViewWidget(controller: _controller!);
      } else {
        // Show loading or fallback while WebView initializes
        return Container(
          color: Colors.grey[200],
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(
                  Colors.orange.shade600,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Memuat peta...',
                style: GoogleFonts.openSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey[700],
                ),
              ),
            ],
          ),
        );
      }
    } else if (Platform.isAndroid || Platform.isWindows) {
      // For Android and Windows, show a static map image instead of WebView
      // since Google Maps embed requires iframe which WebView doesn't support well on these platforms
      return Container(
        color: Colors.grey[200],
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.map, size: 48, color: Colors.grey[600]),
            const SizedBox(height: 16),
            Text(
              'Peta Lokasi',
              style: GoogleFonts.openSans(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.grey[700],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Rukan Golf Island, Jl. Pulau Maju Bersama No. 10 Blok H',
              textAlign: TextAlign.center,
              style: GoogleFonts.openSans(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Gunakan tombol "Lihat peta lebih besar" untuk membuka di Google Maps',
              textAlign: TextAlign.center,
              style: GoogleFonts.openSans(
                fontSize: 12,
                color: Colors.grey[500],
              ),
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
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isDesktop = constraints.maxWidth > 1000;
        final bool isTablet =
            constraints.maxWidth > 600 && constraints.maxWidth <= 1000;

        final double titleFontSize = isDesktop ? 48 : (isTablet ? 40 : 32);
        final double horizontalPadding = isDesktop ? 80 : (isTablet ? 40 : 24);
        final double verticalPadding = isDesktop ? 80 : 60;

        return Container(
          width: double.infinity,
          color: Colors.white,
          padding: EdgeInsets.symmetric(vertical: verticalPadding),
          child: Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Judul
                  RichText(
                    textAlign: TextAlign.center,
                    text: TextSpan(
                      style: GoogleFonts.openSans(
                        fontSize: titleFontSize,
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
                  const SizedBox(height: 24),

                  // Deskripsi
                  Text(
                    'Tertarik untuk bekerja sama dengan Kami? Anda bisa menghubungi kami\nmelalui tombol di bawah ini.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.openSans(
                      fontSize: 16,
                      color: Colors.black54,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Tombol WhatsApp
                  ElevatedButton(
                    onPressed: () => _launchWhatsApp(context),
                    style: ButtonStyle(
                      backgroundColor: WidgetStateProperty.resolveWith<Color>(
                        (Set<WidgetState> states) =>
                            states.contains(WidgetState.hovered)
                            ? const Color(0xFFED51C2)
                            : const Color(0xFF000887),
                      ),
                      foregroundColor: WidgetStateProperty.all(Colors.white),
                      padding: WidgetStateProperty.all(
                        const EdgeInsets.symmetric(
                          horizontal: 40,
                          vertical: 20,
                        ),
                      ),
                      shape: WidgetStateProperty.all(
                        RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                      ),
                      elevation: WidgetStateProperty.resolveWith<double>(
                        (Set<WidgetState> states) =>
                            states.contains(WidgetState.hovered) ? 10 : 4,
                      ),
                    ),
                    child: const Text(
                      'Hubungi via WhatsApp',
                      style: TextStyle(
                        fontSize: 18,
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Alamat kantor
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: RichText(
                      textAlign: TextAlign.center,
                      text: TextSpan(
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 16,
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
                  const SizedBox(height: 50),

                  // Peta
                  Container(
                    height: 400,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: _buildMapWidget(),
                    ),
                  ),

                  // Tombol buka peta
                  Padding(
                    padding: const EdgeInsets.only(top: 16.0),
                    child: ElevatedButton(
                      onPressed: () => _launchGoogleMaps(context),
                      style: ButtonStyle(
                        backgroundColor: WidgetStateProperty.resolveWith<Color>(
                          (Set<WidgetState> states) =>
                              states.contains(WidgetState.hovered)
                              ? const Color(0xFFED51C2)
                              : const Color(0xFF000887),
                        ),
                        foregroundColor: WidgetStateProperty.all(Colors.white),
                        padding: WidgetStateProperty.all(
                          const EdgeInsets.symmetric(
                            horizontal: 40,
                            vertical: 20,
                          ),
                        ),
                        shape: WidgetStateProperty.all(
                          RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(30),
                          ),
                        ),
                        elevation: WidgetStateProperty.resolveWith<double>(
                          (Set<WidgetState> states) =>
                              states.contains(WidgetState.hovered) ? 10 : 4,
                        ),
                      ),
                      child: Text(
                        'Lihat peta lebih besar',
                        style: GoogleFonts.openSans(
                          fontSize: 14,
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class FinalFooterSection extends StatelessWidget {
  const FinalFooterSection({super.key});

  // Fungsi helper untuk membuka URL (misal: media sosial)
  void _launchUrl(String urlString) async {
    final url = Uri.parse(urlString);
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      debugPrint('Could not launch $urlString');
    }
  }

  // ❗ WIDGET HELPER BARU untuk membuat baris kontak (ikon + teks)
  Widget _buildContactInfoRow(
    IconData icon,
    String text, {
    double fontSize = 16,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment
            .start, // Agar ikon sejajar dengan baris pertama teks
        children: [
          Icon(icon, color: Color(0xFF000887), size: 18),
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
    return LayoutBuilder(
      builder: (context, constraints) {
        bool isDesktop = constraints.maxWidth > 800;
        return Container(
          width: double.infinity,
          color: Colors.white,
          padding: EdgeInsets.symmetric(
            horizontal: isDesktop ? 80 : 32, // Sedikit disesuaikan
            vertical: 50,
          ),
          child: isDesktop
              ? _buildDesktopFooter(context)
              : _buildMobileFooter(context),
        );
      },
    );
  }

  // Layout Footer untuk Desktop yang diperbaiki
  Widget _buildDesktopFooter(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Kolom Kiri: Logo
        Shimmer.fromColors(
          baseColor: Colors.grey[300]!,
          highlightColor: Colors.grey[100]!,
          child: Container(height: 45, color: Colors.white),
        ),
        const SizedBox(width: 80),

        // Kolom Tengah: Marketing Office
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Marketing Office',
                style: GoogleFonts.openSans(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFED51C2),
                ),
              ),
              const SizedBox(height: 20),
              _buildContactInfoRow(
                Icons.location_on,
                'Rukan Golf Island, Jl. Pulau Maju Bersama No. 10 Blok H, Kec. Penjaringan, DKI Jakarta 14470',
              ),
              _buildContactInfoRow(Icons.phone, '+62 821-8138-5877'),
              _buildContactInfoRow(Icons.email, 'funderland.indo@gmail.com'),
            ],
          ),
        ),
        const SizedBox(width: 40),

        // Kolom Kanan: Ikon Media Sosial
        Row(
          children: [
            HoverIconButton(
              onPressed: () => _launchUrl('https://www.facebook.com/yourpage'),
              icon: const Icon(Icons.facebook, size: 30),
            ),
            HoverIconButton(
              onPressed: () => _launchUrl('https://www.instagram.com/yourpage'),
              icon: const Icon(Icons.camera_alt_outlined, size: 30),
            ),
            HoverIconButton(
              onPressed: () => _launchUrl('https://www.tiktok.com/@yourpage'),
              icon: CachedNetworkImage(imageUrl: Gambar.tiktok, height: 26),
            ),
          ],
        ),
      ],
    );
  }

  // Layout Footer untuk Mobile yang diperbaiki
  Widget _buildMobileFooter(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Shimmer.fromColors(
          baseColor: Colors.grey[300]!,
          highlightColor: Colors.grey[100]!,
          child: Container(height: 40, color: Colors.white),
        ),
        const SizedBox(height: 40),
        Text(
          'Marketing Office',
          textAlign: TextAlign.center,
          style: GoogleFonts.openSans(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: const Color(0xFFED51C2),
          ),
        ),
        const SizedBox(height: 20),
        _buildContactInfoRow(
          Icons.location_on,
          'Rukan Golf Island, Jl. Pulau Maju Bersama No. 10 Blok H, Kec. Penjaringan, DKI Jakarta 14470',
          fontSize: 14,
        ),
        _buildContactInfoRow(Icons.phone, '+62 821-8138-5877', fontSize: 14),
        _buildContactInfoRow(
          Icons.email,
          'funderland.indo@gmail.com',
          fontSize: 14,
        ),
        const SizedBox(height: 20),

        // Ikon Media Sosial (BAGIAN YANG DIPERBAIKI)
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            HoverIconButton(
              onPressed: () => _launchUrl('https://www.facebook.com/yourpage'),
              icon: const Icon(Icons.facebook, size: 28),
              // Properti defaultColor dan hoverColor dihapus
            ),
            HoverIconButton(
              onPressed: () => _launchUrl('https://www.instagram.com/yourpage'),
              icon: const Icon(Icons.camera_alt_outlined, size: 28),
              // Properti defaultColor dan hoverColor dihapus
            ),
            HoverIconButton(
              onPressed: () => _launchUrl('https://www.tiktok.com/@yourpage'),
              icon: CachedNetworkImage(imageUrl: Gambar.tiktok, height: 24),
              // Properti defaultColor dan hoverColor dihapus
            ),
          ],
        ),
      ],
    );
  }
}

// Kartu untuk setiap fitur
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
    this.defaultColor = const Color(0xFF000887), // biru tua
    this.hoverColor = const Color(0xFFED51C2), // pink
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
