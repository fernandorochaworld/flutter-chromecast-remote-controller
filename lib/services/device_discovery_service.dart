import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:multicast_dns/multicast_dns.dart';
import '../models/chromecast_device.dart';
import '../utils/network_utils.dart';

class DeviceDiscoveryService {
  static const List<String> _chromecastServiceTypes = [
    '_googlecast._tcp',
    '_chromecast._tcp',
    '_airplay._tcp',
    '_androidtv._tcp',
  ];
  static const int _discoveryPort = 8009;
  static const List<int> _chromecastPorts = [8009, 8008, 8443];
  
  final StreamController<List<ChromecastDevice>> _devicesController = 
      StreamController<List<ChromecastDevice>>.broadcast();
  
  final List<ChromecastDevice> _discoveredDevices = [];
  Timer? _discoveryTimer;
  bool _isDiscovering = false;
  MDnsClient? _mdnsClient;

  Stream<List<ChromecastDevice>> get devicesStream => _devicesController.stream;
  List<ChromecastDevice> get devices => List.unmodifiable(_discoveredDevices);

  Future<void> startDiscovery() async {
    if (_isDiscovering) return;
    
    _isDiscovering = true;
    _discoveredDevices.clear();
    
    try {
      // Debug network information
      await NetworkUtils.debugNetworkInfo();
      
      // Start both mDNS discovery and network scan
      await _startMdnsDiscovery();
      await _performNetworkScan();
      
      // Periodic scanning
      _discoveryTimer?.cancel();
      _discoveryTimer = Timer.periodic(const Duration(seconds: 15), (_) {
        _performNetworkScan();
      });
      
    } catch (e) {
      debugPrint('Error starting discovery: $e');
    }
  }

  Future<void> _startMdnsDiscovery() async {
    try {
      _mdnsClient = MDnsClient();
      await _mdnsClient!.start();
      
      debugPrint('Starting mDNS discovery for Chromecast devices...');
      
      // Listen for multiple service types
      for (final serviceType in _chromecastServiceTypes) {
        try {
          final query = ResourceRecordQuery.serverPointer(serviceType);
          _mdnsClient!.lookup<PtrResourceRecord>(query).listen((PtrResourceRecord ptr) {
            debugPrint('Found PTR record: ${ptr.domainName} for service $serviceType');
            _processPtrRecord(ptr);
          });
        } catch (e) {
          debugPrint('Error setting up mDNS listener for $serviceType: $e');
        }
      }
      
      // Set a timeout for mDNS discovery
      Timer(const Duration(seconds: 10), () {
        if (_mdnsClient != null) {
          _mdnsClient!.stop();
        }
      });
    } catch (e) {
      debugPrint('mDNS discovery error: $e');
    }
  }

  void _processPtrRecord(PtrResourceRecord ptr) async {
    try {
      // Get the service details
      final srvQuery = ResourceRecordQuery.service(ptr.domainName);
      _mdnsClient!.lookup<SrvResourceRecord>(srvQuery).listen((SrvResourceRecord srv) {
        debugPrint('Found SRV record: ${srv.target}:${srv.port}');
        _processSrvRecord(srv, ptr.domainName);
      });
    } catch (e) {
      debugPrint('Error processing PTR record: $e');
    }
  }

  void _processSrvRecord(SrvResourceRecord srv, String domainName) async {
    try {
      // Get IP address
      final ipQuery = ResourceRecordQuery.addressIPv4(srv.target);
      _mdnsClient!.lookup<IPAddressResourceRecord>(ipQuery).listen((IPAddressResourceRecord ip) {
        debugPrint('Found IP record: ${ip.address.address} for ${srv.target}');
        _addDiscoveredDevice(ip.address.address, srv.port, domainName, 'mDNS');
      });
      
      // Also try IPv6
      final ipv6Query = ResourceRecordQuery.addressIPv6(srv.target);
      _mdnsClient!.lookup<IPAddressResourceRecord>(ipv6Query).listen((IPAddressResourceRecord ip) {
        debugPrint('Found IPv6 record: ${ip.address.address} for ${srv.target}');
        // Only use IPv6 if it's a local address
        if (ip.address.address.startsWith('fe80::') || ip.address.address.startsWith('fd')) {
          _addDiscoveredDevice(ip.address.address, srv.port, domainName, 'mDNS-IPv6');
        }
      });
    } catch (e) {
      debugPrint('Error processing SRV record: $e');
    }
  }

  void _addDiscoveredDevice(String host, int port, String domainName, String source, 
                          {String? deviceModel, bool requiresAuth = false}) {
    try {
      final deviceName = domainName.split('.').first;
      final device = ChromecastDevice(
        id: '$host:$port',
        name: deviceName.isNotEmpty ? deviceName : 'Chromecast Device ($host)',
        host: host,
        port: port,
        deviceType: deviceModel ?? 'Chromecast',
      );
      
      if (!_discoveredDevices.any((d) => d.host == device.host && d.port == device.port)) {
        _discoveredDevices.add(device);
        _devicesController.add(List.from(_discoveredDevices));
        debugPrint('Found ${requiresAuth ? "Google TV" : "Chromecast"} via $source: ${device.name} at ${device.host}:${device.port} (Model: ${device.deviceType})');
        
        if (requiresAuth) {
          debugPrint('Note: ${device.name} requires authentication code for connection');
        }
      }
    } catch (e) {
      debugPrint('Error adding discovered device: $e');
    }
  }

