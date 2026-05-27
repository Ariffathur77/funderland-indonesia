import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/models/event_management.dart';
import 'package:funderland_indonesia/screens/customer_auth/customer_login.dart';
import 'package:funderland_indonesia/services/ticketPrintAPI.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:universal_html/html.dart' as html;

import 'package:funderland_indonesia/api/api_client.dart';

// Screens
import 'package:funderland_indonesia/screens/home/home_page.dart';
import 'package:funderland_indonesia/screens/customer_dashboard.dart';
import 'package:funderland_indonesia/screens/landing_page.dart';

// Assets (precache)
import 'package:funderland_indonesia/assets/gambar.dart';
import 'package:cached_network_image/cached_network_image.dart';

// Repositories
import 'package:funderland_indonesia/repositories/auth_repository.dart';
import 'package:funderland_indonesia/repositories/customer_auth_repository.dart';
import 'package:funderland_indonesia/repositories/booking_repository.dart';
import 'package:funderland_indonesia/repositories/dashboard_repository.dart';
import 'package:funderland_indonesia/repositories/device_repository.dart';
import 'package:funderland_indonesia/repositories/event_category_repository.dart';
import 'package:funderland_indonesia/repositories/event_location_repository.dart';
import 'package:funderland_indonesia/repositories/event_management_repository.dart';
import 'package:funderland_indonesia/repositories/role_repository.dart';
import 'package:funderland_indonesia/repositories/user_repository.dart';
import 'package:funderland_indonesia/repositories/printer_repository.dart';
import 'package:funderland_indonesia/repositories/reports_repository.dart';

import 'package:funderland_indonesia/repositories/printer_prefs_repository.dart';
import 'package:funderland_indonesia/services/qr_print_service.dart';

// NEW: printnode repo + printing dio
import 'package:funderland_indonesia/repositories/printing_dio.dart';
import 'package:funderland_indonesia/repositories/printnode_repository.dart';

// Blocs
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_event.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';

import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_bloc.dart';
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_event.dart';
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_state.dart';

import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/booking/booking_bloc.dart';
import 'package:funderland_indonesia/bloc/dashboard/dashboard_bloc.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/device/device_bloc.dart';
import 'package:funderland_indonesia/bloc/event_category/event_category_bloc.dart';
import 'package:funderland_indonesia/bloc/event_location/event_location_bloc.dart';
import 'package:funderland_indonesia/bloc/event_management/event_management_bloc.dart';
import 'package:funderland_indonesia/bloc/roles/role_management_bloc.dart';
import 'package:funderland_indonesia/bloc/user_management/user_management_bloc.dart';

// Printer Bloc (baru)
import 'package:funderland_indonesia/bloc/printer/printer_bloc.dart';

// PrintNode Bloc (untuk localhost:9110/8000)
import 'package:funderland_indonesia/bloc/print/print_bloc.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  GoogleFonts.config.allowRuntimeFetching = true;
  await initializeDateFormatting('id_ID', null);

  tz.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));

  final printingDio = await PrintingDioFactory.create(debug: true);

  runApp(AppBootstrap(printingDio: printingDio));
}

class AppBootstrap extends StatelessWidget {
  final Dio printingDio;
  const AppBootstrap({super.key, required this.printingDio});

  Dio _buildApiDio({required String baseUrl}) {
    final d = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 20),
        sendTimeout: const Duration(seconds: 20),
        headers: const {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },

