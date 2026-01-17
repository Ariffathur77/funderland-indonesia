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
import 'package:funderland_indonesia/widgets/app_responsive.dart';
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

    // Ambil nomor dari customer token kalau ada
    try {
      final st = context.read<CustomerAuthBloc>().state;
      if (st is CustomerAuthAuthenticated) {
        initialPhoneNumber = st.user.phone;
        _customerName = st.user.name;
      }
    } catch (_) {}

    // fallback ke auth admin token kalau ada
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

  bool _isWeekend(DateTime dt) =>
      dt.weekday == DateTime.saturday || dt.weekday == DateTime.sunday;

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

    _payTriggered = false;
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

    final fmt = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    final dayType = isWeekend ? "weekend" : "weekday";
    return "${fmt.format(priceToShow)} ($dayType)";
  }

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final device = ResponsiveHelper.deviceSize(context);

    // ✅ dialog adaptif
    final double maxWidth = switch (device) {
      DeviceSize.mobileSmall => 360,
      DeviceSize.mobile => 420,
      DeviceSize.tablet => 520,
      DeviceSize.desktop => 560,
    };

    // margin supaya di mobile gak mepet layar
    final EdgeInsets dialogInset = switch (device) {
      DeviceSize.mobileSmall => const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 20,
      ),
      DeviceSize.mobile => const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 24,
      ),
      DeviceSize.tablet => const EdgeInsets.symmetric(
        horizontal: 28,
        vertical: 28,
      ),
      DeviceSize.desktop => const EdgeInsets.symmetric(
        horizontal: 32,
        vertical: 32,
      ),
    };

    final double radius = (sizes.radius + 4).clamp(12, 22).toDouble();
    final double headerPad = switch (device) {
      DeviceSize.mobileSmall => 14,
      DeviceSize.mobile => 16,
      DeviceSize.tablet => 18,
      DeviceSize.desktop => 20,
    };

    final double bodyPad = switch (device) {
      DeviceSize.mobileSmall => 14,
      DeviceSize.mobile => 16,
      DeviceSize.tablet => 18,
      DeviceSize.desktop => 20,
    };

    final double fieldGap = switch (device) {
      DeviceSize.mobileSmall => 12,
      DeviceSize.mobile => 14,
      DeviceSize.tablet => 16,
      DeviceSize.desktop => 16,
    };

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

        // ✅ 1) create draft sukses -> otomatis panggil /pay
        if (state is BookingSuccess) {
          final orderId = state.bookingResponse.orderId;
          final redirectUrl = state.bookingResponse.redirectUrl;

          if ((redirectUrl == null || redirectUrl.isEmpty) && !_payTriggered) {
            _payTriggered = true;
            context.read<BookingBloc>().add(PayBooking(orderId));
            return;
          }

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

        // ✅ 2) setelah /pay sukses -> buka browser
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
        insetPadding: dialogInset,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: SingleChildScrollView(
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ✅ HEADER
                    Container(
                      padding: EdgeInsets.all(headerPad),
                      color: Theme.of(context).primaryColor.withOpacity(0.10),
                      child: Text(
                        widget.event.name,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          fontSize: sizes.h3,
                        ),
                      ),
                    ),

                    // ✅ BODY
                    Padding(
                      padding: EdgeInsets.all(bodyPad),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildInfoRow(
                            context,
                            label: "Harga Tiket",
                            value: _getPriceDisplay(
                              widget.event.ticketPrice,
                              widget.event.weekendPrice,
                            ),
                            sizes: sizes,
                          ),
                          _buildInfoRow(
                            context,
                            label: "Harga Pendamping",
                            value: _getPriceDisplay(
                              widget.event.companionTicketPrice,
                              widget.event.companionWeekendPrice,
                            ),
                            sizes: sizes,
                          ),
                          const Divider(height: 24),
                          _buildInfoRow(
                            context,
                            label: "Total Harga",
                            value: priceFormatter.format(_totalPrice),
                            sizes: sizes,
                            isTotal: true,
                          ),

                          SizedBox(height: fieldGap),

                          TextFormField(
                            controller: _phoneController,
                            decoration: InputDecoration(
                              labelText: "No. HP",
                              border: const OutlineInputBorder(),
                              prefixIcon: const Icon(Icons.phone),
                              filled: true,
                              fillColor: Colors.grey.shade100,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: (device == DeviceSize.mobileSmall)
                                    ? 12
                                    : 14,
                              ),
                            ),
                            keyboardType: TextInputType.phone,
                            readOnly: _phoneController.text.isNotEmpty,
                            style: TextStyle(fontSize: sizes.body + 1),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'No. HP wajib diisi'
                                : null,
                          ),

                          SizedBox(height: fieldGap),

                          _buildCounterField(
                            context,
                            label: "Jumlah Tiket",
                            value: _ticketQuantity,
                            min: 1,
                            max: 10,
                            sizes: sizes,
                            onChanged: (newValue) {
                              setState(() => _ticketQuantity = newValue);
                              _recalculateTotal();
                            },
                          ),

                          SizedBox(height: fieldGap),

                          _buildCounterField(
                            context,
                            label: "Jumlah Pendamping",
                            value: _companionQuantity,
                            min: 0,
                            max: 5,
                            sizes: sizes,
                            onChanged: (newValue) {
                              setState(() => _companionQuantity = newValue);
                              _recalculateTotal();
                            },
                          ),

                          SizedBox(height: fieldGap),

                          _buildDatePickerField(context, sizes),
                        ],
                      ),
                    ),

                    // ✅ FOOTER BUTTONS
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        bodyPad,
                        0,
                        bodyPad,
                        bodyPad,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextButton(
                              onPressed: () => Navigator.of(
                                context,
                                rootNavigator: true,
                              ).pop(),
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.symmetric(
                                  vertical: (device == DeviceSize.mobileSmall)
                                      ? 10
                                      : 12,
                                ),
                              ),
                              child: Text(
                                "Batal",
                                style: TextStyle(
                                  fontSize: sizes.buttonFontSize,
                                ),
                              ),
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
                                    padding: EdgeInsets.symmetric(
                                      vertical:
                                          (device == DeviceSize.mobileSmall)
                                          ? 12
                                          : 14,
                                    ),
                                    backgroundColor: Colors.orange.shade700,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                        sizes.radius,
                                      ),
                                    ),
                                  ),
                                  child: isLoading
                                      ? Shimmer.fromColors(
                                          baseColor: Colors.white.withOpacity(
                                            0.8,
                                          ),
                                          highlightColor: Colors.white,
                                          child: Text(
                                            "Memproses...",
                                            style: TextStyle(
                                              fontSize: sizes.buttonFontSize,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        )
                                      : Text(
                                          "Submit",
                                          style: TextStyle(
                                            fontSize: sizes.buttonFontSize,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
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

  Widget _buildInfoRow(
    BuildContext context, {
    required String label,
    required String value,
    required AppSizes sizes,
    bool isTotal = false,
  }) {
    final labelStyle = TextStyle(
      fontSize: sizes.body,
      fontWeight: isTotal ? FontWeight.w700 : FontWeight.w500,
      color: Colors.grey.shade800,
    );

    final valueStyle = TextStyle(
      fontSize: sizes.body,
      fontWeight: isTotal ? FontWeight.w800 : FontWeight.w600,
      color: isTotal ? Colors.orange.shade800 : Colors.grey.shade900,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(label, style: labelStyle)),
          const SizedBox(width: 12),
          Text(value, style: valueStyle),
        ],
      ),
    );
  }

  Widget _buildDatePickerField(BuildContext context, AppSizes sizes) {
    return InkWell(
      onTap: _pickDate,
      borderRadius: BorderRadius.circular(sizes.radius),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'Tanggal',
          border: const OutlineInputBorder(),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                DateFormat('dd MMMM yyyy', 'id_ID').format(_selectedDate),
                style: TextStyle(fontSize: sizes.body + 1),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 10),
            const Icon(Icons.calendar_today),
          ],
        ),
      ),
    );
  }

  Widget _buildCounterField(
    BuildContext context, {
    required String label,
    required int value,
    required int min,
    required int max,
    required AppSizes sizes,
    required ValueChanged<int> onChanged,
  }) {
    final device = ResponsiveHelper.deviceSize(context);

    final double iconSize = switch (device) {
      DeviceSize.mobileSmall => 22,
      DeviceSize.mobile => 24,
      DeviceSize.tablet => 26,
      DeviceSize.desktop => 26,
    };

    final double numberSize = switch (device) {
      DeviceSize.mobileSmall => sizes.body + 2,
      DeviceSize.mobile => sizes.body + 2,
      DeviceSize.tablet => sizes.h3 - 2,
      DeviceSize.desktop => sizes.h3 - 2,
    };

    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 10,
        ),
      ),
      child: Row(
        children: [
          IconButton(
            icon: Icon(Icons.remove_circle_outline, size: iconSize),
            onPressed: value > min ? () => onChanged(value - 1) : null,
          ),
          Expanded(
            child: Center(
              child: Text(
                '$value',
                style: TextStyle(
                  fontSize: numberSize,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          IconButton(
            icon: Icon(Icons.add_circle_outline, size: iconSize),
            onPressed: value < max ? () => onChanged(value + 1) : null,
          ),
        ],
      ),
    );
  }
}
