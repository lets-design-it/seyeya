import 'dart:async';
import 'dart:math' as math;
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/hotel_theme.dart';
import '../../widgets/glass_widgets.dart';
import '../../widgets/booking_success_dialog.dart';
import '../../widgets/checkout_payment_sheet.dart';
import '../../widgets/gateway_payment_dialogs.dart';
import '../../widgets/guest_auth_sheet.dart';
import '../../widgets/location_picker_sheet.dart';
import '../../state/app_state.dart';
import '../../models/food_item.dart';
import '../../models/payment_gateway.dart';
import '../../widgets/error_dialog.dart';
import '../main_navigation.dart';
import '../profile/profile_screen.dart';
import '../bookings/bookings_history_screen.dart';
import '../../widgets/luxury_notification_button.dart';

// ============================================================================
// LUXURY DINING DESIGN SYSTEM TOKENS
// ============================================================================
class DiningTheme {
  static const Color background = Color(0xFF0F172A); // Deep Obsidian
  static const Color surface = Color(0xFF1E293B);    // Elevated Slate Surface
  static const Color surfaceElevated = Color(0xFF334155);
  static const Color primaryGold = Color(0xFFD4AF37); // Luxury Warm Gold
  static const Color accentEmerald = Color(0xFF10B981);
  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textMuted = Color(0xFF94A3B8);
  static const Color borderLight = Color(0x1AFFFFFF);

  static const TextStyle titleLarge = TextStyle(
    color: textPrimary,
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
  );

  static const TextStyle titleMedium = TextStyle(
    color: textPrimary,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.3,
  );

  static const TextStyle bodySmall = TextStyle(
    color: textMuted,
    fontSize: 12,
    fontWeight: FontWeight.w400,
  );
}

// ============================================================================
// LOCATION SERVICE - IMPROVED
// ============================================================================
class LocationService {
  static const double EARTH_RADIUS_KM = 6371.0;
  
  // Haversine formula for accurate distance calculation
  static double calculateDistanceKm(double lat1, double lon1, double lat2, double lon2) {
    final lat1Rad = _toRadians(lat1);
    final lon1Rad = _toRadians(lon1);
    final lat2Rad = _toRadians(lat2);
    final lon2Rad = _toRadians(lon2);
    
    final dLat = lat2Rad - lat1Rad;
    final dLon = lon2Rad - lon1Rad;
    
    final a = math.pow(math.sin(dLat / 2), 2) +
              math.cos(lat1Rad) * math.cos(lat2Rad) *
              math.pow(math.sin(dLon / 2), 2);
    
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return EARTH_RADIUS_KM * c;
  }
  
  static double _toRadians(double degrees) => degrees * math.pi / 180.0;
  
  // Estimate delivery time based on distance and average speed
  static Duration estimateDeliveryTime(double distanceKm, {double speedKmh = 30}) {
    final hours = distanceKm / speedKmh;
    return Duration(minutes: (hours * 60).round());
  }
  
  // Format distance for display
  static String formatDistance(double km) {
    if (km < 1) {
      return '${(km * 1000).round()} m';
    }
    return '${km.toStringAsFixed(1)} km';
  }
  
  // Parse coordinates from various formats
  static Map<String, double>? extractCoordinates(String text) {
    if (text.isEmpty) return null;
    
    // Clean up the text
    final clean = text.replaceAll(RegExp(r'\s+'), ' ');
    
    // Try different coordinate formats
    final patterns = [
      // Decimal degrees: 0.123, 0.456 or 0.123°N, 0.456°E
      _CoordinatePattern(
        regex: RegExp(r'([-+]?\d*\.?\d+)\s*°?\s*([NSEW]?)\s*[,;]\s*([-+]?\d*\.?\d+)\s*°?\s*([NSEW]?)'),
        parse: (m) {
          double lat = double.tryParse(m.group(1)!) ?? 0.0;
          String latDir = (m.group(2) ?? '').toUpperCase();
          double lng = double.tryParse(m.group(3)!) ?? 0.0;
          String lngDir = (m.group(4) ?? '').toUpperCase();
          
          if (latDir == 'S') lat = -lat;
          if (lngDir == 'W') lng = -lng;
          
          return {'lat': lat, 'lng': lng};
        }
      ),
      // DMS format: 12°34'56"N, 123°45'67"E
      _CoordinatePattern(
        regex: RegExp(r'(\d+)°\s*(\d+)\x27?\s*(\d+)"?\s*([NSEW])\s*[,;]\s*(\d+)°\s*(\d+)\x27?\s*(\d+)"?\s*([NSEW])'),
        parse: (m) {
          double lat = _dmsToDecimal(
            int.parse(m.group(1)!),
            int.parse(m.group(2)!),
            int.parse(m.group(3)!),
            m.group(4)!
          );
          double lng = _dmsToDecimal(
            int.parse(m.group(5)!),
            int.parse(m.group(6)!),
            int.parse(m.group(7)!),
            m.group(8)!
          );
          return {'lat': lat, 'lng': lng};
        }
      ),
      // Simple number pairs: 0.123, 0.456
      _CoordinatePattern(
        regex: RegExp(r'([-+]?\d*\.?\d+)\s*[,;]\s*([-+]?\d*\.?\d+)'),
        parse: (m) {
          double lat = double.tryParse(m.group(1)!) ?? 0.0;
          double lng = double.tryParse(m.group(2)!) ?? 0.0;
          return {'lat': lat, 'lng': lng};
        }
      ),
    ];
    
    for (final pattern in patterns) {
      final match = pattern.regex.firstMatch(clean);
      if (match != null) {
        try {
          final result = pattern.parse(match);
          if (result != null) {
            final lat = result['lat']!;
            final lng = result['lng']!;
            // Validate coordinates
            if (lat.abs() <= 90.0 && lng.abs() <= 180.0 && (lat != 0.0 || lng != 0.0)) {
              return result;
            }
          }
        } catch (_) {}
      }
    }
    return null;
  }
  
  static double _dmsToDecimal(int degrees, int minutes, int seconds, String direction) {
    double decimal = degrees + minutes / 60.0 + seconds / 3600.0;
    if (direction == 'S' || direction == 'W') {
      decimal = -decimal;
    }
    return decimal;
  }
}

class _CoordinatePattern {
  final RegExp regex;
  final Map<String, double> Function(RegExpMatch) parse;
  
  _CoordinatePattern({required this.regex, required this.parse});
}

// ============================================================================
// DELIVERY ZONE MANAGER
// ============================================================================
class DeliveryZoneManager {
  static const List<DeliveryZone> DEFAULT_ZONES = [
    DeliveryZone(
      id: 'zone_central',
      name: 'Central',
      radiusKm: 5.0,
      baseFee: 5000,
      pricePerKm: 1000,
      minOrderAmount: 30000,
      etaMinutes: 15,
    ),
    DeliveryZone(
      id: 'zone_extended',
      name: 'Extended',
      radiusKm: 10.0,
      baseFee: 10000,
      pricePerKm: 1500,
      minOrderAmount: 50000,
      etaMinutes: 30,
    ),
    DeliveryZone(
      id: 'zone_premium',
      name: 'Premium',
      radiusKm: 20.0,
      baseFee: 20000,
      pricePerKm: 2000,
      minOrderAmount: 100000,
      etaMinutes: 45,
    ),
  ];

  static DeliveryZone? getDeliveryZone(
    double lat, 
    double lng, 
    double restaurantLat, 
    double restaurantLng,
    {List<DeliveryZone>? zones}
  ) {
    final distance = LocationService.calculateDistanceKm(
      lat, lng, restaurantLat, restaurantLng
    );
    
    final availableZones = zones ?? DEFAULT_ZONES;
    for (final zone in availableZones) {
      if (distance <= zone.radiusKm) {
        return zone.copyWith(actualDistance: distance);
      }
    }
    return null;
  }
  
  static bool isDeliverable(
    double lat, 
    double lng, 
    double restaurantLat, 
    double restaurantLng,
    {List<DeliveryZone>? zones}
  ) {
    return getDeliveryZone(lat, lng, restaurantLat, restaurantLng, zones: zones) != null;
  }
}

class DeliveryZone {
  final String id;
  final String name;
  final double radiusKm;
  final double baseFee;
  final double pricePerKm;
  final double minOrderAmount;
  final int etaMinutes;
  final double? actualDistance;
  
  const DeliveryZone({
    required this.id,
    required this.name,
    required this.radiusKm,
    required this.baseFee,
    required this.pricePerKm,
    required this.minOrderAmount,
    required this.etaMinutes,
    this.actualDistance,
  });
  
  double calculateFee() {
    if (actualDistance == null) return baseFee;
    return baseFee + (actualDistance! * pricePerKm);
  }
  
  DeliveryZone copyWith({double? actualDistance}) {
    return DeliveryZone(
      id: id,
      name: name,
      radiusKm: radiusKm,
      baseFee: baseFee,
      pricePerKm: pricePerKm,
      minOrderAmount: minOrderAmount,
      etaMinutes: etaMinutes,
      actualDistance: actualDistance ?? this.actualDistance,
    );
  }
}

// ============================================================================
// RECENT LOCATIONS SERVICE
// ============================================================================
class RecentLocationsService {
  static final List<Map<String, dynamic>> _locations = [];
  
  static Future<void> saveLocation(Map<String, dynamic> location) async {
    _locations.removeWhere((loc) => 
      loc['address'] == location['address'] ||
      (loc['lat'] == location['lat'] && loc['lng'] == location['lng'])
    );
    
    _locations.insert(0, {
      'address': location['address'] ?? 'Unknown',
      'lat': location['lat'] ?? 0.0,
      'lng': location['lng'] ?? 0.0,
      'timestamp': DateTime.now().toIso8601String(),
    });
    
    if (_locations.length > 20) {
      _locations.removeRange(20, _locations.length);
    }
  }
  
  static Future<List<Map<String, dynamic>>> getLocations() async {
    return List<Map<String, dynamic>>.from(_locations);
  }
  
  static Future<void> clearLocations() async {
    _locations.clear();
  }
}

// ============================================================================
// LOCATION AUTOCOMPLETE FIELD - IMPROVED
// ============================================================================
class LocationAutocompleteField extends StatefulWidget {
  final TextEditingController controller;
  final Function(String, Map<String, double>) onLocationSelected;
  final String? hintText;
  final List<Map<String, dynamic>>? suggestions;
  
  const LocationAutocompleteField({
    super.key,
    required this.controller,
    required this.onLocationSelected,
    this.hintText = "Search for delivery location...",
    this.suggestions,
  });

  @override
  State<LocationAutocompleteField> createState() => _LocationAutocompleteFieldState();
}

class _LocationAutocompleteFieldState extends State<LocationAutocompleteField> {
  final LayerLink _layerLink = LayerLink();
  OverlayEntry? _overlayEntry;
  bool _isOverlayVisible = false;
  List<Map<String, dynamic>> _currentSuggestions = [];
  Timer? _debounceTimer;
  
