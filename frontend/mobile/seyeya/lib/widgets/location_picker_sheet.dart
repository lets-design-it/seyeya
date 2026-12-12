import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../theme/hotel_theme.dart';
import 'glass_widgets.dart';

class LocationPickerSheet extends StatefulWidget {
  final String initialLocation;
  final Function(String selectedAddress, Map<String, double> coords) onLocationSelected;

  const LocationPickerSheet({
    super.key,
    required this.initialLocation,
    required this.onLocationSelected,
  });

  static Future<void> show(
    BuildContext context, {
    required String initialLocation,
    required Function(String selectedAddress, Map<String, double> coords) onLocationSelected,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => LocationPickerSheet(
        initialLocation: initialLocation,
        onLocationSelected: onLocationSelected,
      ),
    );
  }

  @override
  State<LocationPickerSheet> createState() => _LocationPickerSheetState();
}

class _LocationPickerSheetState extends State<LocationPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  late String _selectedAddress;
  Offset _pinPosition = const Offset(180, 160);
  String _selectedCoordinates = "0.9401° N, 30.8126° E";

  List<Map<String, dynamic>> _suggestions = [];
  bool _isSearchingApi = false;
  Timer? _debounceTimer;

  void _updatePin(Offset newPos, [double? hLat, double? hLng]) {
    double hotelLat = hLat ?? 0.0;
    double hotelLng = hLng ?? 0.0;
    setState(() {
      _pinPosition = newPos;
      double lat = hotelLat - (newPos.dy - 160) * 0.0005;
      double lng = hotelLng + (newPos.dx - 180) * 0.0005;
      _selectedCoordinates = "${lat.abs().toStringAsFixed(4)}° ${lat >= 0 ? 'N' : 'S'}, ${lng.abs().toStringAsFixed(4)}° ${lng >= 0 ? 'E' : 'W'}";
    });
  }

  void _updatePinFromLatLng(double lat, double lng, [double? hLat, double? hLng]) {
    double hotelLat = hLat ?? lat;
    double hotelLng = hLng ?? lng;
    double dLat = hotelLat - lat;
    double dLng = lng - hotelLng;
    double dx = 180 + (dLng / 0.0005);
    double dy = 160 + (dLat / 0.0005);
    setState(() {
      _pinPosition = Offset(dx.clamp(30.0, 330.0), dy.clamp(30.0, 240.0));
    });
  }

  void _onSearchChanged(String query) {
    setState(() => _selectedAddress = query);
    _debounceTimer?.cancel();

    if (query.trim().length < 2) {
      setState(() => _suggestions = []);
      return;
    }

    _debounceTimer = Timer(const Duration(milliseconds: 350), () {
      _fetchGeocodingSuggestions(query.trim());
    });
  }

  Future<void> _fetchGeocodingSuggestions(String query) async {
    setState(() => _isSearchingApi = true);
    try {
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/search?q=${Uri.encodeComponent(query)}+Uganda&format=json&limit=5&countrycodes=ug',
      );
      final res = await http.get(url, headers: {'User-Agent': 'SeyeyaApp/1.0'}).timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final List list = json.decode(res.body);
        final results = <Map<String, dynamic>>[];
        for (var item in list) {
          final name = item['name']?.toString() ?? item['display_name']?.toString().split(',').first ?? query;
          final lat = double.tryParse(item['lat']?.toString() ?? '') ?? 0.940076;
          final lon = double.tryParse(item['lon']?.toString() ?? '') ?? 30.812564;
          final coordsStr = "${lat.abs().toStringAsFixed(4)}° ${lat >= 0 ? 'N' : 'S'}, ${lon.abs().toStringAsFixed(4)}° ${lon >= 0 ? 'E' : 'W'}";
          results.add({
            'name': name,
            'display_name': item['display_name'] ?? name,
            'lat': lat,
            'lng': lon,
            'coords': coordsStr,
          });
        }

        setState(() {
          _suggestions = results;
          _isSearchingApi = false;
        });
        return;
      }
    } catch (_) {
      // Fall back to curated local landmarks below
    }

    setState(() {
      _suggestions = [];
      _isSearchingApi = false;
    });
  }

  void _selectSuggestion(Map<String, dynamic> item) {
    HapticFeedback.selectionClick();
    FocusScope.of(context).unfocus();
    final name = item['name'] ?? item['display_name'] ?? _selectedAddress;
    final lat = double.tryParse(item['lat'].toString()) ?? 0.940076;
    final lng = double.tryParse(item['lng'].toString()) ?? 30.812564;
    final coords = item['coords'] ?? "${lat.abs().toStringAsFixed(4)}° ${lat >= 0 ? 'N' : 'S'}, ${lng.abs().toStringAsFixed(4)}° ${lng >= 0 ? 'E' : 'W'}";

    setState(() {
      _selectedAddress = name;
      _selectedCoordinates = coords;
      _searchController.text = name;
      _suggestions = [];
    });

    _updatePinFromLatLng(lat, lng);
  }

  @override
  void initState() {
    super.initState();
    _selectedAddress = widget.initialLocation.isNotEmpty && widget.initialLocation != "402"
        ? widget.initialLocation
        : "Seyeya Resort & Hotel";
    _searchController.text = _selectedAddress;
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final bottomInset = mediaQuery.viewInsets.bottom;
    final topPadding = mediaQuery.padding.top;
    final screenHeight = mediaQuery.size.height;

    final maxHeightAboveKeyboard = screenHeight - topPadding - bottomInset - 16;
    final sheetHeight = bottomInset > 0
        ? maxHeightAboveKeyboard.clamp(320.0, screenHeight * 0.92)
        : (screenHeight * 0.85);

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        height: sheetHeight,
        decoration: const BoxDecoration(
          color: Color(0xFF0F172A),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          bottom: bottomInset == 0,
          child: Column(
            children: [
              // Drag handle
              const SizedBox(height: 10),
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
              const SizedBox(height: 10),

              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Icon(Icons.map_rounded, color: HotelTheme.primaryGold, size: 22),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              "Outside Delivery Map",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 22),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // Search Field
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: TextField(
                  controller: _searchController,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => FocusScope.of(context).unfocus(),
                  onChanged: _onSearchChanged,
                  decoration: InputDecoration(
                    hintText: "Search street address or delivery landmark...",
                    hintStyle: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 12),
                    prefixIcon: Icon(Icons.search_rounded, color: HotelTheme.primaryGold, size: 20),
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_searchController.text.isNotEmpty)
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.clear_rounded, color: Colors.white54, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() {
                                _suggestions = [];
                                _isSearchingApi = false;
                              });
                            },
                          ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.my_location_rounded, color: Colors.white70, size: 20),
                          onPressed: () {
                            FocusScope.of(context).unfocus();
                            _updatePin(const Offset(180, 160));
                          },
                        ),
                      ],
                    ),
                    filled: true,
                    fillColor: Colors.white.withOpacity(0.08),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: Colors.white.withOpacity(0.15)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: HotelTheme.primaryGold),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Interactive Map Box with Suggestions Overlay
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Stack(
                      children: [
                        // Map Canvas
                        Positioned.fill(
                          child: GestureDetector(
                            onPanUpdate: (details) {
                              FocusScope.of(context).unfocus();
                              _updatePin(_pinPosition + details.delta);
                            },
                            onTapDown: (details) {
                              FocusScope.of(context).unfocus();
                              HapticFeedback.selectionClick();
                              _updatePin(details.localPosition);
                            },
                            child: Stack(
                              children: [
                                // Simulated Dark Satellite / Roads Map Canvas
                                Container(
                                  color: const Color(0xFF0F172A),
                                  child: CustomPaint(
                                    size: Size.infinite,
                                    painter: MapPainter(),
                                  ),
                                ),

                                // Location Drop Pin
                                Positioned(
                                  left: _pinPosition.dx - 20,
                                  top: _pinPosition.dy - 40,
                                  child: Column(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withOpacity(0.85),
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: HotelTheme.primaryGold),
                                        ),
                                        child: Text(
                                          _selectedAddress,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      Icon(
                                        Icons.location_on_rounded,
                                        color: HotelTheme.accentOrange,
                                        size: 38,
                                      ),
                                    ],
                                  ),
                                ),

                                // Map controls overlay
                                Positioned(
                                  bottom: 12,
                                  right: 12,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withOpacity(0.7),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: Colors.white12),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.gps_fixed_rounded, color: HotelTheme.primaryGold, size: 14),
                                        const SizedBox(width: 6),
                                        Text(
                                          "Tap anywhere to drop pin",
                                          style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 10),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // Suggestions Overlay
                        if (_isSearchingApi || _suggestions.isNotEmpty)
                          Positioned.fill(
                            child: Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFF1E293B).withOpacity(0.97),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: HotelTheme.primaryGold.withOpacity(0.5), width: 1.5),
                                boxShadow: const [
                                  BoxShadow(color: Colors.black54, blurRadius: 12, offset: Offset(0, 4)),
                                ],
                              ),
                              child: _isSearchingApi
                                  ? Padding(
                                      padding: const EdgeInsets.all(16.0),
                                      child: Row(
                                        children: [
                                          SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: HotelTheme.primaryGold,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          const Text(
                                            "Searching real-world locations...",
                                            style: TextStyle(color: Colors.white70, fontSize: 12),
                                          ),
                                        ],
                                      ),
                                    )
                                  : ListView.separated(
                                      padding: const EdgeInsets.symmetric(vertical: 6),
                                      itemCount: _suggestions.length,
                                      separatorBuilder: (context, index) => const Divider(color: Colors.white10, height: 1),
                                      itemBuilder: (context, index) {
                                        final item = _suggestions[index];
                                        return ListTile(
                                          dense: true,
                                          leading: Icon(Icons.location_on_rounded, color: HotelTheme.primaryGold, size: 18),
                                          title: Text(
                                            item['name'] ?? '',
                                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          subtitle: Text(
                                            item['display_name'] ?? item['coords'] ?? '',
                                            style: const TextStyle(color: Colors.white54, fontSize: 10),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          onTap: () => _selectSuggestion(item),
                                        );
                                      },
                                    ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Selected Info Card & Confirm Button
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: bottomInset > 0 ? 10 : 16,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.05),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.near_me_rounded, color: HotelTheme.primaryGold, size: 18),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _selectedAddress,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                              if (bottomInset == 0) ...[
                                const SizedBox(height: 2),
                                Text(
                                  "GPS: $_selectedCoordinates",
                                  style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 11),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: bottomInset > 0 ? 8 : 12),
                    GoldButton(
                      height: bottomInset > 0 ? 40 : 46,
                      width: double.infinity,
                      onTap: () {
                        final reg = RegExp(r'([\d\.]+)\s*°?\s*([NSEW])?\s*,\s*([\d\.]+)\s*°?\s*([NSEW])?');
                        final match = reg.firstMatch(_selectedCoordinates);
                        double lat = 0.0;
                        double lng = 0.0;
                        if (match != null) {
                          double val1 = double.tryParse(match.group(1) ?? '') ?? 0.0;
                          String dir1 = (match.group(2) ?? '').toUpperCase();
                          double val2 = double.tryParse(match.group(3) ?? '') ?? 0.0;
                          String dir2 = (match.group(4) ?? '').toUpperCase();
                          if (dir1 == 'E' || dir1 == 'W' || dir2 == 'N' || dir2 == 'S') {
                            lng = dir1 == 'W' ? -val1 : val1;
                            lat = dir2 == 'S' ? -val2 : val2;
                          } else {
                            lat = dir1 == 'S' ? -val1 : val1;
                            lng = dir2 == 'W' ? -val2 : val2;
                          }
                        }
                        widget.onLocationSelected(_selectedAddress, {'lat': lat, 'lng': lng});
                        Navigator.pop(context);
                      },
                      child: Text(
                        "CONFIRM THIS LOCATION",
                        style: TextStyle(
                          fontSize: bottomInset > 0 ? 12 : 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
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
}

// Custom Painter to render simulated map roads & landmarks
class MapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final roadPaint = Paint()
      ..color = Colors.white.withOpacity(0.08)
      ..strokeWidth = 5.0
      ..style = PaintingStyle.stroke;

    final mainHighwayPaint = Paint()
      ..color = const Color(0xFFD97706).withOpacity(0.3)
      ..strokeWidth = 8.0
      ..style = PaintingStyle.stroke;

    final waterPaint = Paint()
      ..color = const Color(0xFF1E3A8A).withOpacity(0.4)
      ..style = PaintingStyle.fill;

    // Draw lake/water area
    final waterPath = Path();
    waterPath.moveTo(0, size.height * 0.75);
    waterPath.quadraticBezierTo(size.width * 0.4, size.height * 0.65, size.width, size.height * 0.85);
    waterPath.lineTo(size.width, size.height);
    waterPath.lineTo(0, size.height);
    waterPath.close();
    canvas.drawPath(waterPath, waterPaint);

    // Draw grid roads
    final gridPath = Path();
    for (double i = 0; i < size.width; i += 50) {
      gridPath.moveTo(i, 0);
      gridPath.lineTo(i + 30, size.height);
    }
    for (double i = 0; i < size.height; i += 50) {
      gridPath.moveTo(0, i);
      gridPath.lineTo(size.width, i + 25);
    }
    canvas.drawPath(gridPath, roadPaint);

    // Main Express Highway
    final highwayPath = Path();
    highwayPath.moveTo(0, size.height * 0.35);
    highwayPath.quadraticBezierTo(size.width * 0.5, size.height * 0.55, size.width, size.height * 0.25);
    canvas.drawPath(highwayPath, mainHighwayPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
