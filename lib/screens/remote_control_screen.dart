import 'package:flutter/material.dart';
import '../models/chromecast_device.dart';
import '../models/remote_command.dart';
import '../services/chromecast_service.dart';

class RemoteControlScreen extends StatefulWidget {
  final ChromecastDevice device;
  final ChromecastService chromecastService;

  const RemoteControlScreen({
    super.key,
    required this.device,
    required this.chromecastService,
  });

  @override
  State<RemoteControlScreen> createState() => _RemoteControlScreenState();
}

class _RemoteControlScreenState extends State<RemoteControlScreen> {
  bool _isConnected = false;
  bool _isAuthenticated = false;
  double _volume = 0.5;
  String _mediaStatus = 'IDLE';

  @override
  void initState() {
    super.initState();
    _setupListeners();
    _isConnected = widget.chromecastService.isConnected;
    _isAuthenticated = widget.chromecastService.isAuthenticated;
    _volume = widget.chromecastService.volume;
    _mediaStatus = widget.chromecastService.mediaStatus;
  }

  void _setupListeners() {
    widget.chromecastService.connectionStream.listen((connected) {
      if (mounted) {
        setState(() {
          _isConnected = connected;
        });
        
        if (!connected) {
          _showDisconnectedSnackBar();
        }
      }
    });

    widget.chromecastService.volumeStream.listen((volume) {
      if (mounted) {
        setState(() {
          _volume = volume;
        });
      }
    });

    widget.chromecastService.mediaStatusStream.listen((status) {
      if (mounted) {
        setState(() {
          _mediaStatus = status;
        });
      }
    });
  }

  void _showDisconnectedSnackBar() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Disconnected from Chromecast'),
        action: SnackBarAction(
          label: 'Go Back',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
    );
  }

  Future<void> _sendCommand(RemoteAction action) async {
    if (!_isConnected) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Not connected to device'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final command = RemoteCommand(action: action);
    await widget.chromecastService.sendCommand(command);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.device.name),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          Icon(
            _isConnected ? Icons.wifi : Icons.wifi_off,
            color: _isConnected ? Colors.green : Colors.red,
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: _isConnected ? _buildRemoteControl() : _buildDisconnectedView(),
    );
  }

  Widget _buildDisconnectedView() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.cast_connected,
            size: 64,
            color: Colors.grey,
          ),
          SizedBox(height: 16),
          Text(
            'Disconnected',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 8),
          Text('Connection to Chromecast was lost'),
        ],
      ),
    );
  }

  Widget _buildRemoteControl() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: [
          _buildStatusCard(),
          const SizedBox(height: 20),
          _buildVolumeControls(),
          const SizedBox(height: 20),
          _buildMediaControls(),
          const SizedBox(height: 20),
          _buildNavigationControls(),
          const SizedBox(height: 20),
          _buildSystemControls(),
        ],
      ),
    );
  }

  Widget _buildStatusCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Status:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(_mediaStatus),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Device:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(widget.device.name),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Connection:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Row(
                  children: [
                    Icon(
                      Icons.circle,
                      size: 12,
                      color: _isConnected ? Colors.green : Colors.red,
                    ),
                    const SizedBox(width: 4),
                    Text(_isConnected ? 'Connected' : 'Disconnected'),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVolumeControls() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Volume',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                IconButton(
                  onPressed: () => _sendCommand(RemoteAction.volumeDown),
                  icon: const Icon(Icons.volume_down),
                  iconSize: 32,
                ),
                Expanded(
                  child: Slider(
                    value: _volume,
                    onChanged: (value) {
                      setState(() {
                        _volume = value;
                      });
                    },
                    onChangeEnd: (value) {
                      // Send volume change command
                      final command = RemoteCommand(
                        action: RemoteAction.volumeUp,
                        parameters: {'volume': value},
                      );
                      widget.chromecastService.sendCommand(command);
                    },
                  ),
                ),
                IconButton(
                  onPressed: () => _sendCommand(RemoteAction.volumeUp),
                  icon: const Icon(Icons.volume_up),
                  iconSize: 32,
                ),
              ],
            ),
            Center(
              child: ElevatedButton.icon(
                onPressed: () => _sendCommand(RemoteAction.mute),
                icon: Icon(
                  widget.chromecastService.isMuted 
                      ? Icons.volume_off 
                      : Icons.volume_up,
                ),
                label: Text(
                  widget.chromecastService.isMuted ? 'Unmute' : 'Mute',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMediaControls() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Media Controls',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _RemoteButton(
                  icon: Icons.skip_previous,
                  onPressed: () => _sendCommand(RemoteAction.previous),
                  tooltip: 'Previous',
                ),
                _RemoteButton(
                  icon: _mediaStatus == 'PLAYING' ? Icons.pause : Icons.play_arrow,
                  onPressed: () => _sendCommand(
                    _mediaStatus == 'PLAYING' 
                        ? RemoteAction.pause 
                        : RemoteAction.play,
                  ),
                  tooltip: _mediaStatus == 'PLAYING' ? 'Pause' : 'Play',
                  size: 64,
                ),
                _RemoteButton(
                  icon: Icons.skip_next,
                  onPressed: () => _sendCommand(RemoteAction.next),
                  tooltip: 'Next',
                ),
              ],
            ),
            const SizedBox(height: 16),
            Center(
              child: _RemoteButton(
                icon: Icons.stop,
                onPressed: () => _sendCommand(RemoteAction.stop),
                tooltip: 'Stop',
                backgroundColor: Colors.red,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavigationControls() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Navigation',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _RemoteButton(
                  icon: Icons.home,
                  onPressed: () => _sendCommand(RemoteAction.home),
                  tooltip: 'Home',
                ),
                _RemoteButton(
                  icon: Icons.arrow_back,
                  onPressed: () => _sendCommand(RemoteAction.back),
                  tooltip: 'Back',
                ),
                _RemoteButton(
                  icon: Icons.settings,
                  onPressed: () => _sendCommand(RemoteAction.settings),
                  tooltip: 'Settings',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSystemControls() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'System',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: _RemoteButton(
                icon: Icons.power_settings_new,
                onPressed: () => _sendCommand(RemoteAction.power),
                tooltip: 'Power',
                backgroundColor: Colors.red,
                size: 48,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RemoteButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;
  final String tooltip;
  final double size;
  final Color? backgroundColor;

  const _RemoteButton({
    required this.icon,
    required this.onPressed,
    required this.tooltip,
    this.size = 48,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: backgroundColor ?? Theme.of(context).colorScheme.primary,
        borderRadius: BorderRadius.circular(size / 2),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(size / 2),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size / 2),
            ),
            child: Icon(
              icon,
              color: Colors.white,
              size: size * 0.5,
            ),
          ),
        ),
      ),
    );
  }
}
