import 'package:flutter/material.dart';
import '../theme/hotel_theme.dart';
import '../state/app_state.dart';
import 'glass_widgets.dart';

class ServerSettingsDialog extends StatefulWidget {
  const ServerSettingsDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => const ServerSettingsDialog(),
    );
  }

  @override
  State<ServerSettingsDialog> createState() => _ServerSettingsDialogState();
}

class _ServerSettingsDialogState extends State<ServerSettingsDialog> {
  late TextEditingController _urlController;
  bool _isTesting = false;
  String? _statusMessage;
  bool _isSuccess = false;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: baseUrl);
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  void _applyUrl(String url) {
    setState(() {
      _urlController.text = url;
    });
  }

  Future<void> _testAndSave() async {
    final newUrl = _urlController.text.trim();
    if (newUrl.isEmpty) return;

    setState(() {
      _isTesting = true;
      _statusMessage = "Testing connection...";
      _isSuccess = false;
    });

    setCustomBaseUrl(newUrl);

    try {
      final state = AppStateProvider.of(context);
      await state.fetchRoomCategories();
      setState(() {
        _isTesting = false;
        _statusMessage = "Successfully connected to $newUrl!";
        _isSuccess = true;
      });
      Future.delayed(const Duration(milliseconds: 1200), () {
        if (mounted) Navigator.of(context).pop();
      });
    } catch (e) {
      setState(() {
        _isTesting = false;
        _statusMessage = "Failed to connect: $e";
        _isSuccess = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: GlassCard(
        blur: 25.0,
        radius: 24.0,
        padding: const EdgeInsets.all(24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.dns_rounded, color: HotelTheme.primaryGold, size: 26),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      "Server Connection",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                "Select or enter the host URL for the FastAPI backend server:",
                style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 13),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(
                    label: const Text("DigitalOcean Live (139.59.134.181)"),
                    onPressed: () => _applyUrl("http://139.59.134.181"),
                    backgroundColor: const Color(0xFFC8A95B).withValues(alpha: 0.25),
                    labelStyle: const TextStyle(color: Color(0xFFC8A95B), fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                  ActionChip(
                    label: const Text("ADB Reverse (127.0.0.1:8000)"),
                    onPressed: () => _applyUrl("http://127.0.0.1:8000"),
                    backgroundColor: Colors.white.withValues(alpha: 0.1),
                    labelStyle: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                  ActionChip(
                    label: const Text("Emulator (10.0.2.2:8000)"),
                    onPressed: () => _applyUrl("http://10.0.2.2:8000"),
                    backgroundColor: Colors.white.withValues(alpha: 0.1),
                    labelStyle: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                  ActionChip(
                    label: const Text("Wi-Fi IP (10.0.100.10:8000)"),
                    onPressed: () => _applyUrl("http://10.0.100.10:8000"),
                    backgroundColor: Colors.white.withValues(alpha: 0.1),
                    labelStyle: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _urlController,
                style: const TextStyle(color: Colors.white, fontSize: 14),
                decoration: InputDecoration(
                  labelText: "Base URL",
                  labelStyle: TextStyle(color: HotelTheme.primaryGold),
                  prefixIcon: Icon(Icons.link, color: HotelTheme.primaryGold),
                  filled: true,
                  fillColor: Colors.white.withOpacity(0.08),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: Colors.white.withOpacity(0.2)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: HotelTheme.primaryGold),
                  ),
                ),
              ),
              if (_statusMessage != null) ...[
                const SizedBox(height: 12),
                Text(
                  _statusMessage!,
                  style: TextStyle(
                    color: _isSuccess ? Colors.greenAccent : HotelTheme.accentOrange,
                    fontSize: 12,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text("CANCEL", style: TextStyle(color: Colors.white.withOpacity(0.7))),
                  ),
                  const SizedBox(width: 8),
                  GoldButton(
                    height: 42,
                    onTap: _isTesting ? () {} : () => _testAndSave(),
                    child: _isTesting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                          )
                        : const Text("SAVE & TEST"),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
