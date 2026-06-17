import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';


class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  MobileScannerController controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    facing: CameraFacing.back,
    torchEnabled: false,
  );

  bool isScanned = false;
  bool isPermissionGranted = false;

  @override
  void initState() {
    super.initState();
    _checkPermission();
  }

  Future<void> _checkPermission() async {
    final status = await Permission.camera.request();
    setState(() {
      isPermissionGranted = status.isGranted;
    });
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      extendBodyBehindAppBar: true,
      body: Stack(
        children: [
          // QR Scanner
          if (isPermissionGranted)
            MobileScanner(
              controller: controller,
              onDetect: (capture) {
                if (isScanned) return;
                
                final List<Barcode> barcodes = capture.barcodes;
                if (barcodes.isNotEmpty) {
                  setState(() {
                    isScanned = true;
                  });
                  final String code = barcodes.first.rawValue ?? 'Unknown';
                  debugPrint('Barcode found! $code');
                  
                // Show success and go back
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Scanned: $code'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
                
                Future.delayed(const Duration(seconds: 1), () {
                  if (mounted) Navigator.pop(context);
                });
                }
              },
            )
          else
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.camera_alt_rounded, color: Colors.white54, size: 64),
                  const SizedBox(height: 16),
                  const Text(
                    'Camera permission is required',
                    style: TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _checkPermission,
                    child: const Text('Grant Permission'),
                  ),
                ],
              ),
            ),
          
          // UI Overlay
          IgnorePointer(
            child: Column(
              children: [
                const SizedBox(height: 100),
                const Text(
                  'Scan Visitor QR Code',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Position QR code within the frame',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                  ),
                ),
                const Spacer(),
                
                // Scanning Frame
                Center(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 250,
                        height: 250,
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.white24, width: 1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      SizedBox(
                        width: 280,
                        height: 280,
                        child: Stack(
                          children: [
                            Positioned(top: 0, left: 0, child: _buildCorner(0)),
                            Positioned(top: 0, right: 0, child: _buildCorner(1)),
                            Positioned(bottom: 0, left: 0, child: _buildCorner(2)),
                            Positioned(bottom: 0, right: 0, child: _buildCorner(3)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(flex: 2),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCorner(int type) {
    const double length = 40;
    const double thickness = 4;
    const Color color = Colors.white;

    return SizedBox(
      width: length,
      height: length,
      child: Stack(
        children: [
          if (type == 0 || type == 1)
            Positioned(
              top: 0,
              left: type == 0 ? 0 : null,
              right: type == 1 ? 0 : null,
              child: Container(width: length, height: thickness, color: color),
            ),
          if (type == 0 || type == 2)
            Positioned(
              top: 0,
              left: 0,
              bottom: type == 2 ? 0 : null,
              child: Container(width: thickness, height: length, color: color),
            ),
          if (type == 1 || type == 3)
            Positioned(
              top: 0,
              right: 0,
              bottom: type == 3 ? 0 : null,
              child: Container(width: thickness, height: length, color: color),
            ),
          if (type == 2 || type == 3)
            Positioned(
              bottom: 0,
              left: type == 2 ? 0 : null,
              right: type == 3 ? 0 : null,
              child: Container(width: length, height: thickness, color: color),
            ),
        ],
      ),
    );
  }
}