  // Mock locations - replace with actual API calls
  final List<Map<String, dynamic>> _mockLocations = [
    {
      'name': 'Seyeya Courts',
      'address': 'Kampala, Uganda',
      'lat': 0.313,
      'lng': 32.581,
      'type': 'Hotel',
    },
    {
      'name': 'Kampala City Center',
      'address': 'Kampala, Uganda',
      'lat': 0.315,
      'lng': 32.582,
      'type': 'City Center',
    },
    {
      'name': 'Naguru Estate',
      'address': 'Kampala, Uganda',
      'lat': 0.340,
      'lng': 32.590,
      'type': 'Residential',
    },
    {
      'name': 'Muyenga',
      'address': 'Kampala, Uganda',
      'lat': 0.300,
      'lng': 32.610,
      'type': 'Residential',
    },
    {
      'name': 'Kisaasi',
      'address': 'Kampala, Uganda',
      'lat': 0.360,
      'lng': 32.600,
      'type': 'Residential',
    },
  ];

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onSearchChanged);
    _loadRecentLocations();
  }

  void _loadRecentLocations() async {
    final recent = await RecentLocationsService.getLocations();
    if (mounted) {
      setState(() {
        _currentSuggestions = recent.map((loc) => {
          'name': loc['address'].split(',').first,
          'address': loc['address'],
          'lat': loc['lat'],
          'lng': loc['lng'],
          'type': 'Recent',
        }).toList();
      });
    }
  }

  void _onSearchChanged() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      final query = widget.controller.text;
      if (query.length > 1) {
        _searchLocations(query);
      } else {
        _hideOverlay();
        // Show recent locations when query is short
        if (_currentSuggestions.isNotEmpty && query.isEmpty) {
          _showOverlay(_currentSuggestions);
        }
      }
    });
  }

  void _searchLocations(String query) {
    // Combine mock locations with recent locations
    final allLocations = [
      ..._mockLocations,
      ..._currentSuggestions,
    ];
    
    final results = allLocations.where((loc) {
      final name = (loc['name'] ?? '').toLowerCase();
      final address = (loc['address'] ?? '').toLowerCase();
      final q = query.toLowerCase();
      return name.contains(q) || address.contains(q);
    }).toList();
    
    // Remove duplicates by address
    final uniqueResults = <Map<String, dynamic>>[];
    final seen = <String>{};
    for (final result in results) {
      final key = result['address'] ?? result['name'];
      if (!seen.contains(key)) {
        seen.add(key);
        uniqueResults.add(result);
      }
    }
    
    if (uniqueResults.isNotEmpty) {
      _showOverlay(uniqueResults);
    } else {
      _hideOverlay();
    }
  }

  void _showOverlay(List<Map<String, dynamic>> results) {
    if (_isOverlayVisible) {
      _overlayEntry?.remove();
      _overlayEntry = null;
      _isOverlayVisible = false;
    }
    
    _isOverlayVisible = true;
    _overlayEntry = _createOverlayEntry(results);
    Overlay.of(context).insert(_overlayEntry!);
  }

  OverlayEntry _createOverlayEntry(List<Map<String, dynamic>> results) {
    final RenderBox renderBox = context.findRenderObject() as RenderBox;
    final size = renderBox.size;
    final offset = renderBox.localToGlobal(Offset.zero);

    return OverlayEntry(
      builder: (context) => Positioned(
        left: offset.dx + 14,
        top: offset.dy + size.height + 8,
        width: size.width - 28,
        child: Material(
          elevation: 8,
          borderRadius: BorderRadius.circular(12),
          color: DiningTheme.surface,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 250),
            child: ListView(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              children: results.take(8).map((location) => ListTile(
                dense: true,
                leading: Icon(
                  location['type'] == 'Recent' ? Icons.history : Icons.location_on,
                  color: DiningTheme.primaryGold,
                  size: 18,
                ),
                title: Text(
                  location['name'] ?? location['address'] ?? 'Unknown',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  location['address'] ?? '',
                  style: const TextStyle(
                    color: DiningTheme.textMuted,
                    fontSize: 11,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: location['type'] == 'Recent'
                    ? IconButton(
                        icon: const Icon(Icons.close, color: Colors.white38, size: 16),
                        onPressed: () {
                          _removeRecentLocation(location);
                        },
                      )
                    : null,
                onTap: () {
                  widget.controller.text = location['address'] ?? location['name'] ?? '';
                  widget.onLocationSelected(
                    location['address'] ?? location['name'] ?? '',
                    {'lat': location['lat'] ?? 0.0, 'lng': location['lng'] ?? 0.0}
                  );
                  _hideOverlay();
                  
                  // Save to recent locations
                  RecentLocationsService.saveLocation({
                    'address': location['address'] ?? location['name'] ?? '',
                    'lat': location['lat'] ?? 0.0,
                    'lng': location['lng'] ?? 0.0,
                  });
                },
              )).toList(),
            ),
          ),
        ),
      ),
    );
  }

  void _removeRecentLocation(Map<String, dynamic> location) async {
    _loadRecentLocations();
  }

  void _hideOverlay() {
    if (_isOverlayVisible) {
      _overlayEntry?.remove();
      _overlayEntry = null;
      _isOverlayVisible = false;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onSearchChanged);
    _debounceTimer?.cancel();
    _hideOverlay();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CompositedTransformTarget(
      link: _layerLink,
      child: TextField(
        controller: widget.controller,
        style: const TextStyle(color: Colors.white, fontSize: 13),
        decoration: InputDecoration(
          hintText: widget.hintText,
          hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
          border: InputBorder.none,
          prefixIcon: const Icon(Icons.search, color: DiningTheme.primaryGold, size: 20),
          suffixIcon: widget.controller.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close, color: Colors.white38, size: 18),
                  onPressed: () {
                    widget.controller.clear();
                    _hideOverlay();
                  },
                )
              : null,
        ),
        onTap: () {
          if (widget.controller.text.isEmpty && _currentSuggestions.isNotEmpty) {
            _showOverlay(_currentSuggestions);
          }
        },
        onChanged: (_) => _onSearchChanged(),
      ),
    );
  }
}

// ============================================================================
// DELIVERY TRACKING WIDGET - IMPROVED
// ============================================================================
enum DeliveryStatus {
  preparing,
  ready,
  outForDelivery,
  arrived,
  delivered;
  
  String get displayName {
    switch (this) {
      case DeliveryStatus.preparing:
        return 'Preparing';
      case DeliveryStatus.ready:
        return 'Ready';
      case DeliveryStatus.outForDelivery:
        return 'Out for Delivery';
      case DeliveryStatus.arrived:
        return 'Arrived';
      case DeliveryStatus.delivered:
        return 'Delivered';
    }
  }
  
  IconData get icon {
    switch (this) {
      case DeliveryStatus.preparing:
        return Icons.restaurant;
      case DeliveryStatus.ready:
        return Icons.check_circle_outline;
      case DeliveryStatus.outForDelivery:
        return Icons.delivery_dining;
      case DeliveryStatus.arrived:
        return Icons.location_on;
      case DeliveryStatus.delivered:
        return Icons.celebration;
    }
  }
  
  Color get color {
    switch (this) {
      case DeliveryStatus.preparing:
        return Colors.orange;
      case DeliveryStatus.ready:
        return DiningTheme.primaryGold;
      case DeliveryStatus.outForDelivery:
        return Colors.blue;
      case DeliveryStatus.arrived:
        return DiningTheme.accentEmerald;
      case DeliveryStatus.delivered:
        return DiningTheme.accentEmerald;
    }
  }
}

class DeliveryTrackingWidget extends StatefulWidget {
  final String orderId;
  final double restaurantLat;
  final double restaurantLng;
  final double destinationLat;
  final double destinationLng;
  final Function(DeliveryStatus)? onStatusChange;
  
  const DeliveryTrackingWidget({
    super.key,
    required this.orderId,
    required this.restaurantLat,
    required this.restaurantLng,
    required this.destinationLat,
    required this.destinationLng,
    this.onStatusChange,
  });

  @override
  State<DeliveryTrackingWidget> createState() => _DeliveryTrackingWidgetState();
}

class _DeliveryTrackingWidgetState extends State<DeliveryTrackingWidget> with SingleTickerProviderStateMixin {
  DeliveryStatus _currentStatus = DeliveryStatus.preparing;
  double _progress = 0.0;
  Timer? _updateTimer;
  late AnimationController _pulseController;
  
