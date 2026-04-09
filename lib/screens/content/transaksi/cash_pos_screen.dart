import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:funderland_indonesia/models/event_management.dart';
import 'package:funderland_indonesia/models/event_add_on.dart';
import 'package:funderland_indonesia/repositories/booking_repository.dart';
import 'package:funderland_indonesia/screens/content/event/widgets/event_form.dart';
import 'package:intl/intl.dart';

class CashPosScreen extends StatefulWidget {
  final BookingRepository bookingRepository;
  final List<EventManagement> availableEvents;

  const CashPosScreen({
    super.key,
    required this.bookingRepository,
    required this.availableEvents,
  });

  @override
  State<CashPosScreen> createState() => _CashPosScreenState();
}

class _CashPosScreenState extends State<CashPosScreen> {
  EventManagement? _selectedEvent;

  final _ticketQtyC = TextEditingController(text: '1');
  final _companionQtyC = TextEditingController(text: '0');
  final _cashReceivedC = TextEditingController(text: '');
  final _customerPhoneC = TextEditingController(text: '');

  bool _sendWhatsapp = false;
  bool _loadingAddOns = false;
  bool _submitting = false;

  List<EventAddOn> _addOns = [];
  final Map<int, int> _addonQty = {};

  int _toInt(String s) =>
      int.tryParse(s.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

  String _fmt(int v) => NumberFormat.decimalPattern('id_ID').format(v);

  bool _isWeekend(DateTime d) =>
      d.weekday == DateTime.saturday || d.weekday == DateTime.sunday;

  /// ✅ Check if promo is active for the given date
  bool _promoActive(EventManagement ev, DateTime date) {
    if (!ev.promoEnabled) return false;
    if (ev.promoStartDate == null || ev.promoEndDate == null) return false;
    return !date.isBefore(ev.promoStartDate!) &&
        !date.isAfter(ev.promoEndDate!);
  }

  /// ✅ Get ticket price with promo discount
  int _ticketUnitPrice(EventManagement ev) {
    final now = DateTime.now();
    final weekend = _isWeekend(now);

    // Get base price
    final basePrice = weekend
        ? (ev.weekendPrice ?? (ev.ticketPrice ?? 0))
        : (ev.ticketPrice ?? 0);

    // Apply promo discount if active
    if (_promoActive(ev, now)) {
      final pNormal = ev.promoPrice ?? 0;
      final pWeekend = ev.promoWeekendPrice ?? 0;

      // ✅ Promo adalah POTONGAN harga, bukan harga pengganti
      final discount = weekend ? (pWeekend > 0 ? pWeekend : pNormal) : pNormal;

      if (discount > 0) {
        final finalPrice = basePrice - discount;
        return finalPrice > 0 ? finalPrice : 0;
      }
    }

    return basePrice;
  }

  /// ✅ Get companion price with promo discount
  int _companionUnitPrice(EventManagement ev) {
    if (ev.freeCompanion) return 0;
    final now = DateTime.now();
    final weekend = _isWeekend(now);

    // Get base price
    final basePrice = weekend
        ? (ev.companionWeekendPrice ?? (ev.companionTicketPrice ?? 0))
        : (ev.companionTicketPrice ?? 0);

    // Apply promo discount if active (companion uses regular promo, not companion-specific)
    if (_promoActive(ev, now)) {
      final pNormal = ev.promoPrice ?? 0;
      final pWeekend = ev.promoWeekendPrice ?? 0;

      // ✅ Promo adalah POTONGAN harga, bukan harga pengganti
      final discount = weekend ? (pWeekend > 0 ? pWeekend : pNormal) : pNormal;

      if (discount > 0) {
        final finalPrice = basePrice - discount;
        return finalPrice > 0 ? finalPrice : 0;
      }
    }

    return basePrice;
  }

  int _calcGrandTotal() {
    final ev = _selectedEvent;
    if (ev == null) return 0;

    final ticketQty = _toInt(_ticketQtyC.text);
    final companionQty = _toInt(_companionQtyC.text);

    final ticketTotal = _ticketUnitPrice(ev) * ticketQty;
    final companionTotal = _companionUnitPrice(ev) * companionQty;
    final addOnTotal = _calcAddOnTotal();
    return ticketTotal + companionTotal + addOnTotal;
  }

  @override
  void initState() {
    super.initState();
    if (widget.availableEvents.isNotEmpty) {
      _selectedEvent = widget.availableEvents.first;
      _loadAddOns();
    }
  }

  @override
  void dispose() {
    _ticketQtyC.dispose();
    _companionQtyC.dispose();
    _cashReceivedC.dispose();
    _customerPhoneC.dispose();
    super.dispose();
  }

  Future<void> _loadAddOns() async {
    final ev = _selectedEvent;
    if (ev == null) return;

    setState(() {
      _loadingAddOns = true;
      _addOns = [];
      _addonQty.clear();
    });

    try {
      final list = await widget.bookingRepository.getEventAddOns(ev.id);
      if (!mounted) return;
      setState(() {
        _addOns = list;
        for (final a in list) {
          _addonQty[a.id] = 0;
        }
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal load add-ons: $e')));
    } finally {
      if (mounted) setState(() => _loadingAddOns = false);
    }
  }

  int _calcAddOnTotal() {
    int total = 0;
    for (final a in _addOns) {
      final qty = _addonQty[a.id] ?? 0;
      if (qty <= 0) continue;

      // Use promo price if in promo period, otherwise regular price
      final unit = a.effectivePrice;
      total += unit * qty;
    }
    return total;
  }

  Future<void> _submit() async {
    final ev = _selectedEvent;
    if (ev == null) return;

    final ticketQty = _toInt(_ticketQtyC.text);
    final companionQty = _toInt(_companionQtyC.text);
    final cashReceived = _toInt(
      _cashReceivedC.text.replaceAll(RegExp(r'[^0-9]'), ''),
    );

    if (ticketQty <= 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Qty tiket minimal 1')));
      return;
    }
    if (cashReceived <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Uang diterima wajib diisi')),
      );
      return;
    }

    // ✅ Validasi uang cukup
    final grandTotal = _calcGrandTotal();
    if (cashReceived < grandTotal) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Uang kurang. Total Rp ${_fmt(grandTotal)}')),
      );
      return;
    }

    final addOnSelections = <Map<String, dynamic>>[];
    _addonQty.forEach((addOnId, qty) {
      if (qty > 0) addOnSelections.add({'add_on_id': addOnId, 'qty': qty});
    });

    setState(() => _submitting = true);
    try {
      final resp = await widget.bookingRepository.createCashTransactionV2(
        eventId: ev.id,
        ticketQty: ticketQty,
        companionQty: companionQty,
        cashReceived: cashReceived,
        sendWhatsapp: _sendWhatsapp,
        addOnSelections: addOnSelections,
        customerPhone: _customerPhoneC.text.trim().isEmpty
            ? null
            : _customerPhoneC.text.trim(),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '✅ CASH berhasil: ${resp['order_id'] ?? resp['id'] ?? '-'}',
          ),
        ),
      );
      Navigator.of(context).pop(resp);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('❌ Gagal CASH: $e')));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final addOnTotal = _calcAddOnTotal();

    return Scaffold(
      appBar: AppBar(title: const Text('CASH Transaction')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            DropdownButtonFormField<EventManagement>(
              value: _selectedEvent,
              items: widget.availableEvents
                  .map((e) => DropdownMenuItem(value: e, child: Text(e.name)))
                  .toList(),
              onChanged: (v) async {
                setState(() => _selectedEvent = v);
                await _loadAddOns();
              },
              decoration: const InputDecoration(
                labelText: 'Event',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _ticketQtyC,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Ticket Qty',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _companionQtyC,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Companion Qty',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _cashReceivedC,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                ThousandsSeparatorInputFormatter(),
              ],
              decoration: const InputDecoration(
                labelText: 'Cash Received',
                prefixText: 'Rp ',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _customerPhoneC,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Customer Phone (opsional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),

            SwitchListTile(
              value: _sendWhatsapp,
              onChanged: (v) => setState(() => _sendWhatsapp = v),
              title: const Text('Kirim WhatsApp Receipt'),
              subtitle: const Text('Jika aktif, struk akan dikirim via WA'),
            ),
            const SizedBox(height: 12),

            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Add-Ons',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: 8),

            if (_loadingAddOns)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_addOns.isEmpty)
              const Padding(
                padding: EdgeInsets.all(8),
                child: Text('Tidak ada add-ons untuk event ini.'),
              )
            else
              Column(
                children: _addOns.map((a) {
                  final qty = _addonQty[a.id] ?? 0;
                  return Card(
                    child: ListTile(
                      title: Text(a.name),
                      subtitle: Text(
                        a.isInPromoPeriod
                            ? 'Rp ${_fmt(a.effectivePrice)} (PROMO)'
                            : 'Rp ${_fmt(a.price)}',
                      ),
                      trailing: SizedBox(
                        width: 110,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            IconButton(
                              onPressed: qty <= 0
                                  ? null
                                  : () => setState(
                                      () => _addonQty[a.id] = qty - 1,
                                    ),
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                            Text('$qty'),
                            IconButton(
                              onPressed: () =>
                                  setState(() => _addonQty[a.id] = qty + 1),
                              icon: const Icon(Icons.add_circle_outline),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),

            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: Text('Total Add-Ons: Rp ${_fmt(addOnTotal)}'),
            ),
            const SizedBox(height: 8),

            // ✅ Tampilkan Grand Total dan Kembalian
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Grand Total:',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'Rp ${_fmt(_calcGrandTotal())}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Cash Received:'),
                      Text(
                        'Rp ${_fmt(_toInt(_cashReceivedC.text.replaceAll(RegExp(r'[^0-9]'), '')))}',
                      ),
                    ],
                  ),
                  const Divider(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Kembalian:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                      Text(
                        'Rp ${_fmt((_toInt(_cashReceivedC.text.replaceAll(RegExp(r'[^0-9]'), '')) - _calcGrandTotal()).clamp(0, double.infinity).toInt())}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _submitting ? null : _submit,
                child: _submitting
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('BAYAR (CASH)'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
