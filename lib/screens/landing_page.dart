import 'package:flutter/material.dart';
import 'package:funderland_indonesia/assets/gambar.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:webview_flutter/webview_flutter.dart';
import 'dart:ui_web' as ui_web;
// ignore: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:html' as html;

// Widget utama yang mengatur layout responsif
class LandingPage extends StatelessWidget {
  const LandingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // AppBar yang juga responsif
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(60.0),
        child: CustomAppBar(),
      ),
      // Drawer untuk menu di mobile
      drawer: MediaQuery.of(context).size.width < 800
          ? const DrawerMenu()
          : null,
      body: SingleChildScrollView(
        child: Column(
          children: const [
            Home(),
            SizedBox(height: 40),
            SiapaKami(),
            SizedBox(height: 40),
            Pelayanan(),
            SizedBox(height: 40),
            PortfolioSectionDinoLand(),
            PortfolioSectionHelloFarm(),
            PortfolioSectionSnowLand(),
            PortfolioSectionTropicalZoo(),
            PortfolioSectionJungleZoo(),
            PortfolioSectionTropicalLand(),
            PortfolioSectionDinoFriends(),
            SizedBox(height: 40),
            PersebaranSection(),
            SizedBox(height: 40),
            ContactSection(),
            FinalFooterSection(),
          ],
        ),
      ),
    );
  }
}

// 1. AppBar (Navigation Bar)
class CustomAppBar extends StatelessWidget {
  const CustomAppBar({super.key});

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    return AppBar(
      backgroundColor: Colors.white,
      elevation: 1,
      automaticallyImplyLeading:
          screenWidth < 800, // Tampilkan hamburger icon di mobile
      iconTheme: const IconThemeData(color: Colors.black),
      title: Image.asset(Gambar.bg, height: 30),
      actions: screenWidth >= 800
          ? [
              // Menu untuk Desktop & Tablet
              _navButton('Home'),
              _navButton('About'),
              _navButton('Services'),
              _navButton('Contact'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: ElevatedButton(
                  onPressed: () {},
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.deepPurple,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  child: const Text('Get Started'),
                ),
              ),
            ]
          : [], // Kosongkan di mobile karena menu ada di drawer
    );
  }

  Widget _navButton(String text) {
    return TextButton(
      onPressed: () {},
      child: Text(
        text,
        style: const TextStyle(color: Colors.black, fontSize: 16),
      ),
    );
  }
}