  // Simulated delivery timeline
  final Map<DeliveryStatus, double> _statusProgress = {
    DeliveryStatus.preparing: 0.0,
    DeliveryStatus.ready: 0.2,
    DeliveryStatus.outForDelivery: 0.5,
    DeliveryStatus.arrived: 0.8,
    DeliveryStatus.delivered: 1.0,
  };
  
  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    
    _simulateDeliveryProgress();
  }
  
  void _simulateDeliveryProgress() {
    final totalSteps = _statusProgress.length;
    int currentStep = 0;
    final durationPerStep = const Duration(seconds: 4);
    
    _updateTimer = Timer.periodic(durationPerStep, (timer) {
      setState(() {
        currentStep++;
        if (currentStep >= totalSteps) {
          _currentStatus = DeliveryStatus.delivered;
          _progress = 1.0;
          timer.cancel();
          widget.onStatusChange?.call(_currentStatus);
        } else {
          _currentStatus = _statusProgress.keys.toList()[currentStep];
          _progress = _statusProgress[_currentStatus]!;
          widget.onStatusChange?.call(_currentStatus);
        }
      });
    });
  }
  
  @override
  void dispose() {
    _updateTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final distance = LocationService.calculateDistanceKm(
      widget.restaurantLat,
      widget.restaurantLng,
      widget.destinationLat,
      widget.destinationLng,
    );
    final eta = LocationService.estimateDeliveryTime(distance);
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: DiningTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DiningTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.delivery_dining,
                    color: DiningTheme.primaryGold,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Delivery Status',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
              _buildStatusChip(_currentStatus),
            ],
          ),
          
          const SizedBox(height: 12),
          
          // Progress bar
          Stack(
            children: [
              Container(
                height: 6,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 500),
                height: 6,
                width: _progress * MediaQuery.of(context).size.width * 0.8,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      DiningTheme.primaryGold,
                      DiningTheme.accentEmerald,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 12),
          
          // Milestones
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildMilestone('🍳', 'Preparing', _progress >= 0.1),
              _buildMilestone('✅', 'Ready', _progress >= 0.2),
              _buildMilestone('🚗', 'On the way', _progress >= 0.5),
              _buildMilestone('📍', 'Arrived', _progress >= 0.8),
              _buildMilestone('🎉', 'Delivered', _progress >= 1.0),
            ],
          ),
          
          const SizedBox(height: 12),
          
          // Status message & details
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: DiningTheme.background,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AnimatedBuilder(
                      animation: _pulseController,
                      builder: (context, child) {
                        return Icon(
                          _currentStatus.icon,
                          color: _currentStatus.color.withOpacity(0.5 + 0.5 * _pulseController.value),
                          size: 16,
                        );
                      },
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _getStatusMessage(_currentStatus),
                        style: const TextStyle(
                          color: DiningTheme.textPrimary,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_currentStatus != DeliveryStatus.delivered) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.route, color: DiningTheme.textMuted, size: 14),
                      const SizedBox(width: 4),
                      Text(
                        'Distance: ${LocationService.formatDistance(distance)}',
                        style: const TextStyle(color: DiningTheme.textMuted, fontSize: 12),
                      ),
                      const SizedBox(width: 12),
                      const Icon(Icons.access_time, color: DiningTheme.textMuted, size: 14),
                      const SizedBox(width: 4),
                      Text(
                        'ETA: ${eta.inMinutes} min',
                        style: const TextStyle(color: DiningTheme.textMuted, fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildMilestone(String icon, String label, bool isActive) {
    return Column(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isActive ? _currentStatus.color.withOpacity(0.2) : Colors.transparent,
            border: Border.all(
              color: isActive ? _currentStatus.color : Colors.white24,
              width: isActive ? 2 : 1,
            ),
          ),
          child: Opacity(
            opacity: isActive ? 1.0 : 0.4,
            child: Text(
              icon,
              style: TextStyle(
                fontSize: isActive ? 20 : 16,
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            color: isActive ? Colors.white : Colors.white38,
            fontSize: 9,
            fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ],
    );
  }
  
  Widget _buildStatusChip(DeliveryStatus status) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: status.color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: status.color.withOpacity(0.4)),
      ),
      child: Text(
        status.displayName,
        style: TextStyle(
          color: status.color,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
  
  String _getStatusMessage(DeliveryStatus status) {
    switch (status) {
      case DeliveryStatus.preparing:
        return 'Our kitchen is preparing your delicious meal...';
      case DeliveryStatus.ready:
        return 'Your order is ready and packaged for delivery!';
      case DeliveryStatus.outForDelivery:
        return 'Your order is on the way! Estimated arrival in ${LocationService.estimateDeliveryTime(
          LocationService.calculateDistanceKm(
            widget.restaurantLat,
            widget.restaurantLng,
            widget.destinationLat,
            widget.destinationLng,
          )
        ).inMinutes} minutes.';
      case DeliveryStatus.arrived:
        return 'Your order has arrived at the destination!';
      case DeliveryStatus.delivered:
        return '🎉 Your order has been delivered! Enjoy your meal!';
    }
  }
}

// ============================================================================
// DATA MODELS
// ============================================================================
class PromotionalPackage {
  final String id;
  final String title;
  final String subtitle;
  final String tag;
  final String priceText;
  final String description;
  final String imageUrl;
  final List<String> highlights;

  const PromotionalPackage({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.tag,
    required this.priceText,
    required this.description,
    required this.imageUrl,
    required this.highlights,
  });
}

const List<PromotionalPackage> _promotionalPackages = [
  PromotionalPackage(
    id: "promo_val",
    title: "Valentine's Romantic Dinner",
    subtitle: "5-Course Gourmet Candlelight Experience",
    tag: "VALENTINE'S SPECIAL",
    priceText: "\$180 / Couple",
    description:
        "Includes champagne toast, imported oysters, wagyu steak, live violin performance, and chocolate fondue dessert.",
    imageUrl:
        "https://images.unsplash.com/photo-1517248135467-4c7edcad34c4?auto=format&fit=crop&w=800&q=80",
    highlights: ["5-Course Dinner", "Champagne Bottle", "Live Music", "Private Cabana"],
  ),
  PromotionalPackage(
    id: "promo_xmas",
    title: "Grand Christmas Gala Dinner",
    subtitle: "Festive Buffet & Premium Wine Pairing",
    tag: "FESTIVE PROMO",
    priceText: "\$120 / Person",
    description:
        "Traditional roasted turkey with trimmings, fresh lobster bar, artisan cheeses, christmas pudding & free-flow house wines.",
    imageUrl:
        "https://images.unsplash.com/photo-1544025162-d76694265947?auto=format&fit=crop&w=800&q=80",
    highlights: ["Roasted Turkey", "Seafood Bar", "Wine Pairing", "Festive Choir"],
  ),
  PromotionalPackage(
    id: "promo_ny",
    title: "New Year's Eve Midnight Feast",
    subtitle: "Oceanfront Rooftop Party & Dinner",
    tag: "NEW YEAR SPECIAL",
    priceText: "\$220 / Person",
    description:
        "Multi-station gourmet dining, fireworks view over the ocean, live DJ performance, and complimentary midnight champagne.",
    imageUrl:
        "https://images.unsplash.com/photo-1555396273-367ea4eb4db5?auto=format&fit=crop&w=800&q=80",
    highlights: ["Ocean View Fireworks", "Live DJ Set", "Midnight Toast", "Seafood Buffet"],
  ),
  PromotionalPackage(
    id: "promo_sunset",
    title: "Sunset Wine & BBQ Cruise",
    subtitle: "Romantic Beachfront Barbecue Grill",
    tag: "WEEKEND EXCLUSIVE",
    priceText: "\$95 / Person",
    description:
        "Savor grilled jumbo prawns, tender lamb chops, and unlimited craft cocktails right on the beach at sunset.",
    imageUrl:
        "https://images.unsplash.com/photo-1550966871-3ed3cdb5ed0c?auto=format&fit=crop&w=800&q=80",
    highlights: ["Beach Barbecue", "Craft Cocktails", "Sunset Views", "Live Acoustic"],
  ),
];

enum DietaryPreference { all, vegetarian, vegan, glutenFree, keto, spicy }

class _DebouncedSearch {
  Timer? _timer;
  final Duration delay;
  final Function(String) onSearch;

  _DebouncedSearch({this.delay = const Duration(milliseconds: 300), required this.onSearch});

  void call(String query) {
    _timer?.cancel();
    _timer = Timer(delay, () => onSearch(query));
  }

  void dispose() {
    _timer?.cancel();
  }
}

// ============================================================================
// 1. RESTAURANT MENU SCREEN
// ============================================================================
class RestaurantMenuScreen extends StatefulWidget {
  const RestaurantMenuScreen({super.key});

  @override
  State<RestaurantMenuScreen> createState() => _RestaurantMenuScreenState();
}