        // biar Dio gak lempar exception otomatis (optional, tapi enak)
        validateStatus: (code) => code != null && code >= 200 && code < 500,
      ),
    );

    d.interceptors.add(
      InterceptorsWrapper(
        onRequest: (o, h) async {
          final prefs = await SharedPreferences.getInstance();

          // ambil token admin dulu, kalau kosong fallback customer
          var token = (prefs.getString('auth_token') ?? '').trim();
          if (token.isEmpty) {
            token = (prefs.getString('customer_auth_token') ?? '').trim();
          }

          if (token.isNotEmpty) {
            // normalize: kalau token sudah "Bearer xxx" jangan double
            final normalized = token.toLowerCase().startsWith('bearer ')
                ? token.substring(7).trim()
                : token;

            o.headers['Authorization'] = 'Bearer $normalized';
          }

          // LOG
          // ignore: avoid_print
          print(
            '[PrintnodeDio] REQ ${o.method} ${o.baseUrl}${o.path} auth=${token.isNotEmpty}',
          );
          h.next(o);
        },
        onResponse: (r, h) {
          // ignore: avoid_print
          print('[PrintnodeDio] RESP ${r.statusCode} ${r.requestOptions.path}');
          if ((r.statusCode ?? 0) >= 400) {
            // ignore: avoid_print
            print('[PrintnodeDio] BODY ${r.data}');
          }
          h.next(r);
        },
        onError: (e, h) {
          // ignore: avoid_print
          print('[PrintnodeDio] ERR ${e.response?.statusCode} ${e.message}');
          h.next(e);
        },
      ),
    );

    return d;
  }

  @override
  Widget build(BuildContext context) {
    return RepositoryProvider<ApiClient>(
      create: (_) => ApiClient(debug: true),
      child: Builder(
        builder: (context) {
          final apiClient = context.read<ApiClient>();

          // ✅ bikin Dio khusus untuk PrintnodeRepository pakai baseUrl ApiClient
          final printnodeDio = _buildApiDio(baseUrl: apiClient.baseUrl);

          return MultiRepositoryProvider(
            providers: [
              RepositoryProvider<AuthRepository>(
                create: (_) => AuthRepository(apiClient: apiClient),
              ),
              RepositoryProvider<CustomerAuthRepository>(
                create: (_) => CustomerAuthRepository(apiClient: apiClient),
              ),
              RepositoryProvider<RoleRepository>(
                create: (_) => RoleRepository(apiClient: apiClient),
              ),
              RepositoryProvider<EventCategoryRepository>(
                create: (_) => EventCategoryRepository(apiClient: apiClient),
              ),
              RepositoryProvider<EventLocationRepository>(
                create: (_) => EventLocationRepository(apiClient: apiClient),
              ),
              RepositoryProvider<EventManagementRepository>(
                create: (_) => EventManagementRepository(apiClient: apiClient),
              ),
              RepositoryProvider<DashboardRepository>(
                create: (_) => DashboardRepository(apiClient: apiClient),
              ),
              RepositoryProvider<BookingRepository>(
                create: (_) => BookingRepository(apiClient: apiClient),
              ),
              RepositoryProvider<DeviceRepository>(
                create: (_) => DeviceRepository(apiClient: apiClient),
              ),
              RepositoryProvider<UserRepository>(
                create: (_) => UserRepository(apiClient: apiClient),
              ),

              // ✅ PrintnodeRepository (patokan backend)
              RepositoryProvider<PrintnodeRepository>(
                create: (_) => PrintnodeRepository(printnodeDio),
              ),

              RepositoryProvider<TicketPrintApi>(
                create: (_) => TicketPrintApi(printnodeDio),
              ),

              // lainnya
              RepositoryProvider<PrinterRepository>(
                create: (_) => PrinterRepository(apiClient: apiClient),
              ),
              RepositoryProvider<PrinterPrefsRepository>(
                create: (_) => PrinterPrefsRepository(),
              ),
              RepositoryProvider<QrPrintService>(
                create: (_) => QrPrintService(),
              ),
              RepositoryProvider<ReportsRepository>(
                create: (_) => ReportsRepository(api: apiClient),
              ),

              // kalau masih dipakai modul lain
              RepositoryProvider<Dio>.value(value: printingDio),
            ],
            child: MultiBlocProvider(
              providers: [
                BlocProvider<AuthBloc>(
                  create: (context) =>
                      AuthBloc(authRepository: context.read<AuthRepository>()),
                ),
                BlocProvider<CustomerAuthBloc>(
                  create: (context) => CustomerAuthBloc(
                    customerAuthRepository: context
                        .read<CustomerAuthRepository>(),
                  ),
                ),
                BlocProvider<CustomerSalesHistoryBloc>(
                  create: (context) => CustomerSalesHistoryBloc(
                    customerAuthRepository: context
                        .read<CustomerAuthRepository>(),
                  ),
                ),
                BlocProvider<RoleManagementBloc>(
                  create: (context) => RoleManagementBloc(
                    roleRepository: context.read<RoleRepository>(),
                  ),
                ),
                BlocProvider<DashboardBloc>(
                  create: (context) => DashboardBloc(
                    dashboardRepository: context.read<DashboardRepository>(),
                  ),
                ),
                BlocProvider<BookingBloc>(
                  create: (context) => BookingBloc(
                    bookingRepository: context.read<BookingRepository>(),
                  ),
                ),
                BlocProvider<DeviceBloc>(
                  create: (context) =>
                      DeviceBloc(repository: context.read<DeviceRepository>()),
                ),
                BlocProvider<CategoryBloc>(
                  create: (context) => CategoryBloc(
                    repository: context.read<EventCategoryRepository>(),
                  ),
                ),
                BlocProvider<EventLocationBloc>(
                  create: (context) => EventLocationBloc(
                    repository: context.read<EventLocationRepository>(),
                  ),
                ),
                BlocProvider<EventManagementBloc>(
                  create: (context) => EventManagementBloc(
                    repository: context.read<EventManagementRepository>(),
                  ),
                ),
                BlocProvider<UserManagementBloc>(
                  create: (context) => UserManagementBloc(
                    userRepository: context.read<UserRepository>(),
                  ),
                ),
                BlocProvider<SalesHistoryBloc>(
                  create: (context) => SalesHistoryBloc(
                    bookingRepository: context.read<BookingRepository>(),
                  ),
                ),

                // ✅ PrinterBloc pakai PrintnodeRepository
                BlocProvider<PrinterBloc>(
                  create: (context) =>
                      PrinterBloc(repo: context.read<PrintnodeRepository>()),
                ),

                // ✅ PrintBloc untuk PrintNode API (localhost:9110/8000)
                BlocProvider<PrintBloc>(create: (context) => PrintBloc()),
              ],
              child: const MyApp(),
            ),
          );
        },
      ),
    );
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  static final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navKey,
      debugShowCheckedModeBanner: false,
      title: 'Funderland Indonesia',
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.orange,
        textTheme: GoogleFonts.poppinsTextTheme(),
      ),
      home: const AppSplashScreen(),
    );
  }
}

