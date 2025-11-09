import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shimmer/shimmer.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
import 'package:funderland_indonesia/bloc/booking/booking_bloc.dart';
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_bloc.dart';
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_state.dart';
import 'package:funderland_indonesia/models/booking.dart';
import 'package:funderland_indonesia/models/event_management.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class BookingForm extends StatefulWidget {
  final EventManagement event;
  const BookingForm({super.key, required this.event});

  @override
  State<BookingForm> createState() => _BookingFormState();
}

class _BookingFormState extends State<BookingForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _phoneController;

  int _ticketQuantity = 1;
  int _companionQuantity = 0;
  DateTime _selectedDate = DateTime.now();
  int _totalPrice = 0;

  @override
  void initState() {
    super.initState();

    // Try to get phone number from customer auth first, then admin auth
    String? initialPhoneNumber = '';

    // Check customer auth first
    try {
      final customerAuthState = context.read<CustomerAuthBloc>().state;
      if (customerAuthState is CustomerAuthAuthenticated) {
        initialPhoneNumber = customerAuthState.user.phone;
      }
    } catch (e) {
      // Customer auth not available, try admin auth
      try {
        final authState = context.read<AuthBloc>().state;
        if (authState is AuthAuthenticated) {
          initialPhoneNumber = authState.user.phone;
        }
      } catch (e) {
        // Neither auth available, use empty string
        initialPhoneNumber = '';
      }
    }

    _phoneController = TextEditingController(text: initialPhoneNumber);

    if (DateTime.now().isBefore(widget.event.startDate)) {
      _selectedDate = widget.event.startDate;
    }
    _calculateTotalPrice();
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  void _calculateTotalPrice() {
    // Check if selected date is weekend
    bool isWeekend =
        _selectedDate.weekday == 6 ||
        _selectedDate.weekday == 7; // Saturday = 6, Sunday = 7

    // Use weekend prices if it's weekend, otherwise use weekday prices
    final ticketPrice = isWeekend
        ? (widget.event.weekendPrice ?? 0)
        : (widget.event.ticketPrice ?? 0);
    final companionPrice = isWeekend
        ? (widget.event.companionWeekendPrice ?? 0)
        : (widget.event.companionTicketPrice ?? 0);

    setState(() {
      _totalPrice =
          (_ticketQuantity * ticketPrice) +
          (_companionQuantity * companionPrice);
    });
  }

  void _submitBooking() {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedDate.isBefore(widget.event.startDate) ||
        _selectedDate.isAfter(widget.event.endDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("❌ Tanggal booking tidak valid"),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_ticketQuantity < 1 || _ticketQuantity > 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("❌ Jumlah tiket harus antara 1 - 10"),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_companionQuantity < 0 || _companionQuantity > 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("❌ Jumlah pendamping harus antara 0 - 5"),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    final bookingData = BookingData(
      eventId: widget.event.id,
      bookingDate: _selectedDate,
      phoneNumber: _phoneController.text,
      customerName: null, // Customer name will be fetched from auth in backend
      ticketQuantity: _ticketQuantity,
      companionQuantity: _companionQuantity,
      paymentMethod: "Midtrans", // Nama payment method
    );
    context.read<BookingBloc>().add(SubmitBooking(bookingData));
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: widget.event.endDate,
    );
    if (picked != null && picked != _selectedDate) {
      setState(() => _selectedDate = picked);
      _calculateTotalPrice(); // Recalculate price when date changes
    }
  }

  void _autoSubmitIfReady() {
    // Auto-submit booking if phone number is available and form is valid
    if (_phoneController.text.isNotEmpty &&
        _formKey.currentState?.validate() == true) {
      // Small delay to ensure UI is ready
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          _submitBooking();
        }
      });
    }
  }

  // Fungsi helper baru untuk membuka URL
  Future<void> _launchURL(String url) async {
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Tidak bisa membuka halaman pembayaran: $url"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  String _getPriceDisplay(int? weekdayPrice, int? weekendPrice, String type) {
    // Check if selected date is weekend
    bool isWeekend =
        _selectedDate.weekday == 6 ||
        _selectedDate.weekday == 7; // Saturday = 6, Sunday = 7

    final priceToShow = isWeekend ? (weekendPrice ?? 0) : (weekdayPrice ?? 0);
    final priceFormatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    final dayType = isWeekend ? "weekend" : "weekday";
    return "${priceFormatter.format(priceToShow)} ($dayType)";
  }

  // Dialog untuk menampilkan detail booking ketika tidak ada redirect URL
  void _showBookingSuccessDialog(
    BuildContext context,
    BookingResponse booking,
  ) {
    final priceFormatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('🎉 Booking Berhasil!'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDialogInfoRow('Order ID', booking.orderId),
            _buildDialogInfoRow(
              'Total Pembayaran',
              priceFormatter.format(booking.totalAmount),
            ),
            _buildDialogInfoRow('Status', booking.status),
            const SizedBox(height: 16),
            // QR Code section
            const Text(
              'QR Code Tiket:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Center(
              child: QrImageView(
                data: booking
                    .orderId, // QR code menggunakan orderId dari booking response
                version: QrVersions.auto,
                size: 120.0,
                backgroundColor: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              booking.orderId,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 16),
            const Text(
              'Silakan lakukan pembayaran melalui metode yang telah disepakati.',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            const Text(
              'Setelah pembayaran berhasil, QR code tiket akan dikirim otomatis ke WhatsApp Anda.',
              style: TextStyle(
                fontSize: 12,
                color: Colors.blue,
                fontStyle: FontStyle.italic,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  Widget _buildDialogInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final priceFormatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    return BlocListener<BookingBloc, BookingState>(
      listener: (context, state) {
        if (state is BookingSuccess) {
          Navigator.of(context).pop(); // Tutup dialog
          final redirectUrl = state.bookingResponse.redirectUrl;
          if (redirectUrl != null && redirectUrl.isNotEmpty) {
            // Show success message before redirecting
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  "✅ Booking berhasil! Membuka halaman pembayaran...",
                ),
                backgroundColor: Colors.green,
                duration: const Duration(seconds: 2),
              ),
            );

            // Small delay to show the message, then launch URL
            Future.delayed(const Duration(seconds: 1), () {
              _launchURL(redirectUrl);
            });
          } else {
            // If no redirect URL, show booking details and suggest manual payment
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  "✅ Booking berhasil! Order ID: ${state.bookingResponse.orderId}",
                ),
                backgroundColor: Colors.green,
                duration: const Duration(seconds: 3),
              ),
            );

            // Show dialog with booking details and QR code
            _showBookingSuccessDialog(context, state.bookingResponse);
          }
        } else if (state is BookingFailure) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("❌ Gagal membuat booking: ${state.error}"),
              backgroundColor: Colors.red,
            ),
          );
        }
      },
      child: Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 400),
            child: SingleChildScrollView(
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      // ignore: deprecated_member_use
                      color: Theme.of(context).primaryColor.withOpacity(0.1),
                      child: Text(
                        widget.event.name,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildInfoRow(
                            "Harga Tiket",
                            _getPriceDisplay(
                              widget.event.ticketPrice,
                              widget.event.weekendPrice,
                              "tiket",
                            ),
                          ),
                          _buildInfoRow(
                            "Harga Pendamping",
                            _getPriceDisplay(
                              widget.event.companionTicketPrice,
                              widget.event.companionWeekendPrice,
                              "pendamping",
                            ),
                          ),
                          const Divider(height: 24),
                          _buildInfoRow(
                            "Total Harga",
                            priceFormatter.format(_totalPrice),
                            isTotal: true,
                          ),
                          const SizedBox(height: 20),
                          TextFormField(
                            controller: _phoneController,
                            decoration: InputDecoration(
                              labelText: "No. HP",
                              border: const OutlineInputBorder(),
                              prefixIcon: Shimmer.fromColors(
                                baseColor: Colors.grey[300]!,
                                highlightColor: Colors.grey[100]!,
                                child: const Icon(Icons.phone),
                              ),
                              filled: true,
                              fillColor: Colors.grey.shade100,
                              helperText: _phoneController.text.isNotEmpty
                                  ? 'Nomor HP otomatis diisi dari akun Anda'
                                  : 'Masukkan nomor HP Anda',
                              helperStyle: TextStyle(
                                color: _phoneController.text.isNotEmpty
                                    ? Colors.blue.shade600
                                    : Colors.grey.shade600,
                                fontSize: 12,
                              ),
                            ),
                            keyboardType: TextInputType.phone,
                            readOnly: _phoneController
                                .text
                                .isNotEmpty, // Only read-only if auto-filled
                            validator: (v) => v == null || v.isEmpty
                                ? 'No. HP wajib diisi'
                                : null,
                            onChanged: (value) {
                              // Auto-submit when phone number is entered and form is valid
                              if (value.isNotEmpty &&
                                  _formKey.currentState?.validate() == true) {
                                _autoSubmitIfReady();
                              }
                            },
                          ),
                          const SizedBox(height: 16),
                          _buildCounterField("Jumlah Tiket", _ticketQuantity, (
                            newValue,
                          ) {
                            if (newValue >= 1) {
                              setState(() => _ticketQuantity = newValue);
                              _calculateTotalPrice();
                            }
                          }),
                          const SizedBox(height: 16),
                          _buildCounterField(
                            "Jumlah Pendamping",
                            _companionQuantity,
                            (newValue) {
                              if (newValue >= 0) {
                                setState(() => _companionQuantity = newValue);
                                _calculateTotalPrice();
                              }
                            },
                          ),
                          const SizedBox(height: 16),
                          _buildDatePickerField(),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextButton(
                              onPressed: () => Navigator.of(context).pop(),
                              child: const Text("Batal"),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: BlocBuilder<BookingBloc, BookingState>(
                              builder: (context, state) {
                                return ElevatedButton(
                                  onPressed: state is BookingLoading
                                      ? null
                                      : _submitBooking,
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    backgroundColor: Colors.orange.shade700,
                                    foregroundColor: Colors.white,
                                  ),
                                  child: state is BookingLoading
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Text("Submit"),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {bool isTotal = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDatePickerField() {
    return InkWell(
      onTap: _pickDate,
      child: InputDecorator(
        decoration: const InputDecoration(
          labelText: 'Tanggal',
          border: OutlineInputBorder(),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(DateFormat('dd MMMM yyyy', 'id_ID').format(_selectedDate)),
            Shimmer.fromColors(
              baseColor: Colors.grey[300]!,
              highlightColor: Colors.grey[100]!,
              child: const Icon(Icons.calendar_today),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCounterField(
    String label,
    int value,
    ValueChanged<int> onChanged,
  ) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: Shimmer.fromColors(
              baseColor: Colors.grey[300]!,
              highlightColor: Colors.grey[100]!,
              child: const Icon(Icons.remove_circle_outline),
            ),
            onPressed: value > (label == "Jumlah Tiket" ? 1 : 0)
                ? () => onChanged(value - 1)
                : null,
          ),
          Text(
            '$value',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          IconButton(
            icon: Shimmer.fromColors(
              baseColor: Colors.grey[300]!,
              highlightColor: Colors.grey[100]!,
              child: const Icon(Icons.add_circle_outline),
            ),
            onPressed: () => onChanged(value + 1),
          ),
        ],
      ),
    );
  }
}
