import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'asset_details_screen.dart';
import '../../services/maintenance_service.dart';

class AssetScanScreen extends StatefulWidget {
  final bool complaintMode;

  const AssetScanScreen({super.key, this.complaintMode = false});

  @override
  State<AssetScanScreen> createState() => _AssetScanScreenState();
}

class _AssetScanScreenState extends State<AssetScanScreen> {
  final MobileScannerController _controller = MobileScannerController();

  bool _checking = false;
  bool _found = false;

  String? _message;
  Map<String, dynamic>? _asset;

  Future<void> _verifyBarcode(String barcode) async {
    if (_checking || _found) return;

    setState(() {
      _checking = true;
      _message = 'Checking hospital asset register...';
    });

    try {
      final results = await MaintenanceService.searchAssets(barcode);

      final matches = results.where((asset) {
        return asset['barcode']?.toString().trim().toLowerCase() ==
            barcode.trim().toLowerCase();
      }).toList();

      if (!mounted) return;

      if (matches.isEmpty) {
        setState(() {
          _checking = false;
          _message = 'This barcode is not registered.';
        });
        return;
      }

      await _controller.stop();

      if (!mounted) return;

      setState(() {
        _asset = matches.first;
        _found = true;
        _checking = false;
        _message = 'Asset verified successfully.';
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _checking = false;
        _message = 'Unable to verify asset. Please try again.';
      });
    }
  }

  Future<void> _scanAgain() async {
    setState(() {
      _asset = null;
      _found = false;
      _message = null;
      _checking = false;
    });

    await _controller.start();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan Asset Barcode'),
        actions: [
          IconButton(
            onPressed: () => _controller.toggleTorch(),
            icon: const Icon(Icons.flash_on),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            flex: 3,
            child: _found
                ? const Center(
                    child: Icon(Icons.verified, color: Colors.green, size: 90),
                  )
                : MobileScanner(
                    controller: _controller,
                    onDetect: (capture) {
                      if (_checking || _found) return;

                      for (final barcode in capture.barcodes) {
                        final value = barcode.rawValue;

                        if (value != null && value.isNotEmpty) {
                          _verifyBarcode(value);
                          break;
                        }
                      }
                    },
                  ),
          ),
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: _found && _asset != null
                  ? _buildAssetDetails()
                  : _buildScannerStatus(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScannerStatus() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (_checking)
          const CircularProgressIndicator()
        else
          const Icon(Icons.qr_code_scanner, size: 42, color: Colors.blueGrey),
        const SizedBox(height: 12),
        Text(
          _message ?? 'Position the asset barcode inside the scanner.',
          textAlign: TextAlign.center,
        ),
        if (!_checking && _message != null) ...[
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: _scanAgain,
            child: const Text('Scan Again'),
          ),
        ],
      ],
    );
  }

  Widget _buildAssetDetails() {
    final asset = _asset!;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.verified, color: Colors.green),
            SizedBox(width: 8),
            Text(
              'Asset Verified Successfully',
              style: TextStyle(
                color: Colors.green,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        if (widget.complaintMode)
          FilledButton.icon(
            onPressed: () => Navigator.pop(context, asset),
            icon: const Icon(Icons.report_problem_outlined),
            label: const Text('Use for Complaint'),
          ),

        OutlinedButton.icon(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => AssetDetailsScreen(asset: asset),
              ),
            );
          },
          icon: const Icon(Icons.visibility_outlined),
          label: const Text('View Asset Details'),
        ),

        OutlinedButton.icon(
          onPressed: _scanAgain,
          icon: const Icon(Icons.qr_code_scanner),
          label: const Text('Scan Another Asset'),
        ),
      ],
    );
  }
}
