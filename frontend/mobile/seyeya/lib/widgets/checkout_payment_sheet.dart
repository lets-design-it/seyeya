import 'package:flutter/material.dart';
import '../models/payment_gateway.dart';
import '../theme/hotel_theme.dart';
import '../state/app_state.dart';
import 'card_selection_section.dart';
import 'gateway_payment_dialogs.dart';
import 'guest_auth_sheet.dart';

class CheckoutPaymentSheet extends StatefulWidget {
  final double totalAmount;
  final String bookingType; // 'food', 'room', 'conference'
  final bool? initialIsCompanyBooking;
  final String? initialCompanyName;
  final String? initialTaxId;
  final bool isOutsideDelivery;
  final double minPrepaymentPercent;
  final Function({
    required String ordererName,
    required String ordererPhone,
    required String ordererEmail,
    required String paymentMethod,
    required Map<String, dynamic> paymentDetails,
  }) onConfirm;

  const CheckoutPaymentSheet({
    super.key,
    required this.totalAmount,
    required this.bookingType,
    this.initialIsCompanyBooking,
    this.initialCompanyName,
    this.initialTaxId,
    this.isOutsideDelivery = false,
    this.minPrepaymentPercent = 50.0,
    required this.onConfirm,
  });

  @override
  State<CheckoutPaymentSheet> createState() => _CheckoutPaymentSheetState();
}

class _CheckoutPaymentSheetState extends State<CheckoutPaymentSheet> {
  final _formKey = GlobalKey<FormState>();
  
  // Booking Account Mode: Company/Corporate vs Individual
  bool _isCompanyBooking = false;

  // Orderer details controllers
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _emailController;

  // Corporate controllers
  final _companyNameController = TextEditingController();
  final _companyTaxIdController = TextEditingController();
  final _companyAddressController = TextEditingController();
  final _poNumberController = TextEditingController();
  
  // Payment methods: 'invoice', 'saved_card', 'new_card', 'room_charge', 'cash'
  String _paymentMethod = 'room_charge'; 
  
  // Prepayment ratio for outside deliveries (0.50 for 50%, 1.00 for 100%)
  double _prepaymentRatio = 0.50;

  // Room charge controller
  final _roomNumberController = TextEditingController(text: "402"); // default dummy room

  // Mobile Money state & controller
  String _selectedGatewayMobileCode = 'mtn_ug';
  final _mmPhoneController = TextEditingController();

  // Gateway Card billing controllers (for card_collections)
  final _billingCityController = TextEditingController(text: 'Kampala');
  final _billingStateController = TextEditingController(text: 'Central');
  final _billingCountryController = TextEditingController(text: 'UG');

  // Gateway fetch/collection UI state
  bool _hasRequestedGatewayMethods = false;
  bool _isCollectingGateway = false;
  String? _gatewayError;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _phoneController = TextEditingController();
    _emailController = TextEditingController();

    if (widget.isOutsideDelivery) {
      _prepaymentRatio = (widget.minPrepaymentPercent / 100.0).clamp(0.50, 1.00);
    } else {
      _prepaymentRatio = 1.00;
    }

    if (widget.initialIsCompanyBooking != null) {
      _isCompanyBooking = widget.initialIsCompanyBooking!;
    } else if (widget.bookingType == 'conference') {
      _isCompanyBooking = true;
    }

    if (widget.initialCompanyName != null && widget.initialCompanyName!.isNotEmpty) {
      _companyNameController.text = widget.initialCompanyName!;
    }
    if (widget.initialTaxId != null && widget.initialTaxId!.isNotEmpty) {
      _companyTaxIdController.text = widget.initialTaxId!;
    }
    
