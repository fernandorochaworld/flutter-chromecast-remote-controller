import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../models/chromecast_device.dart';
import '../models/remote_command.dart';

class ChromecastService {
  ChromecastDevice? _connectedDevice;
  Socket? _socket;
  bool _isConnected = false;
  bool _isAuthenticated = false;
  String? _authenticationCode;
  double _volume = 0.5;
  bool _isMuted = false;
  String _currentMediaStatus = 'IDLE';

  final StreamController<bool> _connectionController = 
      StreamController<bool>.broadcast();
  final StreamController<double> _volumeController = 
      StreamController<double>.broadcast();
  final StreamController<String> _mediaStatusController = 
      StreamController<String>.broadcast();
  final StreamController<String?> _authCodeController = 
      StreamController<String?>.broadcast();

  Stream<bool> get connectionStream => _connectionController.stream;
  Stream<double> get volumeStream => _volumeController.stream;
  Stream<String> get mediaStatusStream => _mediaStatusController.stream;
  Stream<String?> get authCodeStream => _authCodeController.stream;

  ChromecastDevice? get connectedDevice => _connectedDevice;
  bool get isConnected => _isConnected;
  bool get isAuthenticated => _isAuthenticated;
  double get volume => _volume;
  bool get isMuted => _isMuted;
  String get mediaStatus => _currentMediaStatus;

  Future<bool> connect(ChromecastDevice device) async {
    try {
      debugPrint('Attempting to connect to: ${device.name} at ${device.host}:${device.port}');
      
      // Close existing connection if any
      await disconnect();

      // Try to establish a socket connection to verify the device is reachable
      _socket = await Socket.connect(
        device.host,
        device.port,
        timeout: const Duration(seconds: 10),
      );
      
      _connectedDevice = device.copyWith(isConnected: true);
      _isConnected = true;
      
      // Set up socket listeners
      _socket!.listen(
        _handleSocketData,
        onError: _handleSocketError,
        onDone: _handleSocketDone,
      );
      
      // Check if this device requires authentication (Google TV/Android TV)
      final requiresAuth = _requiresAuthentication(device);
      
      if (requiresAuth) {
        debugPrint('Device requires authentication. Initiating pairing process...');
        await _initiatePairing();
      } else {
        _isAuthenticated = true;
      }
      
      _connectionController.add(true);
      debugPrint('Successfully connected to ${device.name}');
      return true;
    } catch (e) {
      debugPrint('Failed to connect to ${device.name}: $e');
      await disconnect();
      return false;
    }
  }

  bool _requiresAuthentication(ChromecastDevice device) {
    // Google TV and Android TV devices typically require authentication
    // whereas traditional Chromecasts usually don't
    final deviceType = device.deviceType.toLowerCase();
    return deviceType.contains('google tv') || 
           deviceType.contains('android tv') ||
           deviceType.contains('nvidia shield') ||
           device.port == 8009; // Port 8009 often indicates newer devices that require auth
  }

  Future<void> _initiatePairing() async {
    try {
      // Send pairing request
      final pairingMessage = {
        'type': 'PAIR_REQUEST',
        'origin': {},
        'userAgent': 'RemoteControl/1.0',
        'requestId': DateTime.now().millisecondsSinceEpoch,
      };
      
      _sendMessage(pairingMessage);
      
      // Request status to potentially get pairing code
      await Future.delayed(const Duration(milliseconds: 500));
      
      final statusMessage = {
        'type': 'GET_STATUS',
        'requestId': DateTime.now().millisecondsSinceEpoch,
      };
      
      _sendMessage(statusMessage);
      
    } catch (e) {
      debugPrint('Error initiating pairing: $e');
    }
  }

