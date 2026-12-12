import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/hotel_theme.dart';
import '../models/food_item.dart';
import '../state/app_state.dart';
import 'gateway_payment_dialogs.dart';

class OrderTrackerSheet extends StatefulWidget {
  final FoodOrder order;

  const OrderTrackerSheet({
    super.key,
    required this.order,
  });

  static Future<void> show(BuildContext context, FoodOrder order) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => OrderTrackerSheet(order: order),
    );
  }

  @override
  State<OrderTrackerSheet> createState() => _OrderTrackerSheetState();
}

class _OrderTrackerSheetState extends State<OrderTrackerSheet> {
  late String _currentStatus;
  late FoodOrder _activeOrder;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    _currentStatus = widget.order.status;
    _activeOrder = widget.order;
  }

  int _getStepIndex(String status) {
    final s = status.toLowerCase();
    if (s.contains('placed') || s.contains('pending')) {
      return 0;
    } else if (s.contains('prep') || s.contains('confirm')) {
      return 1;
    } else if (s.contains('ready') || s.contains('delivery') || s.contains('way') || s.contains('out')) {
      return 2;
    } else if (s.contains('deliver') || s.contains('complete') || s.contains('served')) {
      return 3;
    }
    return 1;
  }

  String _formatDateTime(DateTime dt) {
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    final minute = dt.minute.toString().padLeft(2, '0');
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return "$hour:$minute $period, ${dt.day} ${months[dt.month - 1]} ${dt.year}";
  }

  String _formatTimeOnly(DateTime dt) {
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    final minute = dt.minute.toString().padLeft(2, '0');
    return "$hour:$minute $period";
  }

  Future<void> _refreshStatus() async {
    HapticFeedback.lightImpact();
    setState(() => _isRefreshing = true);
    final state = AppStateProvider.of(context);
    await state.fetchFoodOrders();
    if (mounted) {
      final updatedOrder = state.foodOrders.firstWhere(
        (o) => o.id == widget.order.id,
        orElse: () => widget.order,
      );
      setState(() {
        _activeOrder = updatedOrder;
        _currentStatus = updatedOrder.status;
        _isRefreshing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentStep = _getStepIndex(_currentStatus);
    final orderTimeStr = _formatDateTime(widget.order.orderTime);
    final state = AppStateProvider.of(context);

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(
        color: Color(0xFF0F172A),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          // Drag handle
          const SizedBox(height: 12),
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Sheet Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.delivery_dining_rounded, color: HotelTheme.primaryGold, size: 22),
                        const SizedBox(width: 8),
                        Text(
                          "LIVE ORDER TRACKER",
                          style: TextStyle(
                            color: HotelTheme.primaryGold,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "REF: ${widget.order.orderReference}",
                      style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 11),
                    ),
                  ],
                ),
                Row(
                  children: [
                    IconButton(
                      icon: _isRefreshing
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: HotelTheme.primaryGold),
                            )
                          : const Icon(Icons.refresh_rounded, color: Colors.white70),
                      onPressed: _refreshStatus,
                      tooltip: "Refresh Status",
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white70),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(color: Colors.white10, height: 24),

          // Main Body
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Order Time & Destination Info Card
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Icon(Icons.access_time_filled_rounded, color: HotelTheme.primaryGold, size: 18),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text("Order Time", style: TextStyle(color: Colors.white60, fontSize: 11)),
                                  Text(
                                    orderTimeStr,
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Divider(color: Colors.white10, height: 20),
                        Row(
                          children: [
                            Icon(Icons.location_on_rounded, color: HotelTheme.accentOrange, size: 18),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text("Delivery: ${widget.order.deliveryMethod}", style: const TextStyle(color: Colors.white60, fontSize: 11)),
                                  Text(
                                    widget.order.destinationDetail,
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // LIVE TIMELINE TRACKER
                  const Text(
                    "Order Status Progress",
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 16),

                  // Stage 1: Order Confirmed
                  _buildTimelineStep(
                    stepNum: 1,
                    title: "Order Confirmed",
                    subtitle: "Received by Seyeya Gourmet Kitchen",
                    timeStr: _formatTimeOnly(widget.order.orderTime),
                    isDone: currentStep >= 1,
                    isActive: currentStep == 1,
                    isLast: false,
                  ),

                  // Stage 2: Kitchen Preparation
                  _buildTimelineStep(
                    stepNum: 2,
                    title: "Preparing in Kitchen",
                    subtitle: "Executive chef is crafting your culinary dishes",
                    timeStr: _formatTimeOnly(widget.order.orderTime.add(const Duration(minutes: 3))),
                    isDone: currentStep >= 2,
                    isActive: currentStep == 1 || currentStep == 2,
                    isLast: false,
                  ),

                  // Stage 3: Out for Delivery
                  _buildTimelineStep(
                    stepNum: 3,
                    title: "Out for Delivery",
                    subtitle: widget.order.deliveryMethod == "Room Service"
                        ? "Server is delivering to ${widget.order.destinationDetail}"
                        : "Courier en route to ${widget.order.destinationDetail}",
                    timeStr: _formatTimeOnly(widget.order.orderTime.add(const Duration(minutes: 15))),
                    isDone: currentStep >= 3,
                    isActive: currentStep == 2,
                    isLast: false,
                  ),

                  // Stage 4: Delivered
                  _buildTimelineStep(
                    stepNum: 4,
                    title: "Delivered & Served",
                    subtitle: "Enjoy your dining experience!",
                    timeStr: currentStep >= 3 ? _formatTimeOnly(widget.order.orderTime.add(const Duration(minutes: 25))) : "--:--",
                    isDone: currentStep == 3,
                    isActive: currentStep == 3,
                    isLast: true,
                  ),

                  const SizedBox(height: 24),

                  // ORDER ITEMS BREAKDOWN
                  const Text(
                    "Order Items Summary",
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 12),

                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.04),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Column(
                      children: [
                        ...widget.order.items.map((item) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: HotelTheme.primaryGold.withOpacity(0.2),
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  "${item.quantity}x",
                                  style: TextStyle(color: HotelTheme.primaryGold, fontWeight: FontWeight.bold, fontSize: 12),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.foodItem.name,
                                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                                    ),
                                    if (item.selectedChoice != null || item.selectedAccompaniment != null)
                                      Text(
                                        "${item.selectedChoice?.name ?? ''} ${item.selectedAccompaniment?.name ?? ''}".trim(),
                                        style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 11),
                                      ),
                                  ],
                                ),
                              ),
                              Text(
                                state.formatPrice(item.totalPrice),
                                style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 12),
                              ),
                            ],
                          ),
                        )),
                        const Divider(color: Colors.white10, height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text("Subtotal (Excl. VAT)", style: TextStyle(color: Colors.white70, fontSize: 12)),
                            Text(state.formatPrice(_activeOrder.subtotal), style: const TextStyle(color: Colors.white, fontSize: 12)),
                          ],
                        ),
                        if (_activeOrder.deliveryFee > 0) ...[
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text("Delivery Fee", style: TextStyle(color: Colors.white70, fontSize: 12)),
                              Text(state.formatPrice(_activeOrder.deliveryFee), style: const TextStyle(color: Colors.white, fontSize: 12)),
                            ],
                          ),
                        ],
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text("VAT Tax (${state.vatRate.toStringAsFixed(0)}% incl.)", style: const TextStyle(color: Colors.white70, fontSize: 12)),
                            Text(state.formatPrice(_activeOrder.taxAmount), style: const TextStyle(color: Colors.white, fontSize: 12)),
                          ],
                        ),
                        const Divider(color: Colors.white10, height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text("Grand Total", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                            Text(
                              state.formatPrice(_activeOrder.totalPrice),
                              style: TextStyle(color: HotelTheme.primaryGold, fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                          ],
                        ),
                        if (_activeOrder.amountPaid > 0 || _activeOrder.balanceDue != 0) ...[
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text("Payment Status", style: TextStyle(color: Colors.white70, fontSize: 12)),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: _activeOrder.balanceDue > 0
                                      ? HotelTheme.primaryGold.withOpacity(0.2)
                                      : HotelTheme.success.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: _activeOrder.balanceDue > 0
                                        ? HotelTheme.primaryGold.withOpacity(0.5)
                                        : HotelTheme.success.withOpacity(0.5),
                                  ),
                                ),
                                child: Text(
                                  _activeOrder.paymentStatus.toUpperCase(),
                                  style: TextStyle(
                                    color: _activeOrder.balanceDue > 0 ? HotelTheme.primaryGold : HotelTheme.success,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(_activeOrder.balanceDue > 0 ? "Deposit Paid" : "Amount Paid", style: const TextStyle(color: Colors.white70, fontSize: 12)),
                              Text(state.formatPrice(_activeOrder.amountPaid), style: TextStyle(color: HotelTheme.primaryGold, fontWeight: FontWeight.bold, fontSize: 12)),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _activeOrder.balanceDue < 0
                                    ? "Overpaid Credit"
                                    : (_activeOrder.balanceDue > 0 ? "Balance Due" : "Balance Remaining"),
                                style: TextStyle(
                                  color: _activeOrder.balanceDue > 0
                                      ? HotelTheme.accentOrange
                                      : (_activeOrder.balanceDue < 0 ? HotelTheme.success : Colors.white70),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                              Text(
                                state.formatPrice(_activeOrder.balanceDue < 0 ? _activeOrder.balanceDue.abs() : _activeOrder.balanceDue),
                                style: TextStyle(
                                  color: _activeOrder.balanceDue > 0
                                      ? HotelTheme.accentOrange
                                      : (_activeOrder.balanceDue < 0 ? HotelTheme.success : HotelTheme.success),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (_activeOrder.balanceDue > 0 || _activeOrder.paymentStatus.toLowerCase().contains("partially")) ...[
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: () async {
                          HapticFeedback.mediumImpact();
                          final result = await GatewayBalancePaymentSheet.show(
                            context,
                            _activeOrder,
                          );
                          if (result == null || !mounted) return;
                          await _refreshStatus();
                          if (!mounted) return;
                          if (result.hasActionUrl && !result.isSuccess) {
                            await GatewayActionUrlDialog.show(context, result);
                            if (!mounted) return;
                          }
                          final refNote = result.paymentId != null ? ' (Ref: ${result.paymentId})' : '';
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                result.isSuccess
                                    ? "Balance paid successfully!$refNote Order fully settled."
                                    : "Balance payment initiated$refNote. Complete authorization on your device.",
                              ),
                              backgroundColor: const Color(0xFF0F172A),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: HotelTheme.primaryGold,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        child: Text(
                          "SETTLE BALANCE NOW (${state.formatPrice(_activeOrder.balanceDue)})",
                          style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineStep({
    required int stepNum,
    required String title,
    required String subtitle,
    required String timeStr,
    required bool isDone,
    required bool isActive,
    required bool isLast,
  }) {
    Color iconBgColor = isDone
        ? HotelTheme.success
        : (isActive ? HotelTheme.primaryGold : Colors.white.withOpacity(0.1));
    Color iconColor = (isDone || isActive) ? Colors.black : Colors.white54;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Timeline Dot & Vertical Connector Line
        Column(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: iconBgColor,
                shape: BoxShape.circle,
                boxShadow: isActive
                    ? [
                        BoxShadow(
                          color: HotelTheme.primaryGold.withOpacity(0.4),
                          blurRadius: 10,
                          spreadRadius: 2,
                        )
                      ]
                    : null,
              ),
              child: Icon(
                isDone ? Icons.check_rounded : (isActive ? Icons.soup_kitchen_rounded : Icons.circle),
                color: iconColor,
                size: isDone ? 18 : 16,
              ),
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 44,
                color: isDone ? HotelTheme.success.withOpacity(0.6) : Colors.white.withOpacity(0.12),
              ),
          ],
        ),
        const SizedBox(width: 14),

        // Text Info
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: isDone || isActive ? Colors.white : Colors.white54,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    timeStr,
                    style: TextStyle(
                      color: isActive ? HotelTheme.primaryGold : Colors.white38,
                      fontSize: 11,
                      fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ],
    );
  }
}
