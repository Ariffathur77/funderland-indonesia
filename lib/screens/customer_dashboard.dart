import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_bloc.dart';
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_event.dart';
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_state.dart';
import 'package:funderland_indonesia/models/event_management.dart';
import 'package:funderland_indonesia/screens/content/transaksi/customer_riwayat_penjualan_content.dart';
import 'package:funderland_indonesia/screens/content/transaksi/penjualan_tiket_content.dart';
import 'package:funderland_indonesia/screens/landing_page.dart';

class CustomerDashboard extends StatefulWidget {
  final int initialTab;
  final EventManagement? initialEvent;
  final int? pendingEventId; // ✅ TAMBAH
  const CustomerDashboard({
    super.key,
    this.initialTab = 0,
    this.initialEvent,
    this.pendingEventId,
  });

  @override
  State<CustomerDashboard> createState() => _CustomerDashboardState();
}

class _CustomerDashboardState extends State<CustomerDashboard> {
  late int _selectedIndex;
  DateTime? _lastPressedAt;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialTab; // ✅ inisialisasi di sini
  }

  List<Widget> _tabs() => [
    PenjualanTiketContent(
      initialEvent: widget.initialEvent,
      pendingEventId: widget.pendingEventId, // ✅ TAMBAH
    ),
    const CustomerRiwayatPenjualanContent(),
    const CustomerAccountPage(),
  ];

  void _onItemTapped(int index) {
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 1024;

    return BlocConsumer<CustomerAuthBloc, CustomerAuthState>(
      listener: (context, state) {
        if (state is CustomerAuthUnauthenticated) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const LandingPage()),
            (_) => false,
          );
        }
      },
      builder: (context, state) {
        // Guard: sebelum authenticated, jangan tampilkan tab yg fetch API
        if (state is CustomerAuthInitial || state is CustomerAuthLoading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (state is! CustomerAuthAuthenticated) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        return WillPopScope(
          onWillPop: () async {
            final now = DateTime.now();
            if (_lastPressedAt == null ||
                now.difference(_lastPressedAt!) > const Duration(seconds: 2)) {
              _lastPressedAt = now;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Tekan sekali lagi untuk keluar'),
                  duration: Duration(seconds: 2),
                ),
              );
              return false;
            }
            return true;
          },
          child: Scaffold(
            appBar: _selectedIndex < 2 && !isDesktop ? _buildAppBar() : null,
            body: _tabs().elementAt(_selectedIndex),
            bottomNavigationBar: BottomNavigationBar(
              items: const <BottomNavigationBarItem>[
                BottomNavigationBarItem(
                  icon: Icon(Icons.shopping_cart),
                  label: 'Beli Tiket',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.history),
                  label: 'Riwayat',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.account_circle),
                  label: 'Akun',
                ),
              ],
              currentIndex: _selectedIndex,
              selectedItemColor: Colors.blue,
              unselectedItemColor: Colors.grey,
              backgroundColor: Colors.white,
              elevation: 8,
              type: BottomNavigationBarType.fixed,
              onTap: _onItemTapped,
            ),
          ),
        );
      },
    );
  }

  AppBar _buildAppBar() {
    String title;
    switch (_selectedIndex) {
      case 0:
        title = 'Beli Tiket';
        break;
      case 1:
        title = 'Riwayat Pembelian';
        break;
      default:
        title = 'Customer Dashboard';
    }

    return AppBar(
      title: Text(title),
      backgroundColor: Colors.blue,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: true,
      automaticallyImplyLeading: false,
    );
  }
}

class CustomerAccountPage extends StatelessWidget {
  const CustomerAccountPage({super.key});

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 1024;

