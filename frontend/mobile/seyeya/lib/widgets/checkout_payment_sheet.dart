import 'package:flutter/material.dart';
import '../theme/hotel_theme.dart';
import '../state/app_state.dart';

class CheckoutPaymentSheet extends StatefulWidget {
  final double totalAmount;
  final String bookingType; // 'food', 'room', 'conference'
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
    required this.onConfirm,
  });

  @override
  State<CheckoutPaymentSheet> createState() => _CheckoutPaymentSheetState();
}

class _CheckoutPaymentSheetState extends State<CheckoutPaymentSheet> {
  final _formKey = GlobalKey<FormState>();
  
  // Booking Account Mode: Company/Corporate vs Individual
  bool _isCompanyBooking = false;

  // Orderer Type: true for Myself, false for On behalf of someone else
  bool _isMyself = true;
  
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
  
  // Saved card selection
  PaymentCard? _selectedSavedCard;
  
  // New Card controllers
  final _holderController = TextEditingController();
  final _numberController = TextEditingController();
  final _expiryController = TextEditingController();
  final _cvvController = TextEditingController();
  
  // Room charge controller
  final _roomNumberController = TextEditingController(text: "402"); // default dummy room

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _phoneController = TextEditingController();
    _emailController = TextEditingController();
    
    // Set default payment method based on booking type
    if (widget.bookingType == 'conference') {
      _isCompanyBooking = true;
      _paymentMethod = 'invoice'; // Default for conference hall is Corporate Invoice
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
    if (_isMyself) {
      _nameController.text = state.userProfile.name;
      _phoneController.text = state.userProfile.phone;
      _emailController.text = state.userProfile.email;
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
    super.dispose();
  }

  void _onOrdererTypeChanged(bool isMyself) {
    setState(() {
      _isMyself = isMyself;
      if (_isMyself) {
        final state = AppStateProvider.of(context);
        _nameController.text = state.userProfile.name;
        _phoneController.text = state.userProfile.phone;
        _emailController.text = state.userProfile.email;
      } else {
        _nameController.clear();
        _phoneController.clear();
        _emailController.clear();
      }
    });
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

                // Section 1: Booking Category & Account Type
                Text(
                  "Booking Account Type",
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
                            _isCompanyBooking = true;
                            if (_paymentMethod != 'invoice' && _paymentMethod != 'saved_card' && _paymentMethod != 'new_card') {
                              _paymentMethod = 'invoice';
                            }
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                          decoration: BoxDecoration(
                            color: _isCompanyBooking ? HotelTheme.primaryGold.withOpacity(0.15) : Colors.white.withOpacity(0.02),
                            border: Border.all(color: _isCompanyBooking ? HotelTheme.primaryGold : Colors.white10),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.business_rounded, size: 16, color: _isCompanyBooking ? HotelTheme.primaryGold : HotelTheme.textSecondary),
                              const SizedBox(width: 6),
                              Text(
                                "Company Booking",
                                style: TextStyle(
                                  color: _isCompanyBooking ? HotelTheme.primaryGold : HotelTheme.textSecondary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InkWell(
                        onTap: () {
                          setState(() {
                            _isCompanyBooking = false;
                            if (_paymentMethod == 'invoice') {
                              _paymentMethod = 'room_charge';
                            }
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                          decoration: BoxDecoration(
                            color: !_isCompanyBooking ? HotelTheme.primaryGold.withOpacity(0.15) : Colors.white.withOpacity(0.02),
                            border: Border.all(color: !_isCompanyBooking ? HotelTheme.primaryGold : Colors.white10),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.person_rounded, size: 16, color: !_isCompanyBooking ? HotelTheme.primaryGold : HotelTheme.textSecondary),
                              const SizedBox(width: 6),
                              Text(
                                "Individual Booking",
                                style: TextStyle(
                                  color: !_isCompanyBooking ? HotelTheme.primaryGold : HotelTheme.textSecondary,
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
                const SizedBox(height: 16),

                // Corporate Details Fields
                if (_isCompanyBooking) ...[
                  TextFormField(
                    controller: _companyNameController,
                    style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13),
                    decoration: _buildInputDecoration("Company / Organization Name *"),
                    validator: (v) => _isCompanyBooking && (v == null || v.trim().isEmpty) ? 'Please enter company name' : null,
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

                // Orderer Contact Details
                Text(
                  _isCompanyBooking ? "Company Representative Contact" : "Orderer Contact Details",
                  style: TextStyle(
                    color: HotelTheme.textPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 12),

                // Selection Myself vs Someone else
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => _onOrdererTypeChanged(true),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: _isMyself
                                ? HotelTheme.primaryGold.withOpacity(0.15)
                                : Colors.white.withOpacity(0.02),
                            border: Border.all(
                              color: _isMyself
                                  ? HotelTheme.primaryGold
                                  : Colors.white10,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(
                            child: Text(
                              _isCompanyBooking ? "Current User Contact" : "For Myself",
                              style: TextStyle(
                                color: _isMyself ? HotelTheme.primaryGold : HotelTheme.textSecondary,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: InkWell(
                        onTap: () => _onOrdererTypeChanged(false),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: !_isMyself
                                ? HotelTheme.primaryGold.withOpacity(0.15)
                                : Colors.white.withOpacity(0.02),
                            border: Border.all(
                              color: !_isMyself
                                  ? HotelTheme.primaryGold
                                  : Colors.white10,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(
                            child: Text(
                              _isCompanyBooking ? "Custom Representative" : "On Behalf of Someone",
                              style: TextStyle(
                                color: !_isMyself ? HotelTheme.primaryGold : HotelTheme.textSecondary,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Orderer Fields
                TextFormField(
                  controller: _nameController,
                  enabled: !_isMyself,
                  style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13),
                  decoration: _buildInputDecoration("Full Name"),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter the name';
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
                        enabled: !_isMyself,
                        style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13),
                        keyboardType: TextInputType.phone,
                        decoration: _buildInputDecoration("Phone Number"),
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
                        enabled: !_isMyself,
                        style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13),
                        keyboardType: TextInputType.emailAddress,
                        decoration: _buildInputDecoration("Email Address"),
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
                
                const Divider(color: Colors.white10, height: 32),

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
                  onTap: () {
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
                      if (_paymentMethod == 'saved_card') {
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
                        "PAY & CONFIRM ORDER",
                        style: TextStyle(
                          color: const Color(0xFF020617),
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.0,
                          fontSize: 14,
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