// Menu di dalam Drawer untuk tampilan mobile
class DrawerMenu extends StatelessWidget {
  const DrawerMenu({super.key});

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          const DrawerHeader(
            decoration: BoxDecoration(color: Colors.deepPurple),
            child: Text(
              'FUNDERLAND',
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          ListTile(title: const Text('Home'), onTap: () {}),
          ListTile(title: const Text('About'), onTap: () {}),
          ListTile(title: const Text('Services'), onTap: () {}),
          ListTile(title: const Text('Contact'), onTap: () {}),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: ElevatedButton(
              onPressed: () {},
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
              ),
              child: const Text('Get Started'),
            ),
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
          image: AssetImage(Gambar.bgLp),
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
          image: AssetImage(Gambar.bgLp),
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
      child: Image.asset(Gambar.gambar1, height: 400, fit: BoxFit.cover),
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
          Image.asset(imagePath, height: 120, width: 120),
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
          Expanded(
            child: Text(
              description,
              textAlign: TextAlign.center,
              style: GoogleFonts.openSans(
                fontSize: 14,
                color: Colors.white,
                height: 1.4, // Jarak antar baris
              ),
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
          image: AssetImage(Gambar.bgLp1), // Pastikan path ini benar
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
                  imagePath: Gambar.ic,
                  title: 'Event Yang Tak Terlupakan',
                  description:
                      'Kami ciptakan event spektakuler untuk setiap\nkesempatan, memastikan momen yang tak\nterlupakan untuk Anda.',
                ),
                ServiceCard(
                  imagePath: Gambar.ic1,
                  title: 'Taman Bermain Kreatif',
                  description:
                      'Temukan taman bermain kreatif kami, dilengkapi\ndengan permainan untuk segala usia dan minat.',
                ),
                ServiceCard(
                  imagePath: Gambar.ic2,
                  title: 'Sensasi Showcase Beragam',
                  description:
                      'Telusuri showcase yang menakjubkan dengan replika\ndinosaurus, animatronik, dan interaksi hewan eksotis\nyang mendidik.',
                ),
                ServiceCard(
                  imagePath: Gambar.ic3,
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
          image: AssetImage(
            Gambar.bgLp1,
          ), // Ganti dengan background yang sesuai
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
              color: Colors.white.withOpacity(0.9),
            ),
          ),
          const SizedBox(height: 60),
          // Kartu disusun secara vertikal di mobile
          const ServiceCard(
            imagePath: Gambar.ic,
            title: 'Event Yang Tak Terlupakan',
            description:
                'Kami ciptakan event spektakuler untuk setiap kesempatan, memastikan momen yang tak terlupakan untuk Anda.',
          ),
          const SizedBox(height: 40),
          const ServiceCard(
            imagePath: Gambar.ic1,
            title: 'Taman Bermain Kreatif',
            description:
                'Temukan taman bermain kreatif kami, dilengkapi dengan permainan untuk segala usia dan minat.',
          ),
          const SizedBox(height: 40),
          const ServiceCard(
            imagePath: Gambar.ic2,
            title: 'Sensasi Showcase Beragam',
            description:
                'Telusuri showcase yang menakjubkan dengan replika dinosaurus, animatronik, dan interaksi hewan eksotis yang mendidik.',
          ),
          const SizedBox(height: 40),
          const ServiceCard(
            imagePath: Gambar.ic3,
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
    Gambar.gambar3,
    Gambar.gambar4,
    Gambar.gambar5,
    Gambar.gambar6,
    Gambar.gambar7,
    Gambar.gambar8,
    Gambar.gambar9,
    Gambar.gambar10,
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
          Image.asset(
            Gambar.gambar2, // Ganti dengan path logo Anda
            height: 130,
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
                  child: Image.asset(portfolioImages[index], fit: BoxFit.cover),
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
    Gambar.gambar12,
    Gambar.gambar13,
    Gambar.gambar14,
    Gambar.gambar15,
    Gambar.gambar16,
    Gambar.gambar17,
    Gambar.gambar18,
    Gambar.gambar19,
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
          Image.asset(
            Gambar.gambar11, // Ganti dengan path logo Anda
            height: 130,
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
                  child: Image.asset(portfolioImages[index], fit: BoxFit.cover),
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
    Gambar.gambar21,
    Gambar.gambar22,
    Gambar.gambar23,
    Gambar.gambar24,
    Gambar.gambar25,
    Gambar.gambar26,
    Gambar.gambar27,
    Gambar.gambar28,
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
          Image.asset(
            Gambar.gambar20, // Ganti dengan path logo Anda
            height: 130,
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
                  child: Image.asset(portfolioImages[index], fit: BoxFit.cover),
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
    Gambar.gambar30,
    Gambar.gambar31,
    Gambar.gambar32,
    Gambar.gambar33,
    Gambar.gambar34,
    Gambar.gambar35,
    Gambar.gambar36,
    Gambar.gambar37,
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
          Image.asset(
            Gambar.gambar29, // Ganti dengan path logo Anda
            height: 130,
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
                  child: Image.asset(portfolioImages[index], fit: BoxFit.cover),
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
    Gambar.gambar39,
    Gambar.gambar40,
    Gambar.gambar41,
    Gambar.gambar42,
    Gambar.gambar43,
    Gambar.gambar44,
    Gambar.gambar45,
    Gambar.gambar46,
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
          Image.asset(
            Gambar.gambar38, // Ganti dengan path logo Anda
            height: 130,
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
                  child: Image.asset(portfolioImages[index], fit: BoxFit.cover),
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
    Gambar.gambar48,
    Gambar.gambar49,
    Gambar.gambar50,
    Gambar.gambar51,
    Gambar.gambar52,
    Gambar.gambar53,
    Gambar.gambar54,
    Gambar.gambar55,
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
          Image.asset(
            Gambar.gambar47, // Ganti dengan path logo Anda
            height: 130,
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
                  child: Image.asset(portfolioImages[index], fit: BoxFit.cover),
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
    Gambar.gambar57,
    Gambar.gambar58,
    Gambar.gambar59,
    Gambar.gambar60,
    Gambar.gambar61,
    Gambar.gambar62,
    Gambar.gambar63,
    Gambar.gambar64,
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
          Image.asset(
            Gambar.gambar56, // Ganti dengan path logo Anda
            height: 130,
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
                  child: Image.asset(portfolioImages[index], fit: BoxFit.cover),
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
          Image.asset(
            Gambar.gambar65Peta, // Pastikan path ini benar
            fit: BoxFit.contain,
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
          Image.asset(
            Gambar.gambar65Peta, // Pastikan path ini benar
            fit: BoxFit.contain,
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
}

class ContactSection extends StatefulWidget {
  const ContactSection({super.key});

  @override
  State<ContactSection> createState() => _ContactSectionState();
}

class _ContactSectionState extends State<ContactSection> {
  final String googleMapsEmbedUrl =
      "https://www.google.com/maps/embed?pb=!1m14!1m8!1m3!1d31738.633196269766!2d106.734474!3d-6.086281!3m2!1i1024!2i768!4f13.1!3m3!1m2!1s0x2e6a1ce0d0e5c85f%3A0xc60c3b36a3d513af!2sRukan%20Golf%20Island%2C%20Jl.%20Pulau%20Maju%20Bersama%20No.10%2C%20Kecamatan%20Penjaringan%2C%20Daerah%20Khusus%20Ibukota%20Jakarta%2014470%2C%20Indonesia!5e0!3m2!1sid!2sus!4v1760572425993!5m2!1sid!2sus";

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      // Register the view factory for Google Maps iframe
      ui_web.platformViewRegistry.registerViewFactory('google-maps-iframe', (
        int viewId,
      ) {
        final iframe = html.IFrameElement()
          ..src = googleMapsEmbedUrl
          ..style.border = 'none'
          ..style.width = '100%'
          ..style.height = '100%'
          ..allowFullscreen = true
          ..setAttribute('loading', 'lazy')
          ..setAttribute('referrerpolicy', 'no-referrer-when-downgrade');
        return iframe;
      });
    }
  }

  Future<void> _launchWhatsApp(BuildContext context) async {
    final url = Uri.parse('https://wa.me/+6281234567890');
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tidak dapat membuka WhatsApp.')),
        );
      }
    }
  }

  Future<void> _launchGoogleMaps(BuildContext context) async {
    final url = Uri.parse(
      "https://www.google.com/maps/place/Rukan+Golf+Island,+Jl.+Pulau+Maju+Bersama+No.10,+Kecamatan+Penjaringan,+DKI+Jakarta+14470",
    );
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
      // 🌐 Tampilkan iframe di Web menggunakan HtmlElementView
      const String viewType = 'google-maps-iframe';
      return const HtmlElementView(viewType: viewType);
    } else {
      // 📱 Gunakan WebView di mobile/desktop
      final controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..loadRequest(Uri.parse(googleMapsEmbedUrl));
      return WebViewWidget(controller: controller);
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
                  // 🌈 Judul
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

                  // 📝 Deskripsi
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

                  // 💬 Tombol WhatsApp
                  ElevatedButton(
                    onPressed: () => _launchWhatsApp(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF000887),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 40,
                        vertical: 20,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                    ),
                    child: const Text(
                      'Hubungi via WhatsApp',
                      style: TextStyle(fontSize: 18, color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // 📍 Alamat kantor
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: RichText(
                      textAlign: TextAlign.center,
                      text: TextSpan(
                        children: [
                          const TextSpan(
                            text:
                                'Atau bisa datang ke Marketing Office kami pada alamat\n',
                            style: TextStyle(
                              color: Colors.black,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          TextSpan(
                            text:
                                'Rukan Golf Island, Jl. Pulau Maju Bersama No. 10 Blok H, Kec. Penjaringan, DKI\nJakarta 14470',
                            style: GoogleFonts.openSans(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF000887),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 50),

                  // 🗺️ Peta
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

                  // 🔗 Link buka Google Maps
                  Padding(
                    padding: const EdgeInsets.only(top: 16.0),
                    child: TextButton(
                      onPressed: () => _launchGoogleMaps(context),
                      child: Text(
                        'Lihat peta lebih besar',
                        style: GoogleFonts.openSans(
                          fontSize: 14,
                          color: Colors.blueAccent,
                          decoration: TextDecoration.underline,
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
        Image.asset(Gambar.bg, height: 45),
        const SizedBox(width: 80),

        // Kolom Tengah: Marketing Office (diperbaiki)
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Marketing Office',
                style: GoogleFonts.openSans(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFED51C2), // ❗ FIX: Warna diubah ke pink
                ),
              ),
              const SizedBox(height: 20),
              // Menggunakan widget helper baru
              _buildContactInfoRow(
                Icons.location_on, // ❗ FIX: Ikon lokasi ditambahkan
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
            IconButton(
              onPressed: () => _launchUrl('https://www.facebook.com/yourpage'),
              icon: const Icon(
                Icons.facebook,
                color: Color(0xFF000887),
                size: 30,
              ),
            ),
            IconButton(
              onPressed: () => _launchUrl('https://www.instagram.com/yourpage'),
              icon: const Icon(
                Icons.camera_alt_outlined,
                color: Color(0xFF000887),
                size: 30,
              ),
            ), // Ganti dengan ikon IG
            IconButton(
              onPressed: () => _launchUrl('https://www.tiktok.com/@yourpage'),
              icon: Image.asset(
                Gambar.tiktok,
                height: 26,
                color: Color(0xFF000887),
              ),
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
        Image.asset(Gambar.bg, height: 40),
        const SizedBox(height: 40),
        Text(
          'Marketing Office',
          textAlign: TextAlign.center,
          style: GoogleFonts.openSans(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: const Color(0xFFED51C2), // ❗ FIX: Warna diubah ke pink
          ),
        ),
        const SizedBox(height: 20),

        // Menggunakan widget helper baru
        _buildContactInfoRow(
          Icons.location_on, // ❗ FIX: Ikon lokasi ditambahkan
          'Rukan Golf Island, Jl. Pulau Maju Bersama No. 10 Blok H, Kec. Penjaringan, DKI Jakarta 14470',
          fontSize: 14, // Ukuran font lebih kecil untuk mobile
        ),
        _buildContactInfoRow(Icons.phone, '+62 821-8138-5877', fontSize: 14),
        _buildContactInfoRow(
          Icons.email,
          'funderland.indo@gmail.com',
          fontSize: 14,
        ),
        const SizedBox(height: 20),

        // Ikon Media Sosial
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              onPressed: () => _launchUrl('https://www.facebook.com/yourpage'),
              icon: const Icon(Icons.facebook, color: Colors.white, size: 28),
            ),
            IconButton(
              onPressed: () => _launchUrl('https://www.instagram.com/yourpage'),
              icon: const Icon(
                Icons.camera_alt_outlined,
                color: Colors.white,
                size: 28,
              ),
            ),
            IconButton(
              onPressed: () => _launchUrl('https://www.tiktok.com/@yourpage'),
              icon: Image.asset(Gambar.tiktok, height: 24, color: Colors.white),
            ),
          ],
        ),
      ],
    );
  }
}

// Kartu untuk setiap fitur
class FeatureCard extends StatelessWidget {
  final IconData icon;
  final String title;
  const FeatureCard({Key? key, required this.icon, required this.title})
    : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 300,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 5,
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(icon, size: 50, color: Colors.deepPurple),
          const SizedBox(height: 20),
          Text(
            title,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          const Text(
            'Lorem ipsum dolor sit amet, consectetur adipiscing elit.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// 4. Footer
class Footer extends StatelessWidget {
  const Footer({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      color: Colors.black,
      child: Center(
        child: Column(
          children: [
            const Text(
              'FUNDERLAND',
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _socialIcon(Icons.facebook),
                _socialIcon(Icons.g_mobiledata), // Placeholder for Google
                _socialIcon(
                  Icons.camera_alt_outlined,
                ), // Placeholder for Instagram
              ],
            ),
            const SizedBox(height: 20),
            const Text(
              '© 2025 Funderland. All rights reserved.',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget _socialIcon(IconData icon) {
    return IconButton(
      icon: Icon(icon, color: Colors.white),
      onPressed: () {},
      splashRadius: 20,
    );
  }
}