  Future<void> stopDiscovery() async {
    _isDiscovering = false;
    _discoveryTimer?.cancel();
    _discoveryTimer = null;
    
    try {
      if (_mdnsClient != null) {
        _mdnsClient!.stop();
        _mdnsClient = null;
      }
    } catch (e) {
      debugPrint('Error stopping mDNS client: $e');
    }
  }

  Future<void> _performNetworkScan() async {
    try {
      debugPrint('Starting network scan for Chromecast devices...');
      
      // Get all local subnets
      final subnets = await NetworkUtils.getLocalSubnets();
      
      // Add common home network subnets that might be accessible
      final commonSubnets = [
        '192.168.1',   // Most common home router
        '192.168.0',   // Second most common
        '192.168.2',   // Some routers use this
        '10.0.0',      // Some ISP routers
        '10.0.1',      // Alternative
        '172.16.0',    // Less common but possible
      ];
      
      // Combine discovered subnets with common ones
      final allSubnets = <String>{...subnets, ...commonSubnets}.toList();
      
      for (final subnet in allSubnets) {
        debugPrint('Scanning subnet: $subnet.x');
        await _scanSubnet(subnet);
      }
      
      _devicesController.add(List.from(_discoveredDevices));
      debugPrint('Network scan completed. Found ${_discoveredDevices.length} devices total.');
    } catch (e) {
      debugPrint('Error performing network scan: $e');
    }
  }

  Future<void> _scanSubnet(String subnet) async {
    final futures = <Future>[];
    
    // Scan common device IPs first (routers often assign these)
    final commonIPs = [1, 2, 3, 4, 5, 10, 11, 12, 20, 21, 22, 50, 100, 101, 102, 150, 200, 254];
    
    for (final ip in commonIPs) {
      final host = '$subnet.$ip';
      for (final port in _chromecastPorts) {
        futures.add(_checkHost(host, port));
      }
    }
    
    // Then scan a broader range but with longer timeout
    for (int i = 6; i <= 253; i++) {
      if (commonIPs.contains(i)) continue; // Skip already scanned
      
      final host = '$subnet.$i';
      // Only scan primary Chromecast port for broader scan
      futures.add(_checkHost(host, 8009));
    }
    
    await Future.wait(futures);
  }

  Future<NetworkInterface?> _getNetworkInterface() async {
    try {
      final interfaces = await NetworkInterface.list(
        includeLoopback: false,
        type: InternetAddressType.IPv4,
      );
      
      // Look for active WiFi/Ethernet interface
      for (final interface in interfaces) {
        final name = interface.name.toLowerCase();
        if (name.contains('wlan') || 
            name.contains('wifi') || 
            name.contains('eth') ||
            name.contains('en0') ||
            name.contains('enp') ||
            name.contains('wlp')) {
          debugPrint('Using network interface: ${interface.name}');
          return interface;
        }
      }
      
      // Fallback to any available interface
      if (interfaces.isNotEmpty) {
        debugPrint('Using fallback interface: ${interfaces.first.name}');
        return interfaces.first;
      }
      
      return null;
    } catch (e) {
      debugPrint('Error getting network interface: $e');
      return null;
    }
  }

  String _getSubnet(String ipAddress) {
    final parts = ipAddress.split('.');
    return '${parts[0]}.${parts[1]}.${parts[2]}';
  }

  Future<void> _checkHost(String host, int port) async {
    try {
      // Get device information and validate if it's a Chromecast
      final deviceInfo = await _validateAndGetDeviceInfo(host, port);
      
      if (deviceInfo != null && deviceInfo['isValid'] == true) {
        final deviceName = deviceInfo['name'] ?? 'Chromecast Device';
        final deviceModel = deviceInfo['model'] ?? 'Unknown';
        final requiresAuth = deviceInfo['requiresAuth'] ?? false;
        
        _addDiscoveredDevice(host, port, deviceName, 'Network Scan', 
                           deviceModel: deviceModel, requiresAuth: requiresAuth);
      }
      
    } catch (e) {
      // Host not responding or not a Chromecast device
      // This is expected for most IPs, so we don't log it
    }
  }