class _RestaurantMenuScreenState extends State<RestaurantMenuScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  final ValueNotifier<MenuCategory?> _selectedCategoryNotifier = ValueNotifier<MenuCategory?>(null);
  String _searchQuery = "";
  bool _showFilters = false;
  bool _onlyVegetarian = false;
  bool _onlySpicy = false;
  DietaryPreference _selectedDietaryPref = DietaryPreference.all;
  RangeValues _priceRangeValues = const RangeValues(0, 1000000);
  final List<FoodItem> _recentlyViewedItems = [];

  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late final _DebouncedSearch _searchDebouncer;
  Timer? _pollingTimer;

  bool _isProgrammaticScroll = false;
  double _lastScrollOffset = 0.0;
  final GlobalKey _stickyHeaderKey = GlobalKey();
  final Map<int, GlobalKey> _categoryKeys = {};

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _searchDebouncer = _DebouncedSearch(
      onSearch: (query) {
        if (mounted) {
          setState(() {
            _searchQuery = query;
          });
        }
      },
    );

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final state = AppStateProvider.of(context);
      await state.fetchMenu();
    });

    _pollingTimer = Timer.periodic(const Duration(seconds: 60), (timer) {
      if (mounted) {
        AppStateProvider.of(context).fetchMenu(showLoadingSpinner: false);
      }
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _pollingTimer?.cancel();
    _searchDebouncer.dispose();
    _searchController.dispose();
    _scrollController.dispose();
    _selectedCategoryNotifier.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_isProgrammaticScroll) return;
    if (!_scrollController.hasClients) return;

    final currentOffset = _scrollController.offset;

    // Reset to "All Dishes" (null) when scrolled near the top banner
    if (currentOffset < 60) {
      if (_selectedCategoryNotifier.value != null) {
        _selectedCategoryNotifier.value = null;
      }
      return;
    }

    final state = AppStateProvider.of(context);
    final activeCategories = state.categories.where((cat) {
      final items = state.menu.where((m) => m.categoryId == cat.id);
      return items.isNotEmpty;
    }).toList();

    if (activeCategories.isEmpty) return;

    final stickyBox = _stickyHeaderKey.currentContext?.findRenderObject() as RenderBox?;
    final double stickyBottom = (stickyBox != null && stickyBox.attached)
        ? stickyBox.localToGlobal(Offset.zero).dy + stickyBox.size.height
        : 140.0;

    MenuCategory? newlyActiveCategory;

    // Evaluate category position by checking attached header render boxes
    for (int i = 0; i < activeCategories.length; i++) {
      final cat = activeCategories[i];
      final key = _categoryKeys[cat.id];
      final box = key?.currentContext?.findRenderObject() as RenderBox?;

      if (box != null && box.attached) {
        final catTop = box.localToGlobal(Offset.zero).dy;
        if (catTop <= stickyBottom + 30) {
          // This category header has reached or passed above the sticky category bar
          newlyActiveCategory = cat;
        } else {
          // This category header is still below the sticky bar.
          // If no later header was marked active, the active section is the preceding category.
          if (newlyActiveCategory == null && i > 0) {
            newlyActiveCategory = activeCategories[i - 1];
          }
          break;
        }
      }
    }

    // Fallback if headers are off-screen or unmounted
    if (newlyActiveCategory == null) {
      double headerOffset = _showFilters ? 380.0 : 200.0;
      double accumulated = headerOffset;
      for (final cat in activeCategories) {
        final itemsCount = state.menu.where((m) => m.categoryId == cat.id).length;
        double catHeight = 40.0 + (itemsCount * 125.0);
        if (currentOffset >= accumulated - 40) {
          newlyActiveCategory = cat;
        }
        accumulated += catHeight;
      }
    }

    newlyActiveCategory ??= activeCategories.first;

    if (_selectedCategoryNotifier.value?.id != newlyActiveCategory.id) {
      _selectedCategoryNotifier.value = newlyActiveCategory;
    }
  }

  void _scrollToCategory(MenuCategory? category, List<MenuCategory> activeCategories, Map<int, List<FoodItem>> itemsByCategory) {
    if (!_scrollController.hasClients) return;

    _isProgrammaticScroll = true;

    if (category == null) {
      _scrollController.animateTo(
        0.0,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      ).then((_) {
        Future.delayed(const Duration(milliseconds: 100), () {
          if (mounted) _isProgrammaticScroll = false;
        });
      });
      return;
    }

    final key = _categoryKeys[category.id];
    final box = key?.currentContext?.findRenderObject() as RenderBox?;
    final stickyBox = _stickyHeaderKey.currentContext?.findRenderObject() as RenderBox?;

    double targetOffset;

    if (box != null && box.attached && stickyBox != null && stickyBox.attached) {
      final categoryTop = box.localToGlobal(Offset.zero).dy;
      final stickyBottom = stickyBox.localToGlobal(Offset.zero).dy + stickyBox.size.height;
      final delta = categoryTop - stickyBottom;
      targetOffset = _scrollController.offset + delta;
    } else {
      double headerOffset = _showFilters ? 380.0 : 200.0;
      double accumulated = 0.0;

      for (final cat in activeCategories) {
        if (cat.id == category.id) break;
        final items = itemsByCategory[cat.id] ?? [];
        if (items.isNotEmpty) {
          accumulated += 40.0;
          accumulated += items.length * 110.0;
        }
      }

      targetOffset = headerOffset + accumulated;
    }

    _scrollController.animateTo(
      targetOffset.clamp(0.0, _scrollController.position.maxScrollExtent),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
    ).then((_) {
      Future.delayed(const Duration(milliseconds: 100), () {
        if (mounted) _isProgrammaticScroll = false;
      });
    });
  }

  List<Widget> _buildCategorizedMenuSlivers(AppState state, List<MenuCategory> activeCategories, Map<int, List<FoodItem>> itemsByCategory) {
    final List<Widget> slivers = [];

    for (final category in activeCategories) {
      final items = itemsByCategory[category.id] ?? [];
      if (items.isEmpty) continue;

      slivers.add(
        SliverToBoxAdapter(
          child: Container(
            key: _categoryKeys.putIfAbsent(category.id, () => GlobalKey()),
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
            child: Row(
              children: [
                Container(
                  width: 3,
                  height: 14,
                  decoration: BoxDecoration(
                    color: DiningTheme.primaryGold.withOpacity(0.7),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  category.name.toUpperCase(),
                  style: const TextStyle(
                    color: DiningTheme.textMuted,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  "(${items.length})",
                  style: TextStyle(
                    color: DiningTheme.textMuted.withOpacity(0.6),
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      slivers.add(_buildDishSliverList(items, state));
    }

    return slivers;
  }

  void _trackRecentlyViewed(FoodItem item) {
    if (!_recentlyViewedItems.any((e) => e.id == item.id)) {
      setState(() {
        _recentlyViewedItems.insert(0, item);
        if (_recentlyViewedItems.length > 5) {
          _recentlyViewedItems.removeLast();
        }
      });
    }
  }

  void _showBookTableDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (c) => BookingSuccessDialog(
        title: "Safari Table Reserved",
        subtitle: "We have reserved a premium savannah-view table for you.",
        bookingType: "table",
        details: const {
          "Location": "Seyeya Main Deck",
          "Guests": "2 Persons",
          "Time": "Today, 7:30 PM",
          "Status": "Confirmed",
        },
        onViewBookings: () => Navigator.pop(c),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final state = AppStateProvider.of(context);

    final filteredMenu = state.menu.where((item) {
      final matchesSearch = item.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          item.description.toLowerCase().contains(_searchQuery.toLowerCase());
      final matchesVegetarian = !_onlyVegetarian || item.isVegetarian;
      final matchesSpicy = !_onlySpicy || item.isSpicy;
      final matchesPrice =
          item.price >= _priceRangeValues.start && item.price <= _priceRangeValues.end;

      bool matchesDietary = true;
      if (_selectedDietaryPref == DietaryPreference.vegetarian) {
        matchesDietary = item.isVegetarian;
      }
      if (_selectedDietaryPref == DietaryPreference.vegan) {
        matchesDietary = item.isVegetarian;
      }
      if (_selectedDietaryPref == DietaryPreference.spicy) {
        matchesDietary = item.isSpicy;
      }

      return matchesSearch &&
          matchesVegetarian &&
          matchesSpicy &&
          matchesPrice &&
          matchesDietary;
    }).toList();

    final Map<int, List<FoodItem>> itemsByCategory = {};
    for (var cat in state.categories) {
      itemsByCategory[cat.id] = [];
    }
    for (var item in filteredMenu) {
      itemsByCategory.putIfAbsent(item.categoryId, () => []).add(item);
    }

    final activeCategories = state.categories.where((cat) {
      return itemsByCategory[cat.id]?.isNotEmpty ?? false;
    }).toList();

    if (_selectedCategoryNotifier.value != null && !activeCategories.any((cat) => cat.id == _selectedCategoryNotifier.value!.id)) {
      _selectedCategoryNotifier.value = activeCategories.isNotEmpty ? activeCategories.first : null;
    }

    return Scaffold(
      backgroundColor: DiningTheme.background,
      body: Stack(
        children: [
          RefreshIndicator(
            color: DiningTheme.primaryGold,
            backgroundColor: DiningTheme.surface,
            onRefresh: () async {
              await state.fetchMenu(showLoadingSpinner: false);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Menu refreshed!'),
                    duration: Duration(seconds: 1),
                    backgroundColor: DiningTheme.accentEmerald,
                  ),
                );
              }
            },
            child: CustomScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              slivers: [
                _buildSliverAppBar(context, state),
                SliverToBoxAdapter(
                  child: _buildSearchBarAndFilters(),
                ),
                if (_showFilters)
                  SliverToBoxAdapter(
                    child: _buildEnhancedFilterPanel(),
                  ),
                // if (_searchQuery.isEmpty && !state.isLoadingMenu)
                //   SliverToBoxAdapter(
                //     child: _buildCuratedExperiencesCarousel(state),
                //   ),
                if (!state.isLoadingMenu && activeCategories.isNotEmpty)
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _StickyCategoryHeaderDelegate(
                      headerKey: _stickyHeaderKey,
                      categories: activeCategories,
                      selectedCategoryNotifier: _selectedCategoryNotifier,
                      onCategorySelected: (cat) {
                        HapticFeedback.selectionClick();
                        _selectedCategoryNotifier.value = cat;
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) {
                            _scrollToCategory(cat, activeCategories, itemsByCategory);
                          }
                        });
                      },
                    ),
                  ),
                if (state.isLoadingMenu)
                  SliverToBoxAdapter(
                    child: _buildMenuShimmer(),
                  )
                else if (filteredMenu.isEmpty)
                  SliverToBoxAdapter(
                    child: _buildEmptyState("No culinary creations found.", "🍽️", state),
                  )
                else
                  ..._buildCategorizedMenuSlivers(state, activeCategories, itemsByCategory),
                const SliverToBoxAdapter(
                  child: SizedBox(height: 140),
                ),
              ],
            ),
          ),
          if (state.cartCount > 0)
            Positioned(
              bottom: 24,
              left: 16,
              right: 16,
              child: _buildFloatingCartDock(state),
            ),
        ],
      ),
    );
  }

  Widget _buildSliverAppBar(BuildContext context, AppState state) {
    return SliverAppBar(
      expandedHeight: 180,
      pinned: true,
      elevation: 0,
      automaticallyImplyLeading: false,
      backgroundColor: DiningTheme.background,
      actions: [
        GestureDetector(
          onTap: () {
            HapticFeedback.lightImpact();
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const ProfileScreen()),
            );
          },
          child: Container(
            margin: const EdgeInsets.only(right: 8),
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: DiningTheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: DiningTheme.borderLight),
            ),
            child: const Icon(Icons.person_outline_rounded, color: Colors.white, size: 20),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 8.0),
          child: LuxuryNotificationButton(
            size: 42,
            iconSize: 20,
            backgroundColor: DiningTheme.surface,
            border: Border.all(color: DiningTheme.borderLight),
          ),
        ),
        GestureDetector(
          onTap: () {
            HapticFeedback.lightImpact();
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const FoodCartScreen()),
            );
          },
          child: Container(
            margin: const EdgeInsets.only(right: 16),
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: DiningTheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: DiningTheme.borderLight),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Icon(Icons.shopping_bag_outlined, color: Colors.white, size: 20),
                if (state.cartCount > 0)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: DiningTheme.primaryGold,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '${state.cartCount}',
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        title: const Text(
          "Seyeya Dining",
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.white,
            letterSpacing: -0.3,
          ),
        ),
        background: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              "https://images.unsplash.com/photo-1517248135467-4c7edcad34c4?auto=format&fit=crop&w=1200&q=80",
              fit: BoxFit.cover,
            ),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withOpacity(0.35),
                    DiningTheme.background.withOpacity(0.85),
                    DiningTheme.background,
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBarAndFilters() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: Column(
        children: [
          Container(
            height: 48,
            decoration: BoxDecoration(
              color: DiningTheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: DiningTheme.borderLight),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                const Icon(Icons.search_rounded, color: DiningTheme.textMuted, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: (val) => _searchDebouncer(val),
                    style: const TextStyle(color: DiningTheme.textPrimary, fontSize: 13),
                    decoration: const InputDecoration(
                      hintText: "Search dishes, drinks, ingredients...",
                      hintStyle: TextStyle(color: DiningTheme.textMuted, fontSize: 13),
                      border: InputBorder.none,
                      isDense: true,
                    ),
                  ),
                ),
                if (_searchController.text.isNotEmpty)
                  GestureDetector(
                    onTap: () {
                      _searchController.clear();
                      setState(() => _searchQuery = "");
                    },
                    child: const Icon(Icons.close_rounded, color: DiningTheme.textMuted, size: 18),
                  ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => setState(() => _showFilters = !_showFilters),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: _showFilters ? DiningTheme.primaryGold : Colors.white.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.tune_rounded,
                      color: _showFilters ? Colors.black : DiningTheme.textMuted,
                      size: 18,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEnhancedFilterPanel() {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: DiningTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DiningTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Dietary Preferences',
            style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          _DietaryFilterChips(
            selected: _selectedDietaryPref,
            onChanged: (pref) {
              setState(() {
                _selectedDietaryPref = pref;
                if (pref == DietaryPreference.vegetarian) {
                  _onlyVegetarian = true;
                } else if (pref == DietaryPreference.spicy) {
                  _onlySpicy = true;
                } else {
                  _onlyVegetarian = false;
                  _onlySpicy = false;
                }
              });
            },
          ),
          const SizedBox(height: 14),
          const Text(
            'Price Range (UGX)',
            style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          _PriceRangeFilter(
            onChanged: (values) => setState(() => _priceRangeValues = values),
          ),
        ],
      ),
    );
  }

  Widget _buildCuratedExperiencesCarousel(AppState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 8, 20, 10),
          child: Text("Curated Dining Experiences", style: DiningTheme.titleMedium),
        ),
        SizedBox(
          height: 155,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _promotionalPackages.length,
            itemBuilder: (context, index) {
              final promo = _promotionalPackages[index];
              return _buildExperienceCard(promo, state);
            },
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildExperienceCard(PromotionalPackage package, AppState state) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        _showPackageDetailModal(context, package, state);
      },
      child: Container(
        width: 260,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          image: DecorationImage(image: NetworkImage(package.imageUrl), fit: BoxFit.cover),
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Colors.black.withOpacity(0.85)],
            ),
          ),
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: DiningTheme.primaryGold,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  package.tag,
                  style: const TextStyle(
                      fontSize: 9, fontWeight: FontWeight.bold, color: Colors.black),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                package.title,
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                package.priceText,
                style: const TextStyle(
                    color: DiningTheme.primaryGold, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showPackageDetailModal(
      BuildContext context, PromotionalPackage package, AppState state) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: DiningTheme.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.network(
                package.imageUrl,
                height: 180,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    package.title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
                Text(
                  package.priceText,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: DiningTheme.primaryGold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              package.description,
              style: const TextStyle(color: DiningTheme.textMuted, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: package.highlights
                  .map(
                    (h) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: DiningTheme.background,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        "✓ $h",
                        style: const TextStyle(fontSize: 11, color: Colors.white70),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  HapticFeedback.mediumImpact();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Reservation request sent for ${package.title}!'),
                      backgroundColor: DiningTheme.primaryGold,
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: DiningTheme.primaryGold,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text("RESERVE THIS PACKAGE",
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDishSliverList(List<FoodItem> items, AppState state) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final item = items[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: RepaintBoundary(
                child: _buildLuxuryDishCard(item, state),
              ),
            );
          },
          childCount: items.length,
        ),
      ),
    );
  }

  Widget _buildLuxuryDishCard(FoodItem item, AppState state) {
    return Container(
      decoration: BoxDecoration(
        color: DiningTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DiningTheme.borderLight),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          HapticFeedback.lightImpact();
          _trackRecentlyViewed(item);
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => FoodDetailScreen(foodItem: item)),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      item.imageUrl.isNotEmpty
                          ? item.imageUrl
                          : "https://images.unsplash.com/photo-1544025162-d76694265947?auto=format&fit=crop&w=400&q=80",
                      width: 96,
                      height: 96,
                      cacheWidth: 300,
                      cacheHeight: 300,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        height: 96,
                        width: 96,
                        color: DiningTheme.surfaceElevated,
                        child: const Icon(Icons.restaurant, color: Colors.grey, size: 32),
                      ),
                    ),
                  ),
                  if (item.isVegetarian || item.isSpicy)
                    Positioned(
                      top: 6,
                      left: 6,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          item.isVegetarian ? "🌱" : "🌶️",
                          style: const TextStyle(fontSize: 10),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            item.name,
                            style: const TextStyle(
                              color: DiningTheme.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          state.formatPrice(item.price),
                          style: const TextStyle(
                            color: DiningTheme.primaryGold,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.description,
                      style: DiningTheme.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.star_rounded, color: Colors.amber, size: 14),
                            const SizedBox(width: 2),
                            Text(
                              item.rating.toStringAsFixed(1),
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(width: 8),
                            const Icon(Icons.access_time, color: DiningTheme.textMuted, size: 12),
                            const SizedBox(width: 2),
                            Text(item.prepTime, style: DiningTheme.bodySmall),
                          ],
                        ),
                        GestureDetector(
                          onTap: () {
                            HapticFeedback.mediumImpact();
                            state.addToCart(item);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Added ${item.name} to cart!'),
                                backgroundColor: DiningTheme.primaryGold,
                                duration: const Duration(seconds: 1),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: DiningTheme.primaryGold,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.add, color: Colors.black, size: 14),
                                SizedBox(width: 2),
                                Text(
                                  "Add",
                                  style: TextStyle(
                                      color: Colors.black,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFloatingCartDock(AppState state) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: DiningTheme.surface.withOpacity(0.96),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: DiningTheme.primaryGold.withOpacity(0.4)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.5),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                Stack(
                  children: [
                    const Icon(Icons.shopping_bag_outlined, color: DiningTheme.primaryGold, size: 24),
                    Positioned(
                      right: 0,
                      top: 0,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(
                          color: DiningTheme.accentEmerald,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          "${state.cartCount}",
                          style: const TextStyle(
                              fontSize: 8, color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        "${state.cartCount} Courses Selected",
                        style: const TextStyle(
                            color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        "Delivering to Room 402",
                        style: const TextStyle(color: DiningTheme.textMuted, fontSize: 11),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          ElevatedButton(
            onPressed: () {
              HapticFeedback.mediumImpact();
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const FoodCartScreen()),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: DiningTheme.primaryGold,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            ),
            child: Row(
              children: [
                Text(
                  "View Cart • ${state.formatPrice(state.cartTotal)}",
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.arrow_forward_rounded, size: 14),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuShimmer() {
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 4,
      itemBuilder: (context, index) {
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: DiningTheme.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                height: 90,
                width: 90,
                decoration: BoxDecoration(
                  color: Colors.white10,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(height: 16, width: 130, color: Colors.white10),
                    const SizedBox(height: 8),
                    Container(height: 12, width: 90, color: Colors.white10),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(String message, String emoji, AppState state) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40.0),
        child: Column(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 48)),
            const SizedBox(height: 12),
            Text(
              message,
              style: const TextStyle(color: Colors.white70, fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  _searchQuery = '';
                  _searchController.clear();
                  _onlyVegetarian = false;
                  _onlySpicy = false;
                  _selectedDietaryPref = DietaryPreference.all;
                  _priceRangeValues = const RangeValues(0, 1000000);
                  _selectedCategoryNotifier.value = state.categories.isNotEmpty ? state.categories.first : null;
                });
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: DiningTheme.primaryGold,
                foregroundColor: Colors.black,
              ),
              child: const Text('Reset All Filters'),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// 2. PINNED CATEGORY HEADER DELEGATE
// ============================================================================
class _StickyCategoryHeaderDelegate extends SliverPersistentHeaderDelegate {
  final List<MenuCategory> categories;
  final ValueNotifier<MenuCategory?> selectedCategoryNotifier;
  final Function(MenuCategory?) onCategorySelected;
  final GlobalKey headerKey;

  _StickyCategoryHeaderDelegate({
    required this.categories,
    required this.selectedCategoryNotifier,
    required this.onCategorySelected,
    required this.headerKey,
  });

  @override
  double get minExtent => 50;
  @override
  double get maxExtent => 50;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      key: headerKey,
      color: DiningTheme.background,
      child: _CategoryTabBar(
        categories: categories,
        selectedCategoryNotifier: selectedCategoryNotifier,
        onCategorySelected: onCategorySelected,
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _StickyCategoryHeaderDelegate oldDelegate) {
    return !listEquals(oldDelegate.categories, categories);
  }
}

class _CategoryTabBar extends StatefulWidget {
  final List<MenuCategory> categories;
  final ValueNotifier<MenuCategory?> selectedCategoryNotifier;
  final Function(MenuCategory?) onCategorySelected;

  const _CategoryTabBar({
    super.key,
    required this.categories,
    required this.selectedCategoryNotifier,
    required this.onCategorySelected,
  });

  @override
  State<_CategoryTabBar> createState() => _CategoryTabBarState();
}

class _CategoryTabBarState extends State<_CategoryTabBar> {
  final Map<int?, GlobalKey> _chipKeys = {};

  @override
  void initState() {
    super.initState();
    _chipKeys[null] = GlobalKey();
    for (var cat in widget.categories) {
      _chipKeys[cat.id] = GlobalKey();
    }
    widget.selectedCategoryNotifier.addListener(_onSelectedCategoryChanged);
  }

  @override
  void dispose() {
    widget.selectedCategoryNotifier.removeListener(_onSelectedCategoryChanged);
    super.dispose();
  }

  void _onSelectedCategoryChanged() {
    _scrollToChip(widget.selectedCategoryNotifier.value);
  }

  void _scrollToChip(MenuCategory? category) {
    final key = _chipKeys[category?.id];
    if (key?.currentContext != null) {
      Scrollable.ensureVisible(
        key!.currentContext!,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
        alignment: 0.5,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<MenuCategory?>(
      valueListenable: widget.selectedCategoryNotifier,
      builder: (context, selectedCategory, child) {
        return ListView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          children: [
            Padding(
              key: _chipKeys[null] ??= GlobalKey(),
              padding: const EdgeInsets.only(right: 8),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => widget.onCategorySelected(null),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: selectedCategory == null ? DiningTheme.primaryGold : DiningTheme.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: selectedCategory == null
                            ? DiningTheme.primaryGold
                            : DiningTheme.borderLight,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        "All Dishes",
                        style: TextStyle(
                          color: selectedCategory == null ? Colors.black : DiningTheme.textMuted,
                          fontSize: 12,
                          fontWeight: selectedCategory == null ? FontWeight.bold : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            ...widget.categories.map((cat) {
              final isSelected = selectedCategory?.id == cat.id;
              return Padding(
                key: _chipKeys[cat.id] ??= GlobalKey(),
                padding: const EdgeInsets.only(right: 8),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => widget.onCategorySelected(cat),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: isSelected ? DiningTheme.primaryGold : DiningTheme.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isSelected ? DiningTheme.primaryGold : DiningTheme.borderLight,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          cat.name,
                          style: TextStyle(
                            color: isSelected ? Colors.black : DiningTheme.textMuted,
                            fontSize: 12,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }
}

// ============================================================================
// 3. FOOD DETAIL SCREEN
// ============================================================================
class FoodDetailScreen extends StatefulWidget {
  final FoodItem foodItem;

  const FoodDetailScreen({super.key, required this.foodItem});

  @override
  State<FoodDetailScreen> createState() => _FoodDetailScreenState();
}

class _FoodDetailScreenState extends State<FoodDetailScreen> {
  int _quantity = 1;
  String _spiciness = "Medium";
  String _portion = "Regular";
  final TextEditingController _notesController = TextEditingController();
  MenuChoice? _selectedChoice;
  MenuAccompaniment? _selectedAccompaniment;
  final List<MenuExtra> _selectedExtras = [];

  @override
  void initState() {
    super.initState();
    if (widget.foodItem.choices.isNotEmpty) {
      _selectedChoice = widget.foodItem.choices.first;
    }
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    double basePrice = widget.foodItem.price;
    if (_selectedChoice != null) {
      basePrice += _selectedChoice!.price;
    }
    if (_selectedAccompaniment != null) {
      basePrice += _selectedAccompaniment!.price;
    }
    for (var extra in _selectedExtras) {
      basePrice += extra.price;
    }
    final portionMarkup = _portion == "Large" ? 8.0 : 0.0;
    final finalPrice = (basePrice + portionMarkup) * _quantity;

    return Scaffold(
      backgroundColor: DiningTheme.background,
      body: Stack(
        children: [
          SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    Image.network(
                      widget.foodItem.imageUrl,
                      height: 300,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        height: 300,
                        color: DiningTheme.surface,
                        child: const Center(
                          child: Icon(Icons.restaurant_menu,
                              color: DiningTheme.primaryGold, size: 64),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 44,
                      left: 16,
                      child: CircleAvatar(
                        backgroundColor: Colors.black.withOpacity(0.5),
                        child: IconButton(
                          icon: const Icon(Icons.arrow_back, color: Colors.white),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              widget.foodItem.name,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ),
                          Text(
                            state.formatPrice(widget.foodItem.price),
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: DiningTheme.primaryGold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        widget.foodItem.description,
                        style: const TextStyle(
                            color: DiningTheme.textMuted, height: 1.4, fontSize: 13),
                      ),
                      const SizedBox(height: 20),
                      if (widget.foodItem.choices.isNotEmpty) ...[
                        const Text("Customize Style",
                            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                        const SizedBox(height: 8),
                        ...widget.foodItem.choices.map((choice) {
                          final isSel = _selectedChoice?.id == choice.id;
                          return GestureDetector(
                            onTap: () => setState(() => _selectedChoice = choice),
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: isSel
                                    ? DiningTheme.primaryGold.withOpacity(0.15)
                                    : DiningTheme.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isSel ? DiningTheme.primaryGold : DiningTheme.borderLight,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    choice.name,
                                    style: TextStyle(
                                      color: isSel ? DiningTheme.primaryGold : Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  if (choice.price > 0)
                                    Text(
                                      "+${state.formatPrice(choice.price)}",
                                      style: const TextStyle(
                                        color: DiningTheme.primaryGold,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        }),
                        const SizedBox(height: 16),
                      ],
                      if (widget.foodItem.accompaniments.isNotEmpty) ...[
                        const Text(
                          "Select Side Dish",
                          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          decoration: BoxDecoration(
                            color: DiningTheme.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: DiningTheme.borderLight,
                              width: 1,
                            ),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<MenuAccompaniment?>(
                              value: widget.foodItem.accompaniments.any((a) => a.id == _selectedAccompaniment?.id)
                                  ? widget.foodItem.accompaniments.firstWhere((a) => a.id == _selectedAccompaniment?.id)
                                  : null,
                              isExpanded: true,
                              alignment: AlignmentDirectional.centerStart,
                              dropdownColor: DiningTheme.surface,
                              borderRadius: BorderRadius.circular(14),
                              hint: const Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  "Select Side Dish",
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              icon: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: DiningTheme.primaryGold,
                                size: 24,
                              ),
                              items: [
                                const DropdownMenuItem<MenuAccompaniment?>(
                                  value: null,
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      "Select Side Dish",
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                ),
                                ...widget.foodItem.accompaniments.map((acc) {
                                  return DropdownMenuItem<MenuAccompaniment?>(
                                    value: acc,
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      crossAxisAlignment: CrossAxisAlignment.center,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            acc.name,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w500,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (acc.price > 0) ...[
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: DiningTheme.primaryGold.withOpacity(0.15),
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(
                                                color: DiningTheme.primaryGold.withOpacity(0.4),
                                                width: 0.8,
                                              ),
                                            ),
                                            child: Text(
                                              "+${state.formatPrice(acc.price)}",
                                              style: const TextStyle(
                                                color: DiningTheme.primaryGold,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  );
                                }),
                              ],
                              selectedItemBuilder: (context) {
                                return [
                                  const Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      "Select Side Dish",
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  ...widget.foodItem.accompaniments.map((acc) {
                                    return Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            acc.name,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (acc.price > 0) ...[
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: DiningTheme.primaryGold.withOpacity(0.15),
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(
                                                color: DiningTheme.primaryGold.withOpacity(0.4),
                                                width: 0.8,
                                              ),
                                            ),
                                            child: Text(
                                              "+${state.formatPrice(acc.price)}",
                                              style: const TextStyle(
                                                color: DiningTheme.primaryGold,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    );
                                  }),
                                ];
                              },
                              onChanged: (newAcc) {
                                setState(() => _selectedAccompaniment = newAcc);
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (widget.foodItem.extras.isNotEmpty) ...[
                        const Text(
                          "Additional Items",
                          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        const SizedBox(height: 8),
                        ...widget.foodItem.extras.map((extra) {
                          final isSel = _selectedExtras.any((e) => e.id == extra.id);
                          return GestureDetector(
                            onTap: () {
                              setState(() {
                                if (isSel) {
                                  _selectedExtras.clear();
                                } else {
                                  _selectedExtras.clear();
                                  _selectedExtras.add(extra);
                                }
                              });
                            },
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                color: isSel
                                    ? DiningTheme.primaryGold.withOpacity(0.12)
                                    : DiningTheme.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isSel
                                      ? DiningTheme.primaryGold
                                      : DiningTheme.borderLight,
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 20,
                                    height: 20,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: isSel
                                            ? DiningTheme.primaryGold
                                            : Colors.white38,
                                        width: 2,
                                      ),
                                    ),
                                    child: isSel
                                        ? Center(
                                            child: Container(
                                              width: 10,
                                              height: 10,
                                              decoration: const BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: DiningTheme.primaryGold,
                                              ),
                                            ),
                                          )
                                        : null,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      extra.name,
                                      style: TextStyle(
                                        color: isSel ? Colors.white : Colors.white70,
                                        fontWeight: isSel ? FontWeight.w600 : FontWeight.w400,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  if (extra.price > 0)
                                    Text(
                                      "+${state.formatPrice(extra.price)}",
                                      style: const TextStyle(
                                        color: DiningTheme.primaryGold,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        }),
                        const SizedBox(height: 16),
                      ],
                      const Text("Special Requests / Allergy Info",
                          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                        decoration: BoxDecoration(
                          color: DiningTheme.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: DiningTheme.borderLight),
                        ),
                        child: TextField(
                          controller: _notesController,
                          style: const TextStyle(color: Colors.white, fontSize: 13),
                          decoration: const InputDecoration(
                            hintText: "E.g., Extra spicy, sauce on side, no onions...",
                            hintStyle: TextStyle(color: Colors.white38, fontSize: 12),
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text("Set Quantity",
                              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                          Row(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline,
                                    color: Colors.white70),
                                onPressed: _quantity > 1 ? () => setState(() => _quantity--) : null,
                              ),
                              Text(
                                "$_quantity",
                                style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white),
                              ),
                              IconButton(
                                icon: const Icon(Icons.add_circle_outline,
                                    color: DiningTheme.primaryGold),
                                onPressed: () => setState(() => _quantity++),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              color: DiningTheme.background,
              padding: const EdgeInsets.all(16.0),
              child: SafeArea(
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () {
                      final List<String> specList = [];
                      if (_portion != "Regular") specList.add("Portion: $_portion");
                      if (widget.foodItem.isSpicy) specList.add("Spicy: $_spiciness");
                      if (_notesController.text.trim().isNotEmpty) {
                        specList.add("Note: ${_notesController.text}");
                      }

                      final combinedNotes = specList.isEmpty ? null : specList.join(" | ");

                      state.addToCart(
                        widget.foodItem,
                        quantity: _quantity,
                        notes: combinedNotes,
                        selectedChoice: _selectedChoice,
                        selectedAccompaniment: _selectedAccompaniment,
                        selectedExtras: List.from(_selectedExtras),
                      );
                      Navigator.pop(context);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: DiningTheme.primaryGold,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: Text(
                      "Add to Dining Order • ${state.formatPrice(finalPrice)}",
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 4. FOOD CART SCREEN - IMPROVED WITH ALL DELIVERY FEATURES
// ============================================================================
class FoodCartScreen extends StatefulWidget {
  const FoodCartScreen({super.key});

  @override
  State<FoodCartScreen> createState() => _FoodCartScreenState();
}

class _FoodCartScreenState extends State<FoodCartScreen> {
  String _deliveryMethod = "Room Service";
  final TextEditingController _destinationController = TextEditingController(text: "402");
  Map<String, dynamic>? _backendDeliveryCalculation;
  bool _isCalculatingDelivery = false;
  String _lastCalculatedDestination = '';
  
  // Explicit coordinate & delivery state
  double? _deliveryLatitude;
  double? _deliveryLongitude;
  String? _deliveryAddress;
  
  // Delivery tracking state
  bool _showTracking = false;
  DeliveryZone? _selectedZone;

  @override
  void dispose() {
    _destinationController.dispose();
    super.dispose();
  }

  // ========================================================================
  // DELIVERY CALCULATION METHODS - CLEAN COORDINATE STATE
  // ========================================================================
  
  Future<void> _recalculateDeliveryWithBackend([AppState? state]) async {
    final appState = state ?? AppStateProvider.of(context);

    if (_deliveryMethod != "For Delivery") {
      return;
    }

    if (_deliveryLatitude == null || _deliveryLongitude == null) {
      setState(() {
        _backendDeliveryCalculation = null;
        _isCalculatingDelivery = false;
      });
      return;
    }

    final lat = _deliveryLatitude!;
    final lng = _deliveryLongitude!;

    setState(() {
      _isCalculatingDelivery = true;
    });

    try {
      final calc = await appState.calculateDeliveryPricing(
        deliveryLat: lat,
        deliveryLng: lng,
      );

      if (!mounted) return;

      setState(() {
        _backendDeliveryCalculation = calc;
        _isCalculatingDelivery = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _backendDeliveryCalculation = null;
        _isCalculatingDelivery = false;
      });

      debugPrint('Delivery pricing error: $e');
    }
  }

  double _calculateDeliveryFee(AppState state) {
    if (_deliveryMethod != "For Delivery") return 0.0;
    if (_deliveryLatitude == null || _deliveryLongitude == null) return 0.0;
    
    // Strictly return value from backend calculation
    if (_backendDeliveryCalculation != null) {
      final isDeliverable = _backendDeliveryCalculation!['is_deliverable'] == true;
      if (!isDeliverable) return 0.0;
      final rawCharge = _backendDeliveryCalculation!['delivery_charge'];
      if (rawCharge != null) {
        final ugxCharge = double.tryParse(rawCharge.toString()) ?? 0.0;
        return ugxCharge;
      }
    }
    
    return 0.0;
  }

  String _getDeliveryStatusMessage() {
    if (_deliveryMethod != "For Delivery") return '';
    
    if (_deliveryLatitude == null || _deliveryLongitude == null) {
      return '📍 Please select your delivery location using the search bar or Map Picker below.';
    }
    
    if (_isCalculatingDelivery) {
      return '⏳ Calculating delivery fee with backend...';
    }
    
    if (_backendDeliveryCalculation != null) {
      final isDeliverable = _backendDeliveryCalculation!['is_deliverable'] == true;
      final msg = _backendDeliveryCalculation!['message']?.toString() ?? '';
      final dist = _backendDeliveryCalculation!['distance_km']?.toString() ?? '';
      if (!isDeliverable) {
        return '⚠️ ${msg.isNotEmpty ? msg : "Location not deliverable."}';
      }
      return '✅ ${msg.isNotEmpty ? msg : "Delivery available!"}${dist.isNotEmpty ? " • $dist km" : ""}';
    }
    
    return '📍 Please select your delivery location.';
  }

  Widget _buildDeliveryTypeChip(String title, IconData icon) {
    final isSelected = _deliveryMethod == title;
    return GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() {
            _deliveryMethod = title;
            if (title == "Room Service") {
              if (_destinationController.text.contains("Table") || 
                  _destinationController.text.contains("°") ||
                  _destinationController.text.contains(",")) {
                _destinationController.text = "402";
              }
              _deliveryLatitude = null;
              _deliveryLongitude = null;
              _deliveryAddress = null;
              _selectedZone = null;
              _backendDeliveryCalculation = null;
            } else if (title == "Table") {
              if (_destinationController.text == "402" || 
                  _destinationController.text.contains("°") ||
                  _destinationController.text.contains(",")) {
                _destinationController.text = "Table #12";
              }
              _deliveryLatitude = null;
              _deliveryLongitude = null;
              _deliveryAddress = null;
              _selectedZone = null;
              _backendDeliveryCalculation = null;
            } else if (title == "For Delivery") {
              if (_destinationController.text == "402" || 
                  _destinationController.text.startsWith("Table")) {
                _destinationController.text = "";
              }
              _deliveryLatitude = null;
              _deliveryLongitude = null;
              _deliveryAddress = null;
              _selectedZone = null;
              _backendDeliveryCalculation = null;
            }
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? DiningTheme.primaryGold : DiningTheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? DiningTheme.primaryGold : DiningTheme.borderLight,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                color: isSelected ? Colors.black : Colors.white,
                size: 20,
              ),
              const SizedBox(height: 4),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isSelected ? Colors.black : Colors.white,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final itemsInclusiveTotal = state.cartTotal;
    final deliveryFee = _calculateDeliveryFee(state);
    final vatTax = state.calculateInclusiveVat(itemsInclusiveTotal);
    final subtotal = state.calculateNetSubtotal(itemsInclusiveTotal);
    final total = double.parse((itemsInclusiveTotal + deliveryFee).toStringAsFixed(2));
    final isDeliverable = _deliveryMethod != "For Delivery" ||
        (_deliveryLatitude != null &&
         _deliveryLongitude != null &&
         (_backendDeliveryCalculation == null || _backendDeliveryCalculation!['is_deliverable'] == true));
    final statusMessage = _getDeliveryStatusMessage();

    return Scaffold(
      backgroundColor: DiningTheme.background,
      appBar: AppBar(
        backgroundColor: DiningTheme.background,
        elevation: 0,
        title: const Text("DINING CART REVIEW",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        actions: [
          if (_deliveryMethod == "For Delivery" && isDeliverable)
            IconButton(
              icon: const Icon(Icons.track_changes, color: DiningTheme.primaryGold),
              onPressed: () {
                setState(() => _showTracking = !_showTracking);
              },
              tooltip: 'Track Delivery',
            ),
        ],
      ),
      body: state.cart.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.shopping_bag_outlined, size: 60, color: Colors.white30),
                  const SizedBox(height: 16),
                  const Text("Your dining cart is empty",
                      style: TextStyle(color: Colors.white70, fontSize: 16)),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      if (Navigator.canPop(context)) {
                        Navigator.pop(context);
                      } else {
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(
                              builder: (context) =>
                                  const MainNavigation(initialTab: 2)),
                          (route) => false,
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: DiningTheme.primaryGold,
                      foregroundColor: Colors.black,
                    ),
                    child: const Text("Back to Menu"),
                  ),
                ],
              ),
            )
          : Stack(
              children: [
                SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 180),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Cart Items
                      ...state.cart.map((item) => Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: DiningTheme.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: DiningTheme.borderLight),
                            ),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.network(
                                    item.foodItem.imageUrl,
                                    height: 55,
                                    width: 55,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) => Container(
                                      height: 55,
                                      width: 55,
                                      color: DiningTheme.surfaceElevated,
                                      child: const Icon(Icons.restaurant, color: Colors.white54),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.foodItem.name,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold, color: Colors.white),
                                      ),
                                      Text(
                                        state.formatPrice(item.unitPrice),
                                        style: const TextStyle(
                                            color: DiningTheme.primaryGold, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                                Row(
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.remove_circle_outline,
                                          color: Colors.white60, size: 20),
                                      onPressed: () => state.decrementCartItem(item),
                                    ),
                                    Text("${item.quantity}",
                                        style: const TextStyle(
                                            color: Colors.white, fontWeight: FontWeight.bold)),
                                    IconButton(
                                      icon: const Icon(Icons.add_circle_outline,
                                          color: DiningTheme.primaryGold, size: 20),
                                      onPressed: () => state.incrementCartItem(item),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          )),
                      const SizedBox(height: 16),

                      // Delivery Type & Location - IMPROVED
                      const Text("Delivery Type & Location",
                          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 14)),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: _buildDeliveryTypeChip("Room Service", Icons.king_bed_outlined)),
                          const SizedBox(width: 6),
                          Expanded(child: _buildDeliveryTypeChip("Table", Icons.table_restaurant_outlined)),
                          const SizedBox(width: 6),
                          Expanded(child: _buildDeliveryTypeChip("For Delivery", Icons.two_wheeler_outlined)),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Destination Input - IMPROVED with autocomplete
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                        decoration: BoxDecoration(
                          color: DiningTheme.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: DiningTheme.borderLight),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _deliveryMethod == "Room Service"
                                  ? Icons.meeting_room_rounded
                                  : (_deliveryMethod == "Table" ? Icons.table_bar_rounded : Icons.location_on_rounded),
                              color: DiningTheme.primaryGold,
                              size: 22,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _deliveryMethod == "For Delivery"
                                  ? LocationAutocompleteField(
                                      controller: _destinationController,
                                      onLocationSelected: (address, coords) {
                                        setState(() {
                                          _deliveryAddress = address;
                                          _deliveryLatitude = coords['lat'];
                                          _deliveryLongitude = coords['lng'];
                                          _destinationController.text = address;
                                          _lastCalculatedDestination = address;
                                          _backendDeliveryCalculation = null;
                                        });
                                        _recalculateDeliveryWithBackend(state);
                                      },
                                      hintText: "Search for delivery location...",
                                    )
                                  : TextField(
                                      controller: _destinationController,
                                      style: const TextStyle(color: Colors.white, fontSize: 13),
                                      onChanged: (val) {
                                        if (_deliveryMethod == "For Delivery") {
                                          setState(() {
                                            _deliveryLatitude = null;
                                            _deliveryLongitude = null;
                                            _deliveryAddress = null;
                                            _backendDeliveryCalculation = null;
                                          });
                                        }
                                      },
                                      decoration: InputDecoration(
                                        labelText: _deliveryMethod == "Room Service"
                                            ? "Suite / Room Number"
                                            : "Restaurant Table Number",
                                        labelStyle: const TextStyle(color: Colors.white60, fontSize: 12),
                                        border: InputBorder.none,
                                      ),
                                    ),
                            ),
                            if (_deliveryMethod == "For Delivery")
                              TextButton.icon(
                                onPressed: () {
                                  LocationPickerSheet.show(
                                    context,
                                    initialLocation: _destinationController.text,
                                    onLocationSelected: (address, coords) {
                                      setState(() {
                                        _deliveryAddress = address;
                                        _deliveryLatitude = coords['lat'];
                                        _deliveryLongitude = coords['lng'];
                                        _destinationController.text = address;
                                        _lastCalculatedDestination = address;
                                        _backendDeliveryCalculation = null;
                                      });
                                      _recalculateDeliveryWithBackend(state);
                                    },
                                  );
                                },
                                icon: const Icon(Icons.map_rounded, color: DiningTheme.primaryGold, size: 16),
                                label: const Text(
                                  "MAP",
                                  style: TextStyle(color: DiningTheme.primaryGold, fontWeight: FontWeight.bold, fontSize: 11),
                                ),
                              ),
                          ],
                        ),
                      ),

                      // Delivery Status Message - IMPROVED
                      if (_deliveryMethod == "For Delivery") ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: statusMessage.contains('✅') 
                                ? DiningTheme.accentEmerald.withOpacity(0.15)
                                : statusMessage.contains('⚠️')
                                    ? Colors.orange.withOpacity(0.15)
                                    : DiningTheme.primaryGold.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: statusMessage.contains('✅')
                                  ? DiningTheme.accentEmerald.withOpacity(0.4)
                                  : statusMessage.contains('⚠️')
                                      ? Colors.orange.withOpacity(0.4)
                                      : DiningTheme.primaryGold.withOpacity(0.4),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                statusMessage.contains('✅') 
                                    ? Icons.check_circle_rounded
                                    : statusMessage.contains('⚠️')
                                        ? Icons.warning_amber_rounded
                                        : Icons.location_searching_rounded,
                                color: statusMessage.contains('✅')
                                    ? DiningTheme.accentEmerald
                                    : statusMessage.contains('⚠️')
                                        ? Colors.orange
                                        : DiningTheme.primaryGold,
                                size: 22,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  statusMessage,
                                  style: const TextStyle(color: Colors.white, fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Delivery Tracking - NEW
                      if (_showTracking && _deliveryMethod == "For Delivery" && isDeliverable && _deliveryLatitude != null && _deliveryLongitude != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: DeliveryTrackingWidget(
                            orderId: 'DEL-${DateTime.now().millisecondsSinceEpoch}',
                            restaurantLat: state.activeDeliveryPricing?.restaurantLat ?? 0.0,
                            restaurantLng: state.activeDeliveryPricing?.restaurantLng ?? 0.0,
                            destinationLat: _deliveryLatitude!,
                            destinationLng: _deliveryLongitude!,
                            onStatusChange: (status) {
                              if (status == DeliveryStatus.delivered) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('🎉 Your order has been delivered! Enjoy your meal!'),
                                    backgroundColor: DiningTheme.accentEmerald,
                                    duration: Duration(seconds: 3),
                                  ),
                                );
                              }
                            },
                          ),
                        ),

                      const SizedBox(height: 20),

                      // Summary Invoice
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: DiningTheme.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: DiningTheme.borderLight),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text("Items Subtotal (Excl. VAT)",
                                    style: TextStyle(color: Colors.white70)),
                                Text(state.formatPrice(subtotal),
                                    style: const TextStyle(
                                        color: Colors.white, fontWeight: FontWeight.bold)),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _deliveryMethod == "For Delivery"
                                      ? "Delivery Fee"
                                      : "In-Room / Service Fee",
                                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                                ),
                                Text(
                                  _deliveryMethod == "For Delivery"
                                      ? (_deliveryLatitude == null || _deliveryLongitude == null
                                          ? "📍 Select Location"
                                          : (_isCalculatingDelivery
                                              ? "Calculating..."
                                              : (deliveryFee > 0 ? state.formatPrice(deliveryFee) : "0 UGX")))
                                      : "FREE (0 UGX)",
                                  style: TextStyle(
                                    color: (_deliveryMethod == "For Delivery" && deliveryFee > 0)
                                        ? Colors.white
                                        : DiningTheme.primaryGold,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            if (_backendDeliveryCalculation != null && _deliveryMethod == "For Delivery") ...[
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    "Distance: ${_backendDeliveryCalculation!['distance_km'] ?? '0'} km",
                                    style: const TextStyle(color: DiningTheme.textMuted, fontSize: 11),
                                  ),
                                  // Text(
                                  //   "${_backendDeliveryCalculation!['message'] ?? ''}",
                                  //   style: const TextStyle(color: DiningTheme.accentEmerald, fontSize: 11),
                                  // ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text("VAT Tax (${state.vatRate.toStringAsFixed(0)}% incl.)",
                                    style: const TextStyle(color: Colors.white70, fontSize: 12)),
                                Text(state.formatPrice(vatTax),
                                    style: const TextStyle(
                                        color: Colors.white, fontWeight: FontWeight.bold)),
                              ],
                            ),
                            const Divider(color: Colors.white10, height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text("Dining Total",
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16)),
                                Text(state.formatPrice(total),
                                    style: const TextStyle(
                                        color: DiningTheme.primaryGold,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 18)),
                              ],
                            ),
                            if (_deliveryMethod == "For Delivery") ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: DiningTheme.primaryGold.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: DiningTheme.primaryGold.withOpacity(0.3)),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.shield_outlined, color: DiningTheme.primaryGold, size: 18),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            "50% Prepayment Required for Delivery",
                                            style: TextStyle(color: DiningTheme.primaryGold, fontSize: 11, fontWeight: FontWeight.bold),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            "Minimum ${state.formatPrice(total * 0.5)} deposit required prior to dispatch.",
                                            style: const TextStyle(color: Colors.white70, fontSize: 10),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Bottom Action Button
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    color: DiningTheme.background,
                    padding: const EdgeInsets.all(16),
                    child: SafeArea(
                      child: SizedBox(
                        height: 52,
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: (_deliveryMethod == "For Delivery" && !isDeliverable)
                              ? null
                              : () async {
                                  final state = AppStateProvider.of(context);
                                  if (!state.isLoggedIn) {
                                    final authed = await GuestAuthSheet.show(
                                      context,
                                      title: "Sign In to Place Order",
                                      message: "Please log in or create an account to place your dining order and track kitchen preparation.",
                                    );
                                    if (!authed && !state.isLoggedIn) return;
                                  }
                                  if (!mounted) return;
                                  final dest = _destinationController.text.trim();
                                  final finalDest = dest.isEmpty ? "402" : dest;

                                  showModalBottomSheet(
                                    context: context,
                                    isScrollControlled: true,
                                    backgroundColor: Colors.transparent,
                                    builder: (sheetContext) {
                                      return CheckoutPaymentSheet(
                                        totalAmount: total,
                                        bookingType: 'food',
                                        isOutsideDelivery: _deliveryMethod == "For Delivery",
                                        onConfirm: ({
                                          required String ordererName,
                                          required String ordererPhone,
                                          required String ordererEmail,
                                          required String paymentMethod,
                                          required Map<String, dynamic> paymentDetails,
                                        }) async {
                                          BuildContext? progressCtx;
                                          showDialog(
                                            context: context,
                                            barrierDismissible: false,
                                            builder: (dialogCtx) {
                                              progressCtx = dialogCtx;
                                              return const Center(child: CircularProgressIndicator());
                                            },
                                          );

                                           try {
                                             double? paidAmt;
                                             String? payStatus;
                                             final prepPct = paymentDetails['prepayment_percent'] ?? 50;

                                             if (_deliveryMethod == "For Delivery") {
                                               if (paymentDetails['prepayment_amount'] is num) {
                                                 paidAmt = double.parse((paymentDetails['prepayment_amount'] as num).toDouble().toStringAsFixed(2));
                                               } else {
                                                 paidAmt = double.parse((total * (prepPct / 100.0)).toStringAsFixed(2));
                                               }
                                               payStatus = (paidAmt >= total - 0.01) ? "Paid" : "Partially Paid";
                                             } else {
                                               paidAmt = total;
                                               payStatus = "Paid";
                                             }

                                             final order = await state.placeFoodOrder(
                                               _deliveryMethod,
                                               finalDest,
                                               deliveryLat: _deliveryLatitude,
                                               deliveryLng: _deliveryLongitude,
                                               amountPaid: paidAmt,
                                               paymentMethod: paymentMethod,
                                               paymentStatus: payStatus,
                                             );

                                             // Unconditionally dismiss progress spinner
                                             if (progressCtx != null && progressCtx!.mounted) {
                                               Navigator.of(progressCtx!).pop();
                                             }

                                             // Clear cart after order is successfully placed
                                             state.clearCart();

                                             final foodSummaryMap = <String, String>{};
                                             foodSummaryMap["Order Reference"] = order.orderReference;
                                             for (var it in order.items) {
                                               foodSummaryMap[it.foodItem.name] =
                                                   "${it.quantity}x (${state.formatPrice(it.totalPrice)})";
                                             }
                                             foodSummaryMap["Subtotal"] = state.formatPrice(order.subtotal);
                                             if (order.deliveryFee > 0) {
                                               foodSummaryMap["Delivery Charge"] =
                                                   state.formatPrice(order.deliveryFee);
                                             }
                                             if (_selectedZone != null) {
                                               foodSummaryMap["Delivery Zone"] = _selectedZone!.name;
                                             }
                                             foodSummaryMap["VAT Tax (${state.vatRate.toStringAsFixed(0)}% incl.)"] = state.formatPrice(order.taxAmount);
                                             foodSummaryMap["Orderer"] = "$ordererName ($ordererPhone)";
                                             foodSummaryMap["Delivery Type"] = _deliveryMethod;
                                             foodSummaryMap["Destination"] = finalDest;
                                             if (paymentMethod == 'mobile_money') {
                                               final provider = paymentDetails['mobile_money_provider'] ?? 'Mobile Money';
                                               final phone = paymentDetails['mobile_money_phone'] ?? '';
                                               foodSummaryMap["Payment"] = "$provider ($phone)";
                                             } else if (paymentMethod == 'card_collections') {
                                               foodSummaryMap["Payment"] = paymentDetails['gateway_provider_name']?.toString() ?? 'Credit / Debit Card';
                                             } else {
                                               foodSummaryMap["Payment"] = paymentMethod.toUpperCase();
                                             }
                                             if (paymentDetails['gateway_payment_id'] != null) {
                                               foodSummaryMap["Gateway Ref"] = paymentDetails['gateway_payment_id'].toString();
                                             }
                                             if (paymentDetails['gateway_status'] != null) {
                                               foodSummaryMap["Gateway Status"] = paymentDetails['gateway_status'].toString().toUpperCase();
                                             }
                                             foodSummaryMap["Grand Total"] =
                                                 state.formatPrice(order.totalPrice);
                                             final double paidForReceipt = order.amountPaid > 0
                                                 ? order.amountPaid
                                                 : (paidAmt ?? 0.0);
                                             final double remBalForReceipt = order.balanceDue > 0
                                                 ? order.balanceDue
                                                 : (order.totalPrice - paidForReceipt).clamp(0.0, double.infinity);
                                             foodSummaryMap["Amount Paid"] = state.formatPrice(paidForReceipt);
                                             if (remBalForReceipt > 0.01) {
                                               foodSummaryMap["Balance Due"] = state.formatPrice(remBalForReceipt);
                                             }
                                             foodSummaryMap["Payment Status"] = order.paymentStatus;

                                             if (!mounted) return;

                                             final gwResult = paymentDetails['gateway_result'];
                                             if (gwResult is GatewayCollectResult && gwResult.hasActionUrl) {
                                               await GatewayActionUrlDialog.show(context, gwResult);
                                               if (!mounted) return;
                                             }

                                             showDialog(
                                               context: context,
                                               barrierDismissible: false,
                                               builder: (dialogCtx) => BookingSuccessDialog(
                                                 title: "Order Placed Successfully!",
                                                 subtitle: "Your meal is being prepared by our kitchen.",
                                                 bookingType: 'food',
                                                 details: foodSummaryMap,
                                                 onViewBookings: () {
                                                   Navigator.of(context).pushAndRemoveUntil(
                                                     MaterialPageRoute(
                                                         builder: (context) =>
                                                             const BookingsHistoryScreen()),
                                                     (route) => false,
                                                   );
                                                 },
                                               ),
                                             );
                                           } catch (e) {
                                             if (progressCtx != null && progressCtx!.mounted) {
                                               Navigator.of(progressCtx!).pop();
                                             }
                                             if (!context.mounted) return;
                                             ErrorDialog.show(context, e.toString().replaceAll("Exception: ", ""), title: "Order Failed");
                                           }
                                         },
                                      );
                                    },
                                  );
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: DiningTheme.primaryGold,
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                          child: Text(
                            _deliveryMethod == "For Delivery" && !isDeliverable
                                ? "Location Not Deliverable"
                                : "Place Culinary Order • ${state.formatPrice(total)}",
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

// ============================================================================
// 5. HELPER FILTER WIDGETS
// ============================================================================
class _PriceRangeFilter extends StatefulWidget {
  final Function(RangeValues) onChanged;
  const _PriceRangeFilter({required this.onChanged});

  @override
  State<_PriceRangeFilter> createState() => _PriceRangeFilterState();
}

class _PriceRangeFilterState extends State<_PriceRangeFilter> {
  RangeValues _values = const RangeValues(0, 1000000);

  @override
  Widget build(BuildContext context) {
    return RangeSlider(
      values: _values,
      min: 0,
      max: 1000000,
      divisions: 20,
      activeColor: DiningTheme.primaryGold,
      inactiveColor: Colors.white24,
      onChanged: (values) {
        setState(() => _values = values);
        widget.onChanged(values);
      },
    );
  }
}

class _DietaryFilterChips extends StatelessWidget {
  final DietaryPreference selected;
  final Function(DietaryPreference) onChanged;
  const _DietaryFilterChips({required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final preferences = {
      DietaryPreference.all: 'All',
      DietaryPreference.vegetarian: '🌱 Veg',
      DietaryPreference.vegan: '🌿 Vegan',
      DietaryPreference.glutenFree: '🥖 GF',
      DietaryPreference.keto: '🥩 Keto',
      DietaryPreference.spicy: '🌶️ Spicy',
    };

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: preferences.entries.map((entry) {
          final isSelected = selected == entry.key;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => onChanged(entry.key),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: isSelected ? DiningTheme.primaryGold : DiningTheme.background,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isSelected ? DiningTheme.primaryGold : DiningTheme.borderLight,
                  ),
                ),
                child: Text(
                  entry.value,
                  style: TextStyle(
                    color: isSelected ? Colors.black : Colors.white70,
                    fontSize: 11,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}