    // Set default payment method based on booking type
    if (widget.bookingType == 'conference' || _isCompanyBooking) {
      _paymentMethod = 'invoice'; // Default for corporate / conference hall is Corporate Invoice (Net 30)
    } else if (widget.isOutsideDelivery) {
      _paymentMethod = 'mobile_money'; // Online deposit via payment gateway for outside deliveries
    } else if (widget.bookingType == 'food') {
      _paymentMethod = 'cash'; // Default for dining is Cash on Delivery/Premises
    } else {
      _paymentMethod = 'room_charge'; // Default for stays is Room Charge
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppStateProvider.of(context);
    if (_nameController.text.isEmpty && state.userProfile.name.isNotEmpty) {
      _nameController.text = state.userProfile.name;
    }
    if (_phoneController.text.isEmpty && state.userProfile.phone.isNotEmpty) {
      _phoneController.text = state.userProfile.phone;
    }
    if (_emailController.text.isEmpty && state.userProfile.email.isNotEmpty) {
      _emailController.text = state.userProfile.email;
    }
    if (_mmPhoneController.text.isEmpty && _phoneController.text.isNotEmpty) {
      _mmPhoneController.text = _phoneController.text;
    }
    if (state.userProfile.nationality != null &&
        state.userProfile.nationality!.trim().isNotEmpty &&
        _billingCountryController.text == 'UG') {
      _billingCountryController.text = state.userProfile.nationality!.trim();
    }

    if (!_hasRequestedGatewayMethods) {
      _hasRequestedGatewayMethods = true;
      if (state.gatewayPaymentMethods.isEmpty && !state.isLoadingGatewayMethods) {
        state.fetchGatewayPaymentMethods(showLoadingSpinner: true);
      }
    }

    final mobileMethods = state.gatewayMobileMoneyMethods;
    if (mobileMethods.isNotEmpty &&
        !mobileMethods.any((m) => m.code == _selectedGatewayMobileCode)) {
      _selectedGatewayMobileCode = mobileMethods.first.code;
    }

    // Outside deliveries require online prepayment (Mobile Money or Card) — never allow Cash/Room Charge
    if (widget.isOutsideDelivery &&
        _paymentMethod != 'mobile_money' &&
        _paymentMethod != 'card_collections') {
      if (mobileMethods.isNotEmpty) {
        _paymentMethod = 'mobile_money';
      } else if (state.gatewayCardMethod != null) {
        _paymentMethod = 'card_collections';
      }
    } else if (widget.isOutsideDelivery &&
        _paymentMethod == 'mobile_money' &&
        mobileMethods.isEmpty &&
        state.gatewayCardMethod != null) {
      _paymentMethod = 'card_collections';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _companyNameController.dispose();
    _companyTaxIdController.dispose();
    _companyAddressController.dispose();
    _poNumberController.dispose();
    _roomNumberController.dispose();
    _mmPhoneController.dispose();
    _billingCityController.dispose();
    _billingStateController.dispose();
    _billingCountryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);

    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      decoration: BoxDecoration(
        gradient: HotelTheme.bgGradient,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(28),
          topRight: Radius.circular(28),
        ),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          physics: const BouncingScrollPhysics(),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Pull Bar
                Center(
                  child: Container(
                    width: 50,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                
                // Title and Price summary
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "CHECKOUT PAYMENT",
                      style: TextStyle(
                        color: HotelTheme.primaryGold,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        letterSpacing: 1.5,
                      ),
                    ),
                    Text(
                      state.formatPrice(widget.totalAmount),
                      style: TextStyle(
                        color: HotelTheme.primaryGold,
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                      ),
                    ),
                  ],
                ),
                const Divider(color: Colors.white10, height: 32),