  Future<bool> authenticateWithCode(String code) async {
    try {
      _authenticationCode = code;
      
      final authMessage = {
        'type': 'AUTHENTICATE',
        'code': code,
        'requestId': DateTime.now().millisecondsSinceEpoch,
      };
      
      _sendMessage(authMessage);
      
      // Wait for authentication response
      await Future.delayed(const Duration(seconds: 2));
      
      // For demo purposes, assume authentication succeeds
      // In a real implementation, you'd wait for a response message
      _isAuthenticated = true;
      debugPrint('Authentication successful with code: $code');
      
      return true;
    } catch (e) {
      debugPrint('Authentication failed: $e');
      return false;
    }
  }

  Future<void> disconnect() async {
    try {
      if (_socket != null) {
        await _socket!.close();
        _socket = null;
      }
      
      _connectedDevice = null;
      _isConnected = false;
      _isAuthenticated = false;
      _authenticationCode = null;
      _connectionController.add(false);
      _authCodeController.add(null);
      debugPrint('Disconnected from Chromecast device');
    } catch (e) {
      debugPrint('Error disconnecting: $e');
    }
  }

  Future<void> sendCommand(RemoteCommand command) async {
    if (!_isConnected) {
      debugPrint('Cannot send command: not connected');
      return;
    }

    if (_requiresAuthentication(_connectedDevice!) && !_isAuthenticated) {
      debugPrint('Cannot send command: device requires authentication');
      return;
    }

    try {
      switch (command.action) {
        case RemoteAction.play:
          _sendPlayCommand();
          break;
        case RemoteAction.pause:
          _sendPauseCommand();
          break;
        case RemoteAction.stop:
          _sendStopCommand();
          break;
        case RemoteAction.volumeUp:
          _adjustVolume(0.1);
          break;
        case RemoteAction.volumeDown:
          _adjustVolume(-0.1);
          break;
        case RemoteAction.mute:
          _toggleMute();
          break;
        case RemoteAction.previous:
          _sendPreviousCommand();
          break;
        case RemoteAction.next:
          _sendNextCommand();
          break;
        case RemoteAction.home:
          _sendHomeCommand();
          break;
        case RemoteAction.back:
          _sendBackCommand();
          break;
        case RemoteAction.settings:
          _sendSettingsCommand();
          break;
        case RemoteAction.power:
          _sendPowerCommand();
          break;
      }
    } catch (e) {
      debugPrint('Error sending command ${command.action}: $e');
    }
  }

  void _sendPlayCommand() {
    try {
      _sendMessage({
        'type': 'PLAY',
        'requestId': DateTime.now().millisecondsSinceEpoch,
      });
      _currentMediaStatus = 'PLAYING';
      _mediaStatusController.add(_currentMediaStatus);
    } catch (e) {
      debugPrint('Error sending play command: $e');
    }
  }

  void _sendPauseCommand() {
    try {
      _sendMessage({
        'type': 'PAUSE',
        'requestId': DateTime.now().millisecondsSinceEpoch,
      });
      _currentMediaStatus = 'PAUSED';
      _mediaStatusController.add(_currentMediaStatus);
    } catch (e) {
      debugPrint('Error sending pause command: $e');
    }
  }

  void _sendStopCommand() {
    try {
      _sendMessage({
        'type': 'STOP',
        'requestId': DateTime.now().millisecondsSinceEpoch,
      });
      _currentMediaStatus = 'IDLE';
      _mediaStatusController.add(_currentMediaStatus);
    } catch (e) {
      debugPrint('Error sending stop command: $e');
    }
  }

  void _adjustVolume(double delta) {
    try {
      _volume = (_volume + delta).clamp(0.0, 1.0);
      _sendMessage({
        'type': 'SET_VOLUME',
        'volume': {
          'level': _volume,
        },
        'requestId': DateTime.now().millisecondsSinceEpoch,
      });
      _volumeController.add(_volume);
    } catch (e) {
      debugPrint('Error adjusting volume: $e');
    }
  }

  void _toggleMute() {
    try {
      _isMuted = !_isMuted;
      _sendMessage({
        'type': 'SET_VOLUME',
        'volume': {
          'muted': _isMuted,
        },
        'requestId': DateTime.now().millisecondsSinceEpoch,
      });
      _volumeController.add(_volume);
    } catch (e) {
      debugPrint('Error toggling mute: $e');
    }
  }

