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

  String? _customerName;

  int _ticketQuantity = 1;
  int _companionQuantity = 0;
  late DateTime _selectedDate;
  int _totalPrice = 0;

  bool _payTriggered = false; // ✅ biar tidak dobel trigger

  @override
  void initState() {
    super.initState();

    String initialPhoneNumber = '';

    try {
      final st = context.read<CustomerAuthBloc>().state;
      if (st is CustomerAuthAuthenticated) {
        initialPhoneNumber = st.user.phone;
        _customerName = st.user.name;
      }
    } catch (_) {}

    try {
      final st = context.read<AuthBloc>().state;
      if (st is AuthAuthenticated) {
        initialPhoneNumber = initialPhoneNumber.isNotEmpty
            ? initialPhoneNumber
            : st.user.phone;
        _customerName ??= st.user.name;
      }
    } catch (_) {}

    _phoneController = TextEditingController(text: initialPhoneNumber);

    final now = DateTime.now();
    if (now.isBefore(widget.event.startDate)) {
      _selectedDate = widget.event.startDate;
    } else if (now.isAfter(widget.event.endDate)) {
      _selectedDate = widget.event.endDate;
    } else {
      _selectedDate = now;
    }

    _totalPrice = _calcTotalPrice(
      _selectedDate,
      _ticketQuantity,
      _companionQuantity,
    );
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  bool _isWeekend(DateTime dt) => dt.weekday == 6 || dt.weekday == 7;

  int _calcTotalPrice(DateTime date, int ticketQty, int companionQty) {
    final isWeekend = _isWeekend(date);

    final ticketPrice = isWeekend
        ? (widget.event.weekendPrice ?? 0)
        : (widget.event.ticketPrice ?? 0);

    final companionPrice = isWeekend
        ? (widget.event.companionWeekendPrice ?? 0)
        : (widget.event.companionTicketPrice ?? 0);

    return (ticketQty * ticketPrice) + (companionQty * companionPrice);
  }

  void _recalculateTotal() {
    if (!mounted) return;
    setState(() {
      _totalPrice = _calcTotalPrice(
        _selectedDate,
        _ticketQuantity,
        _companionQuantity,
      );
    });
  }

  void _submitBooking() {
    if (!mounted) return;
    FocusScope.of(context).unfocus();

    if (_formKey.currentState?.validate() != true) return;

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

    final bookingData = BookingData(
      eventId: widget.event.id,
      bookingDate: _selectedDate,
      phoneNumber: _phoneController.text.trim(),
      customerName: _customerName,
      ticketQuantity: _ticketQuantity,
      companionQuantity: _companionQuantity,
      paymentMethod: "Midtrans",
    );

    _payTriggered = false; // reset tiap submit baru
    context.read<BookingBloc>().add(SubmitBooking(bookingData));
  }

  Future<void> _pickDate() async {
    final firstDate = widget.event.startDate.isAfter(DateTime.now())
        ? widget.event.startDate
        : DateTime.now();

    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(firstDate.year, firstDate.month, firstDate.day),
      lastDate: DateTime(
        widget.event.endDate.year,
        widget.event.endDate.month,
        widget.event.endDate.day,
      ),
    );

    if (!mounted) return;

    if (picked != null && picked != _selectedDate) {
      setState(() => _selectedDate = picked);
      _recalculateTotal();
    }
  }

  Future<bool> _openExternal(String url) async {
    try {
      final uri = Uri.parse(url);
      final can = await canLaunchUrl(uri);
      if (!can) return false;
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  String _getPriceDisplay(int? weekdayPrice, int? weekendPrice) {
    final isWeekend = _isWeekend(_selectedDate);
    final priceToShow = isWeekend ? (weekendPrice ?? 0) : (weekdayPrice ?? 0);

    final priceFormatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    final dayType = isWeekend ? "weekend" : "weekday";
    return "${priceFormatter.format(priceToShow)} ($dayType)";
  }

  @override
  Widget build(BuildContext context) {
    final priceFormatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    return BlocListener<BookingBloc, BookingState>(
      listener: (context, state) async {
        if (!mounted) return;

        if (state is BookingFailure) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("❌ ${state.error}"),
              backgroundColor: Colors.red,
            ),
          );
          return;
        }

        // ✅ 1) Setelah create draft sukses -> otomatis panggil /pay
        if (state is BookingSuccess) {
          final orderId = state.bookingResponse.orderId;
          final redirectUrl = state.bookingResponse.redirectUrl;

          // kalau backend masih draft (redirect null), lanjut pay
          if ((redirectUrl == null || redirectUrl.isEmpty) && !_payTriggered) {
            _payTriggered = true;
            context.read<BookingBloc>().add(PayBooking(orderId));
            return;
          }

          // kalau backend sudah mengembalikan redirect (kalau suatu saat kamu ubah backend jadi 1 step)
          if (redirectUrl != null && redirectUrl.isNotEmpty) {
            final ok = await _openExternal(redirectUrl);
            if (ok && mounted) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) Navigator.of(context, rootNavigator: true).pop();
              });
            }
          }
          return;
        }

        // ✅ 2) Setelah /pay sukses -> buka browser
        if (state is BookingPaySuccess) {
          final url = state.redirectUrl;
          final ok = await _openExternal(url);
          if (!ok) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text("❌ Gagal buka browser: $url"),
                backgroundColor: Colors.red,
              ),
            );
            return;
          }

          if (!mounted) return;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) Navigator.of(context, rootNavigator: true).pop();
          });
        }
      },
      child: Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: ConstrainedBox(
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
                            _getPriceDisplay(
                              widget.event.ticketPrice,
                              widget.event.weekendPrice,
                            ),
                          ),
                          _buildInfoRow(
                            "Harga Pendamping",
                            _getPriceDisplay(
                              widget.event.companionTicketPrice,
                              widget.event.companionWeekendPrice,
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
                              prefixIcon: const Icon(Icons.phone),
                              filled: true,
                              fillColor: Colors.grey.shade100,
                            ),
                            keyboardType: TextInputType.phone,
                            readOnly: _phoneController.text.isNotEmpty,
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'No. HP wajib diisi'
                                : null,
                          ),

                          const SizedBox(height: 16),

                          _buildCounterField(
                            "Jumlah Tiket",
                            _ticketQuantity,
                            min: 1,
                            max: 10,
                            onChanged: (newValue) {
                              setState(() => _ticketQuantity = newValue);
                              _recalculateTotal();
                            },
                          ),

                          const SizedBox(height: 16),

                          _buildCounterField(
                            "Jumlah Pendamping",
                            _companionQuantity,
                            min: 0,
                            max: 5,
                            onChanged: (newValue) {
                              setState(() => _companionQuantity = newValue);
                              _recalculateTotal();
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
                              onPressed: () => Navigator.of(
                                context,
                                rootNavigator: true,
                              ).pop(),
                              child: const Text("Batal"),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: BlocBuilder<BookingBloc, BookingState>(
                              builder: (context, state) {
                                final isLoading =
                                    state is BookingLoading ||
                                    state is BookingPayLoading;
                                return ElevatedButton(
                                  onPressed: isLoading ? null : _submitBooking,
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    backgroundColor: Colors.orange.shade700,
                                    foregroundColor: Colors.white,
                                  ),
                                  child: isLoading
                                      ? Shimmer.fromColors(
                                          baseColor: Colors.white.withOpacity(
                                            0.8,
                                          ),
                                          highlightColor: Colors.white,
                                          child: const Text("Memproses..."),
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
    int value, {
    required int min,
    required int max,
    required ValueChanged<int> onChanged,
  }) {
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
            onPressed: value > min ? () => onChanged(value - 1) : null,
          ),
          Text(
            '$value',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            onPressed: value < max ? () => onChanged(value + 1) : null,
          ),
        ],
      ),
    );
  }
}
