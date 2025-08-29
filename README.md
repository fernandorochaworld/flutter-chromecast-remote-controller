# Chromecast Remote Control

A Flutter application that allows you to control Chromecast and Google TV devices from your desktop.

## Features

- **Device Discovery**: Automatically discovers Chromecast devices on your network
- **Manual Device Addition**: Add devices manually if automatic discovery doesn't work
- **Full Remote Control**: All standard Chromecast remote functions
  - Play/Pause/Stop media
  - Volume control and mute
  - Navigation (Home, Back, Settings)
  - Skip Previous/Next (for supported apps)
- **Cross-Platform**: Works on Linux, Windows, macOS, Android, and iOS
- **Real-time Status**: Shows connection status and media state

## Network Discovery

The app uses multiple methods to find your Chromecast:

1. **mDNS Discovery**: Scans for `_googlecast._tcp` and related services
2. **Network Scanning**: Scans common home network subnets
3. **Manual Addition**: Add devices by IP address if discovery fails

## WSL2 Setup (Current Environment)

Since you're running in WSL2, your Chromecast device is on your Windows host network, not the WSL2 virtual network. Here are solutions:

### Option 1: Find Your Chromecast IP on Windows
1. On your Windows machine, open Command Prompt
2. Run: `ipconfig` to see your network (usually 192.168.1.x or 192.168.0.x)
3. Run: `nmap -sn 192.168.1.0/24` (replace with your subnet) to find devices
4. Look for devices on ports 8009 or 8443
5. In the app, use "Add Manually" to add your Chromecast IP

### Option 2: Use Windows Flutter
Install Flutter on Windows and run the app natively to access the same network as your Chromecast.

### Option 3: WSL2 Network Bridge
Configure WSL2 to bridge to your Windows network (advanced setup).

## Manual Device Addition

If automatic discovery doesn't find your device:

1. Click the "+" button in the app
2. Enter your Chromecast IP address (e.g., 192.168.1.100)
3. Enter port (usually 8009)
4. Give it a name (optional)
5. Click "Add"

## Finding Your Chromecast IP

### On Windows:
```cmd
# Show your network info
ipconfig

# Scan for devices (if you have nmap installed)
nmap -sn 192.168.1.0/24

# Or use built-in tools
arp -a
```

### On Android:
- Use apps like "Fing" or "Network Scanner" to find devices
- Look for devices with names containing "Chromecast" or "Google"

### On Your Router:
- Access your router's admin panel (usually 192.168.1.1 or 192.168.0.1)
- Look at connected devices
- Find devices with "Google" or "Chromecast" in the name

## Common Chromecast IP Ranges

- **192.168.1.x** (most common)
- **192.168.0.x** (second most common)
- **10.0.0.x** (some ISPs)
- **10.0.1.x** (alternative)

## Troubleshooting

### No Devices Found
1. Ensure Chromecast and computer are on the same WiFi network
2. Check that Chromecast is powered on and not in sleep mode
3. Try manual device addition with known IP
4. Check firewall settings (allow port 8009)

### Connection Fails
1. Verify IP address and port are correct
2. Ensure Chromecast is not being used by another app
3. Try restarting the Chromecast device
4. Check network connectivity

### WSL2 Specific Issues
- WSL2 runs in a virtual network separate from Windows
- Chromecast devices are on the Windows host network
- Use manual IP addition or run on Windows Flutter

## Building and Running

### Linux (Current)
```bash
flutter run -d linux
```

### Windows
```bash
flutter run -d windows
```

### Android
```bash
flutter run -d android
```

### iOS
```bash
flutter run -d ios
```

## Development

The app is structured with:
- `lib/models/` - Data models
- `lib/services/` - Network and Chromecast services
- `lib/screens/` - UI screens
- `lib/utils/` - Utility functions

Key files:
- `device_discovery_service.dart` - Handles finding Chromecast devices
- `chromecast_service.dart` - Manages Chromecast communication
- `device_list_screen.dart` - Main device selection screen
- `remote_control_screen.dart` - Remote control interface

## License

This project is open source and available under the MIT License.