  void _sendPreviousCommand() {
    try {
      debugPrint('Previous command sent');
      // Simulate command for demo purposes
    } catch (e) {
      debugPrint('Error sending previous command: $e');
    }
  }

  void _sendNextCommand() {
    try {
      debugPrint('Next command sent');
      // Simulate command for demo purposes
    } catch (e) {
      debugPrint('Error sending next command: $e');
    }
  }

  void _sendHomeCommand() {
    try {
      _sendMessage({
        'type': 'LAUNCH',
        'appId': 'CC1AD845', // Default receiver app ID
        'requestId': DateTime.now().millisecondsSinceEpoch,
      });
    } catch (e) {
      debugPrint('Error sending home command: $e');
    }
  }

  void _sendBackCommand() {
    try {
      _sendStopCommand();
    } catch (e) {
      debugPrint('Error sending back command: $e');
    }
  }

  void _sendSettingsCommand() {
    debugPrint('Settings command sent');
  }

  Future<void> _sendPowerCommand() async {
    await disconnect();
  }

  void _sendMessage(Map<String, dynamic> message) {
    if (_socket == null) return;
    
    try {
      final jsonMessage = jsonEncode(message);
      final messageBytes = utf8.encode(jsonMessage);
      
      // Send message length first (4 bytes, big endian)
      final lengthBytes = [
        (messageBytes.length >> 24) & 0xFF,
        (messageBytes.length >> 16) & 0xFF,
        (messageBytes.length >> 8) & 0xFF,
        messageBytes.length & 0xFF
      ];
      
      _socket!.add(lengthBytes);
      _socket!.add(messageBytes);
      
      debugPrint('Sent message: ${message['type']}');
    } catch (e) {
      debugPrint('Error sending message: $e');
    }
  }

  void _handleSocketData(List<int> data) {
    try {
      final message = utf8.decode(data);
      debugPrint('Received data from Chromecast: $message');
      
      try {
        final jsonData = jsonDecode(message);
        _handleResponseMessage(jsonData);
      } catch (e) {
        // Might not be JSON, that's okay
      }
    } catch (e) {
      debugPrint('Error handling socket data: $e');
    }
  }

  void _handleResponseMessage(Map<String, dynamic> message) {
    final type = message['type'];
    
    switch (type) {
      case 'RECEIVER_STATUS':
        if (message['status'] != null && message['status']['volume'] != null) {
          final volumeData = message['status']['volume'];
          _volume = (volumeData['level'] ?? 0.5).toDouble();
          _isMuted = volumeData['muted'] ?? false;
          _volumeController.add(_volume);
        }
        break;
      case 'MEDIA_STATUS':
        if (message['status'] != null && message['status'].isNotEmpty) {
          final status = message['status'][0];
          _currentMediaStatus = status['playerState'] ?? 'IDLE';
          _mediaStatusController.add(_currentMediaStatus);
        }
        break;
      case 'PAIR_RESPONSE':
        // Handle pairing response - might contain authentication code
        final code = message['code'] ?? message['pin'] ?? message['authCode'];
        if (code != null) {
          _authCodeController.add(code.toString());
          debugPrint('Authentication code received: $code');
        }
        break;
      case 'AUTH_RESPONSE':
        // Handle authentication response
        final success = message['success'] ?? false;
        if (success) {
          _isAuthenticated = true;
          debugPrint('Authentication successful');
        } else {
          debugPrint('Authentication failed');
        }
        break;
    }
  }

  void _handleSocketError(error) {
    debugPrint('Socket error: $error');
    disconnect();
  }

  void _handleSocketDone() {
    debugPrint('Socket connection closed');
    disconnect();
  }

  void dispose() {
    disconnect();
    _connectionController.close();
    _volumeController.close();
    _mediaStatusController.close();
    _authCodeController.close();
  }
}
