class ChromecastDevice {
  final String id;
  final String name;
  final String host;
  final int port;
  final String deviceType;
  final bool isConnected;

  ChromecastDevice({
    required this.id,
    required this.name,
    required this.host,
    required this.port,
    this.deviceType = 'Chromecast',
    this.isConnected = false,
  });

  ChromecastDevice copyWith({
    String? id,
    String? name,
    String? host,
    int? port,
    String? deviceType,
    bool? isConnected,
  }) {
    return ChromecastDevice(
      id: id ?? this.id,
      name: name ?? this.name,
      host: host ?? this.host,
      port: port ?? this.port,
      deviceType: deviceType ?? this.deviceType,
      isConnected: isConnected ?? this.isConnected,
    );
  }

  @override
  String toString() {
    return 'ChromecastDevice{id: $id, name: $name, host: $host, port: $port, isConnected: $isConnected}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ChromecastDevice && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
