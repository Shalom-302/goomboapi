import 'package:equatable/equatable.dart';

/// Un événement poussé par le serveur sur la connexion temps réel
/// (CONTRAT §4, « Temps réel ») : `{"type":"event","event":…,"data":{…}}`.
class RealtimeEvent extends Equatable {
  const RealtimeEvent(this.name, [this.data = const {}]);

  /// Toute notification créée pour moi : `{notification, unread_count}`.
  static const String notificationNew = 'notification_new';

  /// Message reçu (ou envoyé depuis un autre appareil) :
  /// `{conversation_id, message}`.
  static const String messageNew = 'message_new';

  /// L'autre partie a lu la conversation : `{conversation_id}`.
  static const String conversationRead = 'conversation_read';

  final String name;
  final Map<String, dynamic> data;

  @override
  List<Object?> get props => [name, data];
}
