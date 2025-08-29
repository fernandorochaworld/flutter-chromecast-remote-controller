import 'dart:async';
import 'package:flutter/material.dart';
import '../models/chromecast_device.dart';
import '../services/device_discovery_service.dart';
import '../services/chromecast_service.dart';
import 'remote_control_screen.dart';

class DeviceListScreen extends StatefulWidget {
  const DeviceListScreen({super.key});

  @override
  State<DeviceListScreen> createState() => _DeviceListScreenState();
}

class _DeviceListScreenState extends State<DeviceListScreen> {
  final DeviceDiscoveryService _discoveryService = DeviceDiscoveryService();
  final ChromecastService _chromecastService = ChromecastService();
  List<ChromecastDevice> _devices = [];
  bool _isScanning = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _setupDiscoveryListener();
    _startDiscovery();
  }

  void _setupDiscoveryListener() {
    _discoveryService.devicesStream.listen(
      (devices) {
        if (mounted) {
          setState(() {
            _devices = devices;
            _errorMessage = null;
          });
        }
      },
      onError: (error) {
        if (mounted) {
          setState(() {
            _errorMessage = 'Discovery error: $error';
          });
        }
      },
    );
  }

  Future<void> _startDiscovery() async {
    setState(() {
      _isScanning = true;
      _errorMessage = null;
    });

    try {
      await _discoveryService.startDiscovery();
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to start discovery: $e';
      });
    } finally {
      setState(() {
        _isScanning = false;
      });
    }
  }

  Future<void> _connectToDevice(ChromecastDevice device) async {
    setState(() {
      _isScanning = true;
    });

    try {
      final connected = await _chromecastService.connect(device);
      
      if (connected && mounted) {
        // Check if device requires authentication
        if (!_chromecastService.isAuthenticated && _requiresAuthentication(device)) {
          // Show authentication dialog
          final authenticated = await _showAuthenticationDialog(device);
          if (!authenticated) {
            _showErrorSnackBar('Authentication failed for ${device.name}');
            return;
          }
        }
        
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => RemoteControlScreen(
              device: device,
              chromecastService: _chromecastService,
            ),
          ),
        );
      } else {
        _showErrorSnackBar('Failed to connect to ${device.name}');
      }
    } catch (e) {
      _showErrorSnackBar('Connection error: $e');
    } finally {
      setState(() {
        _isScanning = false;
      });
    }
  }

  bool _requiresAuthentication(ChromecastDevice device) {
    final deviceType = device.deviceType.toLowerCase();
    return deviceType.contains('google tv') || 
           deviceType.contains('android tv') ||
           deviceType.contains('nvidia shield');
  }

  Future<bool> _showAuthenticationDialog(ChromecastDevice device) async {
    final TextEditingController codeController = TextEditingController();
    final completer = Completer<bool>();
    
    // Listen for authentication codes from the device
    StreamSubscription<String?>? authSubscription;
    String? receivedCode;
    
    authSubscription = _chromecastService.authCodeStream.listen((code) {
      if (code != null) {
        receivedCode = code;
        codeController.text = code;
      }
    });

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text('Authenticate with ${device.name}'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'This ${device.deviceType} requires authentication to control it.',
                    style: const TextStyle(fontSize: 14),
                  ),
                  const SizedBox(height: 16),
                  if (receivedCode != null) ...[
                    const Text(
                      'Authentication code received:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        receivedCode!,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 2,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  const Text(
                    'Enter the code shown on your TV screen:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: codeController,
                    decoration: const InputDecoration(
                      labelText: 'Authentication Code',
                      hintText: 'e.g., 1234',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Look for a pairing code displayed on your TV screen. '
                    'This usually appears when a new device tries to connect.',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final code = codeController.text.trim();
                    if (code.isNotEmpty) {
                      final success = await _chromecastService.authenticateWithCode(code);
                      Navigator.of(context).pop(success);
                    }
                  },
                  child: const Text('Authenticate'),
                ),
              ],
            );
          },
        );
      },
    );
    
    authSubscription?.cancel();
    return result ?? false;
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      ),
    );
  }

  void _showAddDeviceDialog() {
    final TextEditingController ipController = TextEditingController();
    final TextEditingController nameController = TextEditingController();
    final TextEditingController portController = TextEditingController(text: '8009');

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Add Chromecast Device'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: ipController,
                decoration: const InputDecoration(
                  labelText: 'IP Address',
                  hintText: '192.168.1.100',
                ),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: portController,
                decoration: const InputDecoration(
                  labelText: 'Port',
                  hintText: '8009',
                ),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'Device Name (optional)',
                  hintText: 'Living Room TV',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                final ip = ipController.text.trim();
                final port = int.tryParse(portController.text.trim()) ?? 8009;
                final name = nameController.text.trim();
                
                if (ip.isNotEmpty && _isValidIP(ip)) {
                  _discoveryService.addManualDevice(
                    ip,
                    port: port,
                    name: name.isNotEmpty ? name : null,
                  );
                  Navigator.of(context).pop();
                } else {
                  _showErrorSnackBar('Please enter a valid IP address');
                }
              },
              child: const Text('Add'),
            ),
          ],
        );
      },
    );
  }

  bool _isValidIP(String ip) {
    final parts = ip.split('.');
    if (parts.length != 4) return false;
    
    for (final part in parts) {
      final num = int.tryParse(part);
      if (num == null || num < 0 || num > 255) return false;
    }
    
    return true;
  }

  @override
  void dispose() {
    _discoveryService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chromecast Remote'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          IconButton(
            icon: _isScanning
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
            onPressed: _isScanning ? null : _startDiscovery,
            tooltip: 'Refresh devices',
          ),
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: _showAddDeviceDialog,
            tooltip: 'Add device manually',
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_errorMessage != null) {
      return _buildErrorView();
    }

    if (_devices.isEmpty && _isScanning) {
      return _buildScanningView();
    }

    if (_devices.isEmpty) {
      return _buildEmptyView();
    }

    return _buildDeviceList();
  }

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline,
              size: 64,
              color: Colors.red,
            ),
            const SizedBox(height: 16),
            Text(
              'Error',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _startDiscovery,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScanningView() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('Scanning for Chromecast devices...'),
        ],
      ),
    );
  }

  Widget _buildEmptyView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.cast,
              size: 64,
              color: Colors.grey,
            ),
            const SizedBox(height: 16),
            Text(
              'No Chromecast devices found',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            const Text(
              'Make sure your Chromecast/Google TV is:\n'
              '• Connected to the same WiFi network\n'
              '• Powered on and not in sleep mode\n'
              '• Discoverable in settings\n\n'
              'You can also add a device manually if you know its IP address.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ElevatedButton.icon(
                  onPressed: _startDiscovery,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Scan Again'),
                ),
                ElevatedButton.icon(
                  onPressed: _showAddDeviceDialog,
                  icon: const Icon(Icons.add),
                  label: const Text('Add Manually'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeviceList() {
    return ListView.builder(
      padding: const EdgeInsets.all(8.0),
      itemCount: _devices.length,
      itemBuilder: (context, index) {
        final device = _devices[index];
        final requiresAuth = _requiresAuthentication(device);
        
        return Card(
          margin: const EdgeInsets.symmetric(vertical: 4.0),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: requiresAuth ? Colors.blue : Colors.orange,
              child: Icon(
                requiresAuth ? Icons.tv : Icons.cast,
                color: Colors.white,
              ),
            ),
            title: Text(device.name),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${device.host}:${device.port}'),
                Text(
                  device.deviceType,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                    fontStyle: FontStyle.italic,
                  ),
                ),
                if (requiresAuth)
                  const Text(
                    'Requires authentication',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.blue,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
              ],
            ),
            trailing: _isScanning
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.arrow_forward_ios),
            onTap: _isScanning ? null : () => _connectToDevice(device),
          ),
        );
      },
    );
  }
}