                // Outside Delivery Prepayment Banner & Selection Widget
                if (widget.isOutsideDelivery) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: HotelTheme.primaryGold.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: HotelTheme.primaryGold.withOpacity(0.4)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.shield_outlined, color: HotelTheme.primaryGold, size: 20),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                "Outside Delivery Prepayment Policy",
                                style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: HotelTheme.primaryGold,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                "MIN 50% DEPOSIT",
                                style: TextStyle(color: Colors.black, fontSize: 9, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          "Deliveries outside the restaurant require at least a 50% prepayment deposit to confirm kitchen prep & courier dispatch.",
                          style: TextStyle(color: HotelTheme.textPrimary.withOpacity(0.7), fontSize: 11, height: 1.3),
                        ),
                        const SizedBox(height: 12),

                        // Prepayment Ratio Toggle
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: () => setState(() => _prepaymentRatio = 0.50),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 150),
                                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                                  decoration: BoxDecoration(
                                    color: _prepaymentRatio == 0.50 ? HotelTheme.primaryGold : Colors.white.withOpacity(0.04),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: _prepaymentRatio == 0.50 ? HotelTheme.primaryGold : Colors.white10,
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Text(
                                        "Pay 50% Deposit Now",
                                        style: TextStyle(
                                          color: _prepaymentRatio == 0.50 ? Colors.black : Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 11,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        state.formatPrice(widget.totalAmount * 0.50),
                                        style: TextStyle(
                                          color: _prepaymentRatio == 0.50 ? Colors.black : HotelTheme.primaryGold,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: InkWell(
                                onTap: () => setState(() => _prepaymentRatio = 1.00),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 150),
                                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                                  decoration: BoxDecoration(
                                    color: _prepaymentRatio == 1.00 ? HotelTheme.primaryGold : Colors.white.withOpacity(0.04),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: _prepaymentRatio == 1.00 ? HotelTheme.primaryGold : Colors.white10,
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Text(
                                        "Pay 100% Full Amount",
                                        style: TextStyle(
                                          color: _prepaymentRatio == 1.00 ? Colors.black : Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 11,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        state.formatPrice(widget.totalAmount),
                                        style: TextStyle(
                                          color: _prepaymentRatio == 1.00 ? Colors.black : HotelTheme.primaryGold,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Prepayment Breakdown Summary Box
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.35),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white10),
                          ),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text("Total Order Value:", style: TextStyle(color: HotelTheme.textMuted, fontSize: 11)),
                                  Text(state.formatPrice(widget.totalAmount), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text("Deposit Payable Now (${(_prepaymentRatio * 100).toInt()}%):", style: TextStyle(color: HotelTheme.primaryGold, fontSize: 11, fontWeight: FontWeight.bold)),
                                  Text(state.formatPrice(widget.totalAmount * _prepaymentRatio), style: TextStyle(color: HotelTheme.primaryGold, fontWeight: FontWeight.bold, fontSize: 12)),
                                ],
                              ),
                              if (_prepaymentRatio < 1.0) ...[
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text("Balance Payable on Delivery:", style: TextStyle(color: HotelTheme.textSecondary, fontSize: 11)),
                                    Text(state.formatPrice(widget.totalAmount * (1.0 - _prepaymentRatio)), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // Section 1: Contact Details FIRST (Directly editable)
                Text(
                  "Contact Details",
                  style: TextStyle(
                    color: HotelTheme.textPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 12),

                TextFormField(
                  controller: _nameController,
                  style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13),
                  decoration: _buildInputDecoration("Full Name *"),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter your full name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _phoneController,
                        style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13),
                        keyboardType: TextInputType.phone,
                        decoration: _buildInputDecoration("Phone Number *"),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Required';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _emailController,
                        style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13),
                        keyboardType: TextInputType.emailAddress,
                        decoration: _buildInputDecoration("Email Address *"),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Required';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Section 2: Booking Account Category (Checkboxes for Corporate or Not - hidden for food orders)
                if (widget.bookingType != 'food' && widget.bookingType != 'table') ...[
                  Text(
                    "Booking Account Category",
                    style: TextStyle(
                      color: HotelTheme.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 12),

                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () {
                            setState(() {
                              _isCompanyBooking = false;
                              if (_paymentMethod == 'invoice' && widget.bookingType != 'conference') {
                                _paymentMethod = 'room_charge';
                              }
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                            decoration: BoxDecoration(
                              color: !_isCompanyBooking ? HotelTheme.primaryGold.withOpacity(0.12) : Colors.white.withOpacity(0.02),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: !_isCompanyBooking ? HotelTheme.primaryGold : Colors.white10,
                              ),
                            ),
                            child: Row(
                              children: [
                                Checkbox(
                                  value: !_isCompanyBooking,
                                  onChanged: (val) {
                                    if (val == true) {
                                      setState(() {
                                        _isCompanyBooking = false;
                                        if (_paymentMethod == 'invoice' && widget.bookingType != 'conference') {
                                          _paymentMethod = 'room_charge';
                                        }
                                      });
                                    }
                                  },
                                  activeColor: HotelTheme.primaryGold,
                                  checkColor: Colors.black,
                                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                                const SizedBox(width: 4),
                                const Expanded(
                                  child: Text(
                                    "Individual Client",
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: InkWell(
                          onTap: () {
                            setState(() {
                              _isCompanyBooking = true;
                              if (_paymentMethod != 'invoice' && _paymentMethod != 'saved_card' && _paymentMethod != 'card_collections') {
                                _paymentMethod = 'invoice';
                              }
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                            decoration: BoxDecoration(
                              color: _isCompanyBooking ? HotelTheme.primaryGold.withOpacity(0.12) : Colors.white.withOpacity(0.02),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _isCompanyBooking ? HotelTheme.primaryGold : Colors.white10,
                              ),
                            ),
                            child: Row(
                              children: [
                                Checkbox(
                                  value: _isCompanyBooking,
                                  onChanged: (val) {
                                    if (val == true) {
                                      setState(() {
                                        _isCompanyBooking = true;
                                        if (_paymentMethod != 'invoice' && _paymentMethod != 'saved_card' && _paymentMethod != 'card_collections') {
                                          _paymentMethod = 'invoice';
                                        }
                                      });
                                    }
                                  },
                                  activeColor: HotelTheme.primaryGold,
                                  checkColor: Colors.black,
                                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                                const SizedBox(width: 4),
                                const Expanded(
                                  child: Text(
                                    "Corporate Client",
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Corporate Details Fields
                  if (_isCompanyBooking) ...[
                    TextFormField(
                      controller: _companyNameController,
                      style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13),
                      decoration: _buildInputDecoration("Corporate Facility / Company Name *"),
                      validator: (v) => _isCompanyBooking && (v == null || v.trim().isEmpty) ? 'Please enter corporate facility / company name' : null,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _companyTaxIdController,
                            style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13),
                            decoration: _buildInputDecoration("TIN / VAT / Tax ID"),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _poNumberController,
                            style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13),
                            decoration: _buildInputDecoration("PO / Ref Number"),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _companyAddressController,
                      style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13),
                      decoration: _buildInputDecoration("Company Billing Address"),
                    ),
                    const SizedBox(height: 20),
                  ],
                  const Divider(color: Colors.white10, height: 32),
                ],

                // Section 2: Payment Details
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "Select Payment Method",
                      style: TextStyle(
                        color: HotelTheme.textPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        letterSpacing: 0.5,
                      ),
                    ),
                    if (state.isLoadingGatewayMethods)
                      Row(
                        children: [
                          SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: HotelTheme.primaryGold,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            "Loading gateway...",
                            style: TextStyle(color: HotelTheme.textMuted, fontSize: 11),
                          ),
                        ],
                      )
                    else
                      TextButton.icon(
                        onPressed: () => state.fetchGatewayPaymentMethods(showLoadingSpinner: true),
                        icon: Icon(Icons.refresh_rounded, size: 14, color: HotelTheme.primaryGold),
                        label: Text(
                          state.gatewayPaymentMethods.isEmpty ? "Retry Gateway" : "Refresh",
                          style: TextStyle(color: HotelTheme.primaryGold, fontSize: 11),
                        ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                  ],
                ),
                if (state.gatewayMethodsError != null && state.gatewayPaymentMethods.isEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.amber.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.amber.withOpacity(0.35)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline, color: Colors.amber, size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            widget.isOutsideDelivery
                                ? "Online payment gateway methods could not be loaded. Tap Retry Gateway to complete your required delivery prepayment."
                                : "Online payment gateway methods could not be loaded. Tap Retry Gateway or choose an offline payment option.",
                            style: TextStyle(color: HotelTheme.textPrimary.withOpacity(0.85), fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),

                // Corporate Invoice Option (Available for Company / Conference bookings)
                if (_isCompanyBooking || widget.bookingType == 'conference') ...[
                  RadioListTile<String>(
                    value: 'invoice',
                    groupValue: _paymentMethod,
                    onChanged: (val) => setState(() => _paymentMethod = val!),
                    activeColor: HotelTheme.primaryGold,
                    title: Text("Pay with Corporate Invoice (Net 30)", style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13, fontWeight: FontWeight.bold)),
                    subtitle: Text(
                      "Issue official corporate invoice for wire transfer or company check settlement.",
                      style: TextStyle(color: HotelTheme.textPrimary.withOpacity(0.6), fontSize: 11),
                    ),
                  ),
                  if (_paymentMethod == 'invoice') ...[
                    Padding(
                      padding: const EdgeInsets.only(left: 24.0, right: 12.0, top: 4.0),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: HotelTheme.primaryGold.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: HotelTheme.primaryGold.withOpacity(0.3)),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.receipt_long_outlined, color: HotelTheme.primaryGold, size: 24),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                "Official corporate invoice will be generated and emailed to your billing contact. Payable within 30 days via EFT/Wire.",
                                style: TextStyle(color: HotelTheme.textPrimary, fontSize: 12, height: 1.3),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],

                // Gateway Card Collections Option (hosted checkout; card details entered on gateway page)
                if (state.gatewayCardMethod != null) ...[
                  RadioListTile<String>(
                    value: 'card_collections',
                    groupValue: _paymentMethod,
                    onChanged: (val) => setState(() {
                      _paymentMethod = val!;
                      _gatewayError = null;
                    }),
                    activeColor: HotelTheme.primaryGold,
                    title: Text(
                      state.gatewayCardMethod!.displayName,
                      style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      state.gatewayCardMethod!.subtitle,
                      style: TextStyle(color: HotelTheme.textPrimary.withOpacity(0.6), fontSize: 11),
                    ),
                  ),
                  if (_paymentMethod == 'card_collections') ...[
                    Padding(
                      padding: const EdgeInsets.only(left: 24.0, right: 12.0, top: 4.0),
                      child: HostedCardCheckoutSection(
                        billingCityController: _billingCityController,
                        billingStateController: _billingStateController,
                        billingCountryController: _billingCountryController,
                      ),
                    ),
                  ],
                ],

                // Room Charge Option (On-premises only; not allowed for outside delivery prepayment)
                if (!widget.isOutsideDelivery) ...[
                  RadioListTile<String>(
                    value: 'room_charge',
                    groupValue: _paymentMethod,
                    onChanged: (val) => setState(() {
                      _paymentMethod = val!;
                      _gatewayError = null;
                    }),
                    activeColor: HotelTheme.primaryGold,
                    title: Text("Charge to Suite/Room", style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13)),
                  ),
                  if (_paymentMethod == 'room_charge') ...[
                    Padding(
                      padding: const EdgeInsets.only(left: 24.0, right: 12.0, top: 4.0),
                      child: TextFormField(
                        controller: _roomNumberController,
                        style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13),
                        decoration: _buildInputDecoration("Suite/Room Number"),
                        validator: (v) => _paymentMethod == 'room_charge' && (v == null || v.isEmpty) ? 'Required' : null,
                      ),
                    ),
                  ],
                ],

                // Gateway Mobile Money Options (dynamically populated from GET /api/v1/payment-gateways/methods)
                if (state.gatewayMobileMoneyMethods.isNotEmpty) ...[
                  RadioListTile<String>(
                    value: 'mobile_money',
                    groupValue: _paymentMethod,
                    onChanged: (val) {
                      setState(() {
                        _paymentMethod = val!;
                        _gatewayError = null;
                        if (_mmPhoneController.text.isEmpty && _phoneController.text.isNotEmpty) {
                          _mmPhoneController.text = _phoneController.text;
                        }
                      });
                    },
                    activeColor: HotelTheme.primaryGold,
                    title: Text(
                      "Mobile Money (${state.gatewayMobileMoneyMethods.map((m) => m.code == 'mtn_ug' ? 'MTN' : (m.code == 'airtel_ug' ? 'Airtel' : m.displayName)).join(' / ')})",
                      style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      "Pay instantly via gateway mobile money push prompt",
                      style: TextStyle(color: HotelTheme.textPrimary.withOpacity(0.6), fontSize: 11),
                    ),
                  ),
                  if (_paymentMethod == 'mobile_money') ...[
                    Padding(
                      padding: const EdgeInsets.only(left: 24.0, right: 12.0, top: 4.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: state.gatewayMobileMoneyMethods.map((method) {
                              final isSelected = _selectedGatewayMobileCode == method.code;
                              final isMtn = method.code == 'mtn_ug';
                              return ChoiceChip(
                                label: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.phone_android,
                                      size: 14,
                                      color: isMtn ? Colors.amber : Colors.redAccent,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      method.code == 'mtn_ug'
                                          ? 'MTN MoMo'
                                          : (method.code == 'airtel_ug' ? 'Airtel Money' : method.displayName),
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                    ),
                                  ],
                                ),
                                selected: isSelected,
                                selectedColor: HotelTheme.primaryGold,
                                backgroundColor: Colors.white.withOpacity(0.05),
                                labelStyle: TextStyle(color: isSelected ? Colors.black : Colors.white),
                                onSelected: (sel) {
                                  if (sel) {
                                    setState(() {
                                      _selectedGatewayMobileCode = method.code;
                                      _gatewayError = null;
                                    });
                                  }
                                },
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: _mmPhoneController,
                            style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13),
                            keyboardType: TextInputType.phone,
                            decoration: _buildInputDecoration("Mobile Money Phone (e.g. 0771234567 or 256771234567) *"),
                            validator: (v) {
                              if (_paymentMethod != 'mobile_money') return null;
                              if (v == null || v.trim().isEmpty) return 'Required';
                              if (!isValidUgandaMobileMoneyPhone(v)) {
                                return 'Enter valid UG number (e.g. 0771234567)';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: HotelTheme.primaryGold.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: HotelTheme.primaryGold.withOpacity(0.3)),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.notifications_active_outlined, color: HotelTheme.primaryGold, size: 22),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    "A PIN prompt will be sent to your phone to authorize payment.",
                                    style: TextStyle(color: HotelTheme.textPrimary, fontSize: 12, height: 1.3),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],

                // Cash on Delivery / Pay on Premises Option
                // Outside deliveries require online prepayment (50% deposit or 100% full payment),
                // so Cash on Delivery cannot be used to bypass the required deposit.
                if (!widget.isOutsideDelivery) ...[
                  RadioListTile<String>(
                    value: 'cash',
                    groupValue: _paymentMethod,
                    onChanged: (val) => setState(() {
                      _paymentMethod = val!;
                      _gatewayError = null;
                    }),
                    activeColor: HotelTheme.primaryGold,
                    title: Text(
                      widget.bookingType == 'food' ? "Cash on Delivery / Premises" : "Pay at Reception Counter",
                      style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      widget.bookingType == 'food'
                          ? "Pay cash upon arrival (order remains Pending until paid)"
                          : "Settle bill in cash at hotel reception",
                      style: TextStyle(color: HotelTheme.textPrimary.withOpacity(0.6), fontSize: 11),
                    ),
                  ),
                  if (_paymentMethod == 'cash') ...[
                    Padding(
                      padding: const EdgeInsets.only(left: 24.0, right: 12.0, top: 4.0),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: HotelTheme.primaryGold.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: HotelTheme.primaryGold.withOpacity(0.3)),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.payments_outlined, color: HotelTheme.primaryGold, size: 22),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                widget.bookingType == 'food'
                                    ? "Cash payment selected. Your order payment status will remain Pending until cash is collected on arrival."
                                    : "Pay in cash at the reception counter upon arrival.",
                                style: TextStyle(color: HotelTheme.textPrimary, fontSize: 12, height: 1.3),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ] else ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 6.0),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: HotelTheme.primaryGold.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: HotelTheme.primaryGold.withOpacity(0.25)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.info_outline_rounded, color: HotelTheme.primaryGold, size: 16),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _prepaymentRatio < 1.0
                                  ? "Online payment (Mobile Money or Card) is required for the 50% deposit. Remaining balance can be paid on delivery."
                                  : "Online payment (Mobile Money or Card) is required for full outside delivery prepayment.",
                              style: TextStyle(color: HotelTheme.textPrimary.withOpacity(0.8), fontSize: 11, height: 1.3),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                if (_gatewayError != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.redAccent.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.redAccent.withOpacity(0.5)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline, color: Colors.redAccent, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _gatewayError!,
                            style: const TextStyle(color: Colors.white, fontSize: 12, height: 1.3),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 28),

                // Checkout button
                InkWell(
                  onTap: _isCollectingGateway
                      ? null
                      : () async {
                          final state = AppStateProvider.of(context);
                          if (!state.isLoggedIn) {
                            final authed = await GuestAuthSheet.show(
                              context,
                              title: "Sign In to Confirm Payment",
                              message: "Please log in or create an account to finalize your reservation payment.",
                            );
                            if (!authed && !state.isLoggedIn) return;
                          }
                          if (!mounted) return;
                          if (!_formKey.currentState!.validate()) return;

                          final Map<String, dynamic> pDetails = {};
                          if (_isCompanyBooking || _paymentMethod == 'invoice') {
                            pDetails['is_company'] = true;
                            pDetails['company_name'] = _companyNameController.text.trim();
                            pDetails['tax_id'] = _companyTaxIdController.text.trim();
                            pDetails['company_address'] = _companyAddressController.text.trim();
                            pDetails['po_number'] = _poNumberController.text.trim();
                            pDetails['invoice_due'] = "Net 30 Days";
                          }

                          final double payableNow = widget.isOutsideDelivery
                              ? (widget.totalAmount * _prepaymentRatio)
                              : widget.totalAmount;

                          if (widget.isOutsideDelivery &&
                              _paymentMethod != 'mobile_money' &&
                              _paymentMethod != 'card_collections') {
                            setState(() {
                              _gatewayError =
                                  'Outside delivery orders require online payment (Mobile Money or Card) for the selected deposit before placing the order.';
                            });
                            return;
                          }

                          if ((_paymentMethod == 'mobile_money' && state.gatewayMobileMoneyMethods.isEmpty) ||
                              (_paymentMethod == 'card_collections' && state.gatewayCardMethod == null)) {
                            setState(() {
                              _gatewayError =
                                  'Online payment methods are still loading or unavailable. Tap Retry Gateway and try again.';
                            });
                            return;
                          }

                          if (_paymentMethod == 'mobile_money' || _paymentMethod == 'card_collections') {
                            if (_paymentMethod == 'card_collections') {
                              final billingError = validateHostedCardBillingInputs(
                                billingCity: _billingCityController.text,
                                billingState: _billingStateController.text,
                                billingCountry: _billingCountryController.text,
                              );
                              if (billingError != null) {
                                setState(() => _gatewayError = billingError);
                                return;
                              }
                            }

                            setState(() {
                              _isCollectingGateway = true;
                              _gatewayError = null;
                            });
                            try {
                              final providerCode = _paymentMethod == 'card_collections'
                                  ? 'card_collections'
                                  : _selectedGatewayMobileCode;
                              final (firstName, secondName) = splitCustomerFullName(_nameController.text);
                              final externalId = generateGatewayExternalId(
                                _paymentMethod == 'card_collections'
                                    ? '${widget.bookingType}-CARD'
                                    : widget.bookingType,
                              );

                              final int collectedAmount = payableNow.round() > 0 ? payableNow.round() : 1;
                              final initialResult = await state.collectPaymentWithGateway(
                                providerCode: providerCode,
                                amount: collectedAmount,
                                externalId: externalId,
                                customerPhone: _paymentMethod == 'mobile_money'
                                    ? _mmPhoneController.text.trim()
                                    : _phoneController.text.trim(),
                                customerEmail: _emailController.text.trim(),
                                customerFirstName: firstName,
                                customerSecondName: secondName,
                                customerCity: _billingCityController.text.trim(),
                                customerState: _billingStateController.text.trim(),
                                customerCountry: _billingCountryController.text.trim(),
                                currency: 'UGX',
                                description: 'Seyeya Courts ${widget.bookingType} checkout',
                              );

                              GatewayCollectResult result = initialResult;
                              if (mounted &&
                                  (initialResult.hasActionUrl ||
                                      (initialResult.isPending && initialResult.paymentId != null))) {
                                final checked = await GatewayPaymentStatusDialog.show(
                                  context,
                                  initialResult: initialResult,
                                );
                                if (!mounted) return;
                                if (checked == null) {
                                  setState(() {
                                    _isCollectingGateway = false;
                                    _gatewayError = 'Payment was not confirmed. Your booking/order was not submitted.';
                                  });
                                  return;
                                }
                                result = checked;
                              }

                              if (!result.isSuccess) {
                                if (!mounted) return;
                                setState(() {
                                  _isCollectingGateway = false;
                                  _gatewayError = result.isFailed
                                      ? (result.message ?? 'Payment failed. Your booking/order was not submitted.')
                                      : 'Payment has not been completed yet. Please complete payment before submitting.';
                                });
                                return;
                              }

                              final methodMeta = PaymentGatewayMethod.fromProviderCode(result.providerCode);
                              pDetails['gateway_collected'] = true;
                              pDetails['gateway_amount_collected'] = collectedAmount.toDouble();
                              pDetails['gateway_provider_code'] = result.providerCode;
                              pDetails['gateway_provider_name'] = methodMeta.displayName;
                              pDetails['gateway_status'] = result.status;
                              pDetails['gateway_payment_id'] = result.paymentId;
                              pDetails['gateway_action_url'] = result.actionUrl;
                              pDetails['gateway_external_id'] = result.externalId;
                              pDetails['gateway_result'] = result;

                              if (_paymentMethod == 'mobile_money') {
                                pDetails['mobile_money_provider'] = methodMeta.displayName;
                                pDetails['mobile_money_phone'] = normalizeUgandaPhone(_mmPhoneController.text.trim());
                              }
                            } catch (e) {
                              if (!mounted) return;
                              setState(() {
                                _isCollectingGateway = false;
                                _gatewayError = e.toString().replaceAll('Exception: ', '').trim();
                              });
                              return;
                            }
                          } else if (_paymentMethod == 'room_charge') {
                            pDetails['gateway_collected'] = false;
                            pDetails['room_number'] = _roomNumberController.text;
                          } else {
                            pDetails['gateway_collected'] = false;
                          }

                          if (widget.isOutsideDelivery) {
                            pDetails['is_outside_delivery'] = true;
                            pDetails['prepayment_percent'] = (_prepaymentRatio * 100).toInt();
                            pDetails['prepayment_amount'] =
                                pDetails['gateway_collected'] == true
                                    ? widget.totalAmount * _prepaymentRatio
                                    : 0.0;
                            pDetails['remaining_balance'] =
                                pDetails['gateway_collected'] == true
                                    ? widget.totalAmount * (1.0 - _prepaymentRatio)
                                    : widget.totalAmount;
                          }

                          if (!mounted) return;
                          Navigator.pop(context); // Dismiss sheet

                          widget.onConfirm(
                            ordererName: _nameController.text,
                            ordererPhone: _phoneController.text,
                            ordererEmail: _emailController.text,
                            paymentMethod: _paymentMethod,
                            paymentDetails: pDetails,
                          );
                        },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    height: 52,
                    decoration: BoxDecoration(
                      gradient: HotelTheme.goldGradient,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: HotelTheme.primaryGold.withOpacity(0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Center(
                      child: _isCollectingGateway
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Color(0xFF020617),
                              ),
                            )
                          : Text(
                              _paymentMethod == 'cash'
                                  ? "CONFIRM ORDER (PAY ON ARRIVAL)"
                                  : (widget.isOutsideDelivery && _prepaymentRatio < 1.0
                                      ? "PAY ${state.formatPrice(widget.totalAmount * _prepaymentRatio)} DEPOSIT NOW"
                                      : "PAY & CONFIRM ORDER"),
                              style: const TextStyle(
                                color: Color(0xFF020617),
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.0,
                                fontSize: 13,
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _buildInputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: HotelTheme.textMuted, fontSize: 12),
      filled: true,
      fillColor: Colors.white.withOpacity(0.03),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withOpacity(0.08)),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withOpacity(0.03)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: HotelTheme.primaryGold),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
    );
  }
}
