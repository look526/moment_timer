class AlertTone {
  const AlertTone(this.id, this.name, this.asset);

  final String id;
  final String name;
  final String asset;
}

const alertTones = [
  AlertTone('chime', '清亮钟声', 'audio/chime.wav'),
  AlertTone('bell', '柔和铃音', 'audio/bell.wav'),
  AlertTone('digital', '电子提示', 'audio/digital.wav'),
];

AlertTone builtInTone(String id) => alertTones.firstWhere(
  (tone) => tone.id == id,
  orElse: () => alertTones.first,
);
