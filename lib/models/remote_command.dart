enum RemoteAction {
  play,
  pause,
  stop,
  volumeUp,
  volumeDown,
  mute,
  previous,
  next,
  home,
  back,
  settings,
  power,
}

class RemoteCommand {
  final RemoteAction action;
  final Map<String, dynamic>? parameters;

  RemoteCommand({
    required this.action,
    this.parameters,
  });

  @override
  String toString() {
    return 'RemoteCommand{action: $action, parameters: $parameters}';
  }
}
