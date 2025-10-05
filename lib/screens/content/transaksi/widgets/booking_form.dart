import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
import 'package:funderland_indonesia/bloc/booking/booking_bloc.dart';
import 'package:funderland_indonesia/models/booking.dart';
import 'package:funderland_indonesia/models/event_management.dart';
import 'package:intl/intl.dart';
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

    final authState = context.read<AuthBloc>().state;
    String? initialPhoneNumber = '';
    if (authState is AuthAuthenticated) {
      initialPhoneNumber = authState.user.phone;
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
    final ticketPrice = widget.event.ticketPrice;
    final companionPrice = widget.event.companionTicketPrice ?? 0;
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
            const Text(
              'Silakan lakukan pembayaran melalui metode yang telah disepakati.',
              style: TextStyle(fontSize: 14, color: Colors.grey),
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

          // Debug: Print booking response details
          print('Booking Success Response: ${state.bookingResponse.toJson()}');
          print('Order ID: ${state.bookingResponse.orderId}');
          print('Redirect URL: ${state.bookingResponse.redirectUrl}');
          print('Status: ${state.bookingResponse.status}');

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

            // Show dialog with booking details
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
                            priceFormatter.format(widget.event.ticketPrice),
                          ),
                          _buildInfoRow(
                            "Harga Pendamping",
                            priceFormatter.format(
                              widget.event.companionTicketPrice,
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
                            decoration: const InputDecoration(
                              labelText: "No. HP",
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.phone),
                            ),
                            keyboardType: TextInputType.phone,
                            validator: (v) => v == null || v.isEmpty
                                ? 'No. HP wajib diisi'
                                : null,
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
            const Icon(Icons.calendar_today),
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
            icon: const Icon(Icons.remove_circle_outline),
            onPressed: value > (label == "Jumlah Tiket" ? 1 : 0)
                ? () => onChanged(value - 1)
                : null,
          ),
          Text(
            '$value',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            onPressed: () => onChanged(value + 1),
          ),
        ],
      ),
    );
  }
}