  Future<Map<String, dynamic>?> _validateAndGetDeviceInfo(String host, int port) async {
    try {
      // First try HTTP request to get device info (for newer devices)
      final deviceInfo = await _getDeviceInfoViaHttp(host);
      if (deviceInfo != null) {
        return deviceInfo;
      }
      
      // Fallback to socket-based detection
      final socket = await Socket.connect(
        host,
        port,
        timeout: const Duration(milliseconds: 2000),
      );
      
      // Send a Cast protocol message to get device info
      final connectMessage = {
        'type': 'CONNECT',
        'origin': {},
        'userAgent': 'RemoteControl/1.0',
        'requestId': DateTime.now().millisecondsSinceEpoch,
      };
      
      socket.write(jsonEncode(connectMessage));
      await socket.flush();
      
      // Try to get status information
      final statusMessage = {
        'type': 'GET_STATUS',
        'requestId': DateTime.now().millisecondsSinceEpoch,
      };
      
      socket.write(jsonEncode(statusMessage));
      await socket.flush();
      
      final completer = Completer<Map<String, dynamic>?>();
      String receivedData = '';
      
      socket.listen(
        (data) {
          receivedData += String.fromCharCodes(data);
          try {
            // Try to parse any JSON response
            final lines = receivedData.split('\n');
            for (final line in lines) {
              if (line.trim().isNotEmpty && line.contains('{')) {
                final response = jsonDecode(line.trim());
                if (response is Map<String, dynamic>) {
                  // Extract device information
                  final deviceInfo = {
                    'name': response['friendlyName'] ?? 
                           response['deviceName'] ?? 
                           'Chromecast Device',
                    'model': response['modelName'] ?? 'Unknown',
                    'version': response['cast_version'] ?? 'Unknown',
                    'isValid': true,
                  };
                  if (!completer.isCompleted) {
                    completer.complete(deviceInfo);
                  }
                  return;
                }
              }
            }
          } catch (e) {
            // Continue trying to parse
          }
        },
        onError: (error) {
          if (!completer.isCompleted) {
            completer.complete({'name': 'Chromecast Device', 'isValid': true});
          }
        },
        onDone: () {
          if (!completer.isCompleted) {
            completer.complete({'name': 'Chromecast Device', 'isValid': true});
          }
        },
      );
      
      // Timeout after 3 seconds
      Timer(const Duration(milliseconds: 3000), () {
        if (!completer.isCompleted) {
          completer.complete({'name': 'Chromecast Device', 'isValid': true});
        }
      });
      
      final result = await completer.future;
      await socket.close();
      
      return result;
    } catch (e) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> _getDeviceInfoViaHttp(String host) async {
    try {
      // Try to get device info via HTTP (works for many Google TV devices)
      final httpClient = HttpClient();
      httpClient.connectionTimeout = const Duration(seconds: 2);
      
      // Try common endpoints for device information
      final endpoints = [
        'http://$host:8008/setup/eureka_info',
        'http://$host:8008/setup/device_info',
        'http://$host:8080/setup/eureka_info',
      ];
      
      for (final endpoint in endpoints) {
        try {
          final uri = Uri.parse(endpoint);
          final request = await httpClient.getUrl(uri);
          final response = await request.close();
          
          if (response.statusCode == 200) {
            final responseBody = await response.transform(utf8.decoder).join();
            final deviceInfo = jsonDecode(responseBody);
            
            if (deviceInfo is Map<String, dynamic>) {
              final name = deviceInfo['name'] ?? 
                          deviceInfo['friendly_name'] ?? 
                          deviceInfo['device_name'] ?? 
                          'Google TV Device';
              
              return {
                'name': name,
                'model': deviceInfo['model_name'] ?? 'Google TV',
                'version': deviceInfo['cast_version'] ?? deviceInfo['build_version'] ?? 'Unknown',
                'isValid': true,
                'requiresAuth': deviceInfo['model_name']?.toString().toLowerCase().contains('chromecast') == false,
              };
            }
          }
        } catch (e) {
          // Try next endpoint
          continue;
        }
      }
      
      httpClient.close();
      return null;
    } catch (e) {
      return null;
    }
  }

  void dispose() {
    stopDiscovery();
    _devicesController.close();
  }

  // Method to manually add a device if user knows the IP
  void addManualDevice(String host, {int port = 8009, String? name}) {
    final device = ChromecastDevice(
      id: '$host:$port',
      name: name ?? 'Manual Device ($host)',
      host: host,
      port: port,
    );
    
    if (!_discoveredDevices.any((d) => d.host == device.host && d.port == device.port)) {
      _discoveredDevices.add(device);
      _devicesController.add(List.from(_discoveredDevices));
      debugPrint('Manually added device: ${device.name} at ${device.host}:${device.port}');
    }
  }

  // Method to scan specific IP range
  Future<void> scanIPRange(String baseIP, int startRange, int endRange) async {
    debugPrint('Scanning IP range: $baseIP.$startRange to $baseIP.$endRange');
    
    final futures = <Future>[];
    
    for (int i = startRange; i <= endRange; i++) {
      final host = '$baseIP.$i';
      for (final port in _chromecastPorts) {
        futures.add(_checkHost(host, port));
      }
    }
    
    await Future.wait(futures);
    _devicesController.add(List.from(_discoveredDevices));
  }
}