    return BlocListener<CustomerAuthBloc, CustomerAuthState>(
      listener: (context, state) {
        if (state is CustomerAuthUnauthenticated) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const LandingPage()),
            (_) => false,
          );
        }
      },
      child: Scaffold(
        appBar: !isDesktop
            ? AppBar(
                title: const Text('Akun Saya'),
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                elevation: 0,
              )
            : null,
        body: BlocBuilder<CustomerAuthBloc, CustomerAuthState>(
          builder: (context, state) {
            if (state is CustomerAuthAuthenticated) {
              final user = state.user;
              return SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 40,
                            backgroundColor: Colors.blue.shade100,
                            child: Text(
                              user.name.isNotEmpty
                                  ? user.name[0].toUpperCase()
                                  : '?',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Colors.blue.shade700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user.name,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  '@${user.username}',
                                  style: TextStyle(color: Colors.grey.shade600),
                                ),
                                Text(
                                  user.email ?? '',
                                  style: TextStyle(color: Colors.grey.shade600),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Informasi Akun',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildInfoCard(
                      icon: Icons.phone,
                      title: 'Nomor Telepon',
                      value: user.phone ?? '',
                    ),
                    _buildInfoCard(
                      icon: Icons.badge,
                      title: 'Role',
                      value: user.role.name,
                    ),
                    _buildInfoCard(
                      icon: Icons.verified_user,
                      title: 'Status Akun',
                      value: user.isActive ? 'Aktif' : 'Tidak Aktif',
                      valueColor: user.isActive ? Colors.green : Colors.red,
                    ),
                    const SizedBox(height: 32),
                    const Text(
                      'Pengaturan Akun',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildActionButton(
                      icon: Icons.lock_outline,
                      title: 'Ganti Password',
                      onTap: () {
                        showDialog(
                          context: context,
                          barrierDismissible: false,
                          builder: (_) => const _ChangePasswordDialog(),
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    _buildActionButton(
                      icon: Icons.logout,
                      title: 'Keluar',
                      onTap: () {
                        context.read<CustomerAuthBloc>().add(
                          CustomerLogoutRequested(),
                        );
                      },
                      isDestructive: true,
                    ),
                  ],
                ),
              );
            }

            return const Center(child: Text('Data pengguna tidak tersedia'));
          },
        ),
      ),
    );
  }

  Widget _buildInfoCard({
    required IconData icon,
    required String title,
    required String value,
    Color? valueColor,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(icon, color: Colors.blue),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                  ),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: valueColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(icon, color: isDestructive ? Colors.red : Colors.blue),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: isDestructive ? Colors.red : Colors.black,
                  ),
                ),
              ),
              const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _oldController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _showOld = false;
  bool _showNew = false;
  bool _showConfirm = false;

  bool _submitting = false;

  @override
  void dispose() {
    _oldController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _submitting = true);

    context.read<CustomerAuthBloc>().add(
      CustomerAuthChangePasswordRequested(
        oldPassword: _oldController.text.trim(),
        newPassword: _newController.text.trim(),
        confirmNewPassword: _confirmController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        if (mounted) setState(() => _submitting = false);
        return true;
      },
      child: AlertDialog(
        title: const Text('Ganti Password'),
        content: BlocListener<CustomerAuthBloc, CustomerAuthState>(
          listener: (context, state) {
            if (state is CustomerAuthPasswordChangeSuccess) {
              Navigator.pop(context);
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(state.message)));
            }

            if (state is CustomerAuthPasswordChangeFailure) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(state.error)));
            }
          },

          child: Form(
            key: _formKey,
            child: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: _oldController,
                    obscureText: !_showOld,
                    enabled: !_submitting,
                    decoration: InputDecoration(
                      labelText: 'Password Lama',
                      prefixIcon: const Icon(Icons.lock),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _showOld ? Icons.visibility_off : Icons.visibility,
                        ),
                        onPressed: _submitting
                            ? null
                            : () => setState(() => _showOld = !_showOld),
                      ),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Password lama wajib diisi';
                      }
                      if (v.trim().length < 6) {
                        return 'Minimal 6 karakter';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _newController,
                    obscureText: !_showNew,
                    enabled: !_submitting,
                    decoration: InputDecoration(
                      labelText: 'Password Baru',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _showNew ? Icons.visibility_off : Icons.visibility,
                        ),
                        onPressed: _submitting
                            ? null
                            : () => setState(() => _showNew = !_showNew),
                      ),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Password baru wajib diisi';
                      }
                      if (v.trim().length < 6) {
                        return 'Minimal 6 karakter';
                      }
                      if (v.trim() == _oldController.text.trim()) {
                        return 'Password baru tidak boleh sama dengan password lama';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _confirmController,
                    obscureText: !_showConfirm,
                    enabled: !_submitting,
                    decoration: InputDecoration(
                      labelText: 'Konfirmasi Password Baru',
                      prefixIcon: const Icon(Icons.verified_user_outlined),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _showConfirm
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                        onPressed: _submitting
                            ? null
                            : () =>
                                  setState(() => _showConfirm = !_showConfirm),
                      ),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Konfirmasi password wajib diisi';
                      }
                      if (v.trim() != _newController.text.trim()) {
                        return 'Konfirmasi tidak sama';
                      }
                      return null;
                    },
                    onFieldSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: 16),
                  if (_submitting) const LinearProgressIndicator(minHeight: 3),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              if (mounted) setState(() => _submitting = false);
              Navigator.pop(context);
            },
            child: const Text('Batal'),
          ),
          FilledButton.icon(
            onPressed: _submitting ? null : _submit,
            icon: const Icon(Icons.save),
            label: Text(_submitting ? 'Menyimpan...' : 'Simpan'),
          ),
        ],
      ),
    );
  }
}
