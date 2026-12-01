import 'package:material_ui/material_ui.dart';
import 'package:addictionapps/core/model/alert.enum.dart';

class AlertModel {
  final AlertType type;
  final String title;
  final String message;
  final Color accentColor;
  final IconData icon;
  final String? requiredPhrase;
  final int? lockDurationMinutes;

  const AlertModel({
    required this.type,
    required this.title,
    required this.message,
    required this.accentColor,
    this.icon = Icons.warning_amber_rounded,
    this.requiredPhrase,
    this.lockDurationMinutes,
  });

  String get id => type.name;

  AlertModel copyWith({
    String? title,
    String? message,
    Color? accentColor,
    IconData? icon,
    String? requiredPhrase,
    int? lockDurationMinutes,
  }) {
    return AlertModel(
      type: type,
      title: title ?? this.title,
      message: message ?? this.message,
      accentColor: accentColor ?? this.accentColor,
      icon: icon ?? this.icon,
      requiredPhrase: requiredPhrase ?? this.requiredPhrase,
      lockDurationMinutes: lockDurationMinutes ?? this.lockDurationMinutes,
    );
  }

  static const List<AlertModel> presets = [
    AlertModel(
      type: AlertType.urlBlock,
      title: 'AKSES DIBLOKIR',
      message: 'Situs ini ada di daftar laranganmu. Kembali fokus.',
      accentColor: Colors.orange,
      icon: Icons.block,
      requiredPhrase: 'saya pilih fokus',
    ),
    AlertModel(
      type: AlertType.antiSmoke,
      title: 'JANGAN MEROKOK',
      message: 'Tahan dorongan ini. Paru-parumu lebih penting.',
      accentColor: Colors.red,
      icon: Icons.smoke_free,
      requiredPhrase: 'saya berhenti merokok hari ini',
    ),
    AlertModel(
      type: AlertType.shalatNow,
      title: 'WAKTUNYA SHALAT',
      message: 'HP dikunci sementara. Ambil wudhu dan kerjakan shalat.',
      accentColor: Colors.green,
      icon: Icons.mosque,
      lockDurationMinutes: 10,
    ),
    AlertModel(
      type: AlertType.phoneLock,
      title: 'HP DIKUNCI',
      message: 'Fokus dulu sampai waktu habis.',
      accentColor: Colors.blueAccent,
      icon: Icons.lock_clock,
      lockDurationMinutes: 10,
    ),
  ];

  static AlertModel byType(AlertType type) =>
      presets.firstWhere((e) => e.type == type);

  static AlertModel byId(String id) => byType(AlertType.fromName(id));
}