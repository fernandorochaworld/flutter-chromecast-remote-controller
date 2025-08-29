import 'dart:io';

class NetworkUtils {
  static Future<void> debugNetworkInfo() async {
    print('=== Network Debug Information ===');
    
    try {
      // List all network interfaces
      final interfaces = await NetworkInterface.list(
        includeLoopback: true,
        type: InternetAddressType.any,
      );
      
      print('Available network interfaces:');
      for (final interface in interfaces) {
        print('  ${interface.name}:');
        for (final addr in interface.addresses) {
          print('    ${addr.address} (${addr.type.name})');
        }
      }
      
      // Get default route information
      print('\nActive interfaces (IPv4):');
      final activeInterfaces = await NetworkInterface.list(
        includeLoopback: false,
        type: InternetAddressType.IPv4,
      );
      
      for (final interface in activeInterfaces) {
        print('  ${interface.name}: ${interface.addresses.map((a) => a.address).join(', ')}');
      }
      
    } catch (e) {
      print('Error getting network info: $e');
    }
    
    print('=== End Network Debug ===\n');
  }
  
  static Future<List<String>> getLocalSubnets() async {
    final subnets = <String>[];
    
    try {
      final interfaces = await NetworkInterface.list(
        includeLoopback: false,
        type: InternetAddressType.IPv4,
      );
      
      for (final interface in interfaces) {
        for (final addr in interface.addresses) {
          final ip = addr.address;
          final parts = ip.split('.');
          if (parts.length == 4) {
            final subnet = '${parts[0]}.${parts[1]}.${parts[2]}';
            if (!subnets.contains(subnet)) {
              subnets.add(subnet);
            }
          }
        }
      }
    } catch (e) {
      print('Error getting subnets: $e');
    }
    
    return subnets;
  }
}
