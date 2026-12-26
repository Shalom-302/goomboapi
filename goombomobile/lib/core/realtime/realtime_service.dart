import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../shared/mock/mock_store.dart';
import '../config/app_environment.dart';
import '../providers/core_providers.dart';
import 'realtime_event.dart';

/// Connexion temps réel de l'appareil (CONTRAT §4 et §7).
///
/// Elle ne sert qu'à RECEVOIR : toute écriture passe par l'API REST. Le
/// temps réel accélère l'affichage, il ne remplace pas la lecture : à chaque
/// (re)connexion, [reconnected] émet et les écrans relisent leurs données.
abstract interface class RealtimeService {
  /// Événements poussés par le serveur.
  Stream<RealtimeEvent> get events;

  /// Émet chaque fois que la connexion devient prête (`{"type":"ready"}`).
  Stream<void> get reconnected;

  /// Ouvre la connexion (sans effet si elle est déjà demandée).
  void connect();

  /// Ferme la connexion et arrête les tentatives.
  void disconnect();
}

/// Adresse du WebSocket à partir de celle de l'API : `http` → `ws`,
/// chemin `/ws` (`https://hote/api/v1` → `wss://hote/api/v1/ws`).
String realtimeUrl(String apiBaseUrl) {
  final base = apiBaseUrl.endsWith('/')
      ? apiBaseUrl.substring(0, apiBaseUrl.length - 1)
      : apiBaseUrl;
  final ws = base.startsWith('https://')
      ? 'wss://${base.substring(8)}'
      : base.startsWith('http://')
          ? 'ws://${base.substring(7)}'
          : base;
  return '$ws/ws';
}

/// Délai avant la tentative numéro [attempt] (0, 1, 2…) : 1 s, 2 s, 4 s…
/// plafonné à 30 s.
Duration reconnectDelay(int attempt) {
  final seconds = attempt >= 5 ? 30 : (1 << attempt);
  return Duration(seconds: seconds > 30 ? 30 : seconds);
}

/// Implémentation réelle : WebSocket natif, message `auth`, reconnexion
/// progressive.
class WebSocketRealtimeService implements RealtimeService {
  WebSocketRealtimeService({required this.readToken, String? url})
      : _url = url ?? realtimeUrl(AppEnvironment.apiBaseUrl);

  /// Lit le jeton d'accès courant (stockage sécurisé).
  final Future<String?> Function() readToken;

  /// Appelé quand le serveur refuse le jeton (code 4401) : l'application
  /// fait alors un appel REST, ce qui renouvelle la session.
  Future<void> Function()? onAuthRejected;

  final String _url;
  final _events = StreamController<RealtimeEvent>.broadcast();
  final _ready = StreamController<void>.broadcast();

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _retry;
  Timer? _ping;
  bool _wanted = false;
  bool _opening = false;
  int _attempt = 0;

  @override
  Stream<RealtimeEvent> get events => _events.stream;

  @override
  Stream<void> get reconnected => _ready.stream;

  @override
  void connect() {
    if (_wanted) return;
    _wanted = true;
    _attempt = 0;
    _open();
  }

  @override
  void disconnect() {
    _wanted = false;
    _retry?.cancel();
    _close();
  }

  Future<void> _open() async {
    if (!_wanted || _opening || _channel != null) return;
    _opening = true;
    try {
      final token = await readToken();
      if (!_wanted) return;
      if (token == null || token.isEmpty) {
        _scheduleRetry();
        return;
      }
      final channel = WebSocketChannel.connect(Uri.parse(_url));
      await channel.ready;
      if (!_wanted) {
        await channel.sink.close();
        return;
      }
      _channel = channel;
      channel.sink.add(jsonEncode({'type': 'auth', 'token': token}));
      _subscription = channel.stream.listen(
        _onFrame,
        onDone: () => _onClosed(channel.closeCode),
        onError: (_) => _onClosed(channel.closeCode),
        cancelOnError: true,
      );
      _ping = Timer.periodic(const Duration(seconds: 25), (_) {
        try {
          channel.sink.add(jsonEncode({'type': 'ping'}));
        } catch (_) {}
      });
    } catch (_) {
      _close();
      _scheduleRetry();
    } finally {
      _opening = false;
    }
  }

  void _onFrame(dynamic frame) {
    if (frame is! String) return;
    try {
      final decoded = jsonDecode(frame);
      if (decoded is! Map) return;
      final type = decoded['type'];
      if (type == 'ready') {
        _attempt = 0;
        _ready.add(null);
      } else if (type == 'event' && decoded['event'] is String) {
        final data = decoded['data'];
        _events.add(
          RealtimeEvent(
            decoded['event'] as String,
            data is Map ? data.cast<String, dynamic>() : const {},
          ),
        );
      }
    } catch (_) {
      // Trame illisible : ignorée, la lecture REST reste la référence.
    }
  }

  Future<void> _onClosed(int? closeCode) async {
    _close();
    if (!_wanted) return;
    if (closeCode == 4401) {
      try {
        await onAuthRejected?.call();
      } catch (_) {}
    }
    _scheduleRetry();
  }

  void _close() {
    _ping?.cancel();
    _ping = null;
    _subscription?.cancel();
    _subscription = null;
    try {
      _channel?.sink.close();
    } catch (_) {}
    _channel = null;
  }

  void _scheduleRetry() {
    if (!_wanted) return;
    _retry?.cancel();
    _retry = Timer(reconnectDelay(_attempt), _open);
    _attempt++;
  }

  void dispose() {
    disconnect();
    _events.close();
    _ready.close();
  }
}

/// Jumeau fictif du mode démonstration : relaie les événements que les
/// *datasources* simulées publient dans le [MockStore] (réponse dans une
/// conversation, nouveau bara proche, goomboiste qui accepte…).
class MockRealtimeService implements RealtimeService {
  MockRealtimeService(this._store);

  final MockStore _store;
  final _ready = StreamController<void>.broadcast();
  bool _connected = false;

  @override
  Stream<RealtimeEvent> get events =>
      _store.events.where((_) => _connected);

  @override
  Stream<void> get reconnected => _ready.stream;

  @override
  void connect() {
    if (_connected) return;
    _connected = true;
    scheduleMicrotask(() {
      if (_connected && !_ready.isClosed) _ready.add(null);
    });
  }

  @override
  void disconnect() => _connected = false;

  void dispose() {
    _connected = false;
    _ready.close();
  }
}

final realtimeServiceProvider = Provider<RealtimeService>((ref) {
  if (AppEnvironment.useMockData) {
    final mock = MockRealtimeService(MockStore.instance);
    ref.onDispose(mock.dispose);
    return mock;
  }
  final storage = ref.watch(secureStorageServiceProvider);
  final service = WebSocketRealtimeService(readToken: storage.readAccessToken);
  ref.onDispose(service.dispose);
  return service;
});

/// Flux des événements temps réel, pour `ref.listen`.
final realtimeEventsProvider = StreamProvider<RealtimeEvent>((ref) {
  return ref.watch(realtimeServiceProvider).events;
});

/// Compteur incrémenté à chaque reconnexion et à chaque retour au premier
/// plan : les contrôleurs qui l'écoutent relisent leurs données.
final realtimeResyncProvider = StateProvider<int>((ref) => 0);