/// ============================================================
/// SPLASH SCREEN -> restore auth 1x -> redirect
/// ============================================================
class AppSplashScreen extends StatefulWidget {
  final Duration minimumDuration;

  const AppSplashScreen({
    super.key,
    this.minimumDuration = const Duration(milliseconds: 1100),
  });

  @override
  State<AppSplashScreen> createState() => _AppSplashScreenState();
}

class _AppSplashScreenState extends State<AppSplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _fade;
  late final Animation<double> _scale;
  int? _pendingEventId;

  EventManagement? _makeEventPlaceholder(int? id) =>
      null; // handled di LandingPage

  bool _navigated = false;

  @override
  void initState() {
    super.initState();

    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _fade = CurvedAnimation(parent: _c, curve: Curves.easeOut);
    _scale = Tween<double>(
      begin: 0.92,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _c, curve: Curves.easeOutBack));

    _c.forward();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bootstrap();
    });
  }

  bool _isStaffDecision(AuthState s) =>
      s is AuthAuthenticated ||
      s is AuthUnauthenticated ||
      s is AuthFailure ||
      s is AuthPasswordChangeSuccess ||
      s is AuthPasswordChangeFailure;

  bool _isCustomerDecision(CustomerAuthState s) =>
      s is CustomerAuthAuthenticated ||
      s is CustomerAuthUnauthenticated ||
      s is CustomerAuthFailure ||
      s is CustomerAuthWarm ||
      s is CustomerAuthPasswordChangeSuccess ||
      s is CustomerAuthPasswordChangeFailure;

  bool _isStaffLoggedIn(AuthState s) =>
      s is AuthAuthenticated ||
      s is AuthPasswordChangeSuccess ||
      s is AuthPasswordChangeFailure;

  bool _isCustomerLoggedIn(CustomerAuthState s) =>
      s is CustomerAuthAuthenticated || s is CustomerAuthWarm;

  Future<void> _bootstrap() async {
    if (!mounted) return;

    context.read<AuthBloc>().add(AuthAppStarted());
    context.read<CustomerAuthBloc>().add(CustomerAuthAppStarted());

    await Future.wait([
      Future.delayed(widget.minimumDuration),
      // ✅ HAPUS precache gambar di awal - lazy load saja
      // _precacheLandingImages(),
      _waitUntilAuthDecided(
        timeout: const Duration(seconds: 3),
      ), // ✅ reduced from 6s to 3s
    ]);

    _goNext();
  }

  Future<void> _waitUntilAuthDecided({required Duration timeout}) async {
    final staffBloc = context.read<AuthBloc>();
    final custBloc = context.read<CustomerAuthBloc>();

    final sw = Stopwatch()..start();
    while (mounted) {
      final staffDone = _isStaffDecision(staffBloc.state);
      final custDone = _isCustomerDecision(custBloc.state);

      if (staffDone && custDone) return;
      if (sw.elapsed > timeout) return;

      await Future.delayed(const Duration(milliseconds: 80));
    }
  }

  void _goNext() async {
    if (_navigated || !mounted) return;

    final staff = context.read<AuthBloc>().state;
    final cust = context.read<CustomerAuthBloc>().state;

    int? pendingEventId;

    if (kIsWeb) {
      try {
        final token = html.window.sessionStorage['pending_booking_token'];
        if (token != null && token.isNotEmpty) {
          html.window.sessionStorage.remove('pending_booking_token');

          // ✅ Pakai ApiClient langsung — baseUrl sudah benar
          final apiClient = context.read<ApiClient>();
          try {
            final resp = await apiClient.get(
              '/events/resolve-token',
              queryParameters: {'t': token},
            );
            if (resp is Map) {
              final data = resp['data'];
              if (data is Map) {
                pendingEventId = data['event_id'] as int?;
              }
            }
          } catch (e) {
            print('[QR] resolve-token error: $e');
          }
        }

        // fallback: event_id langsung
        if (pendingEventId == null) {
          final stored = html.window.sessionStorage['pending_event_id'];
          if (stored != null && stored.isNotEmpty) {
            pendingEventId = int.tryParse(stored);
            html.window.sessionStorage.remove('pending_event_id');
          }
        }
      } catch (e) {
        final raw = Uri.base.queryParameters['event_id'];
        if (raw != null) pendingEventId = int.tryParse(raw);
      }
    }
    Widget next;

    if (_isStaffLoggedIn(staff)) {
      next = const HomePage();
    } else if (_isCustomerLoggedIn(cust)) {
      // ✅ Customer sudah login — langsung ke dashboard, pendingEventId akan auto-buka dialog
      next = CustomerDashboard(initialTab: 0, pendingEventId: pendingEventId);
    } else {
      // ✅ Belum login — kalau ada event, bawa ke login dulu dengan redirectEventId
      if (pendingEventId != null) {
        next = CustomerLoginPage(redirectEventId: pendingEventId);
      } else {
        next = LandingPage(pendingEventId: null);
      }
    }

    _navigated = true;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => next,
        transitionDuration: const Duration(milliseconds: 250),
        transitionsBuilder: (_, animation, __, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const bgTop = Color(0xFFF05C8E);
    const bgMid = Color(0xFFE65692);
    const bgBottom = Color(0xFF7C2E8F);

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [bgTop, bgMid, bgBottom],
            stops: [0.0, 0.45, 1.0],
          ),
        ),
        child: Center(
          child: FadeTransition(
            opacity: _fade,
            child: ScaleTransition(
              scale: _scale,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Logo Card (lebih ringan biar cocok)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: SizedBox(
                      height: 60,
                      width: 200,
                      child: Image(
                        image: CachedNetworkImageProvider(Gambar.logo),
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  const SizedBox(
                    height: 30,
                    width: 30,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  ),

                  const SizedBox(height: 16),

                  Text(
                    'Menyiapkan Funderland...',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withOpacity(0.95),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
