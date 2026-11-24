import 'package:flutter/material.dart';
import '../theme/hotel_theme.dart';
import '../state/app_state.dart';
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

  // Saved card selection
  PaymentCard? _selectedSavedCard;
  
  // New Card controllers
  final _holderController = TextEditingController();
  final _numberController = TextEditingController();
  final _expiryController = TextEditingController();
  final _cvvController = TextEditingController();
  
  // Room charge controller
  final _roomNumberController = TextEditingController(text: "402"); // default dummy room

  // Mobile Money state & controller
  String _mobileMoneyProvider = 'MTN Mobile Money';
  final _mmPhoneController = TextEditingController();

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
    
    if (state.paymentCards.isNotEmpty && _selectedSavedCard == null && _paymentMethod != 'invoice') {
      _selectedSavedCard = state.paymentCards.first;
      if (widget.bookingType != 'conference') {
        _paymentMethod = 'saved_card';
      }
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
    _holderController.dispose();
    _numberController.dispose();
    _expiryController.dispose();
    _cvvController.dispose();
    _roomNumberController.dispose();
    _mmPhoneController.dispose();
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
                              if (_paymentMethod != 'invoice' && _paymentMethod != 'saved_card' && _paymentMethod != 'new_card') {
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
                                        if (_paymentMethod != 'invoice' && _paymentMethod != 'saved_card' && _paymentMethod != 'new_card') {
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
                Text(
                  "Select Payment Method",
                  style: TextStyle(
                    color: HotelTheme.textPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    letterSpacing: 0.5,
                  ),
                ),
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

                // Saved Cards selection if exists
                if (state.paymentCards.isNotEmpty) ...[
                  RadioListTile<String>(
                    value: 'saved_card',
                    groupValue: _paymentMethod,
                    onChanged: (val) => setState(() => _paymentMethod = val!),
                    activeColor: HotelTheme.primaryGold,
                    title: Text("Saved Card", style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13)),
                    subtitle: DropdownButtonHideUnderline(
                      child: DropdownButton<PaymentCard>(
                        value: _selectedSavedCard,
                        dropdownColor: HotelTheme.backgroundCards,
                        style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13),
                        items: state.paymentCards.map((card) {
                          return DropdownMenuItem<PaymentCard>(
                            value: card,
                            child: Text("${card.cardType} (${card.cardNumber})"),
                          );
                        }).toList(),
                        onChanged: _paymentMethod == 'saved_card'
                            ? (card) => setState(() => _selectedSavedCard = card)
                            : null,
                      ),
                    ),
                  ),
                ],

                // New Card Option
                RadioListTile<String>(
                  value: 'new_card',
                  groupValue: _paymentMethod,
                  onChanged: (val) => setState(() => _paymentMethod = val!),
                  activeColor: HotelTheme.primaryGold,
                  title: Text("New Credit/Debit Card", style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13)),
                ),
                if (_paymentMethod == 'new_card') ...[
                  Padding(
                    padding: const EdgeInsets.only(left: 24.0, right: 12.0, top: 4.0),
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _holderController,
                          style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13),
                          decoration: _buildInputDecoration("Cardholder Name"),
                          validator: (v) => _paymentMethod == 'new_card' && (v == null || v.isEmpty) ? 'Required' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _numberController,
                          style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13),
                          keyboardType: TextInputType.number,
                          decoration: _buildInputDecoration("Card Number"),
                          validator: (v) => _paymentMethod == 'new_card' && (v == null || v.isEmpty) ? 'Required' : null,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _expiryController,
                                style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13),
                                decoration: _buildInputDecoration("MM/YY"),
                                validator: (v) => _paymentMethod == 'new_card' && (v == null || v.isEmpty) ? 'Required' : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _cvvController,
                                style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13),
                                keyboardType: TextInputType.number,
                                obscureText: true,
                                decoration: _buildInputDecoration("CVV"),
                                validator: (v) => _paymentMethod == 'new_card' && (v == null || v.isEmpty) ? 'Required' : null,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],

                // Room Charge Option
                RadioListTile<String>(
                  value: 'room_charge',
                  groupValue: _paymentMethod,
                  onChanged: (val) => setState(() => _paymentMethod = val!),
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

                // Mobile Money (MTN / Airtel) Option
                RadioListTile<String>(
                  value: 'mobile_money',
                  groupValue: _paymentMethod,
                  onChanged: (val) {
                    setState(() {
                      _paymentMethod = val!;
                      if (_mmPhoneController.text.isEmpty && _phoneController.text.isNotEmpty) {
                        _mmPhoneController.text = _phoneController.text;
                      }
                    });
                  },
                  activeColor: HotelTheme.primaryGold,
                  title: Row(
                    children: [
                      Text(
                        "Mobile Money (MTN / Airtel)",
                        style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                      
                    ],
                  ),
                  subtitle: Text(
                    "Pay instantly via MTN MoMo or Airtel Money push prompt",
                    style: TextStyle(color: HotelTheme.textPrimary.withOpacity(0.6), fontSize: 11),
                  ),
                ),
                if (_paymentMethod == 'mobile_money') ...[
                  Padding(
                    padding: const EdgeInsets.only(left: 24.0, right: 12.0, top: 4.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: ChoiceChip(
                                label: const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.phone_android, size: 14, color: Colors.amber),
                                    SizedBox(width: 4),
                                    Text("MTN MoMo", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                  ],
                                ),
                                selected: _mobileMoneyProvider == 'MTN Mobile Money',
                                selectedColor: HotelTheme.primaryGold,
                                backgroundColor: Colors.white.withOpacity(0.05),
                                labelStyle: TextStyle(color: _mobileMoneyProvider == 'MTN Mobile Money' ? Colors.black : Colors.white),
                                onSelected: (sel) {
                                  if (sel) setState(() => _mobileMoneyProvider = 'MTN Mobile Money');
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ChoiceChip(
                                label: const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.phone_android, size: 14, color: Colors.redAccent),
                                    SizedBox(width: 4),
                                    Text("Airtel Money", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                  ],
                                ),
                                selected: _mobileMoneyProvider == 'Airtel Money',
                                selectedColor: HotelTheme.primaryGold,
                                backgroundColor: Colors.white.withOpacity(0.05),
                                labelStyle: TextStyle(color: _mobileMoneyProvider == 'Airtel Money' ? Colors.black : Colors.white),
                                onSelected: (sel) {
                                  if (sel) setState(() => _mobileMoneyProvider = 'Airtel Money');
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _mmPhoneController,
                          style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13),
                          keyboardType: TextInputType.phone,
                          decoration: _buildInputDecoration("Mobile Money Phone Number (e.g. 0771234567) *"),
                          validator: (v) => _paymentMethod == 'mobile_money' && (v == null || v.trim().isEmpty) ? 'Required' : null,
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

                // Cash on Delivery / Pay on Premises Option
                RadioListTile<String>(
                  value: 'cash',
                  groupValue: _paymentMethod,
                  onChanged: (val) => setState(() => _paymentMethod = val!),
                  activeColor: HotelTheme.primaryGold,
                  title: Text(
                    widget.bookingType == 'food' ? "Cash on Delivery (COD)" : "Pay at Reception Counter",
                    style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    widget.bookingType == 'food' 
                        ? "Pay cash directly to the courier or server upon arrival" 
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
                                  ? "Cash on Delivery (COD) selected. Please ensure you have exact cash ready for the delivery valet."
                                  : "Pay in cash at the reception counter upon arrival.",
                              style: TextStyle(color: HotelTheme.textPrimary, fontSize: 12, height: 1.3),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 32),

                // Checkout button
                InkWell(
                  onTap: () async {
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
                    if (_formKey.currentState!.validate()) {
                      final Map<String, dynamic> pDetails = {};
                      if (_isCompanyBooking || _paymentMethod == 'invoice') {
                        pDetails['is_company'] = true;
                        pDetails['company_name'] = _companyNameController.text.trim();
                        pDetails['tax_id'] = _companyTaxIdController.text.trim();
                        pDetails['company_address'] = _companyAddressController.text.trim();
                        pDetails['po_number'] = _poNumberController.text.trim();
                        pDetails['invoice_due'] = "Net 30 Days";
                      }
                      if (_paymentMethod == 'mobile_money') {
                        pDetails['mobile_money_provider'] = _mobileMoneyProvider;
                        pDetails['mobile_money_phone'] = _mmPhoneController.text.trim();
                      } else if (_paymentMethod == 'saved_card') {
                        pDetails['card_id'] = _selectedSavedCard?.id;
                        pDetails['card_summary'] = "${_selectedSavedCard?.cardType} (${_selectedSavedCard?.cardNumber})";
                      } else if (_paymentMethod == 'new_card') {
                        pDetails['cardholder'] = _holderController.text;
                        pDetails['card_number'] = _numberController.text.length > 4 
                            ? "**** **** **** ${_numberController.text.substring(_numberController.text.length - 4)}" 
                            : _numberController.text;
                      } else if (_paymentMethod == 'room_charge') {
                        pDetails['room_number'] = _roomNumberController.text;
                      }

                      if (widget.isOutsideDelivery) {
                        pDetails['is_outside_delivery'] = true;
                        pDetails['prepayment_percent'] = (_prepaymentRatio * 100).toInt();
                        pDetails['prepayment_amount'] = widget.totalAmount * _prepaymentRatio;
                        pDetails['remaining_balance'] = widget.totalAmount * (1.0 - _prepaymentRatio);
                      }

                      Navigator.pop(context); // Dismiss sheet
                      
                      widget.onConfirm(
                        ordererName: _nameController.text,
                        ordererPhone: _phoneController.text,
                        ordererEmail: _emailController.text,
                        paymentMethod: _paymentMethod,
                        paymentDetails: pDetails,
                      );
                    }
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
                      child: Text(
                        widget.isOutsideDelivery && _prepaymentRatio < 1.0
                            ? "PAY ${state.formatPrice(widget.totalAmount * _prepaymentRatio)} DEPOSIT NOW"
                            : "PAY & CONFIRM ORDER",
                        style: TextStyle(
                          color: const Color(0xFF020617),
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
