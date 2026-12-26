import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_environment.dart';
import '../../core/location/location_service.dart';
import '../../core/realtime/realtime_event.dart';
import '../../core/realtime/realtime_service.dart';
import '../../core/routing/app_router.dart';
import '../../shared/mock/mock_store.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../auth/presentation/controllers/auth_state.dart';
import '../availability/presentation/controllers/availability_controller.dart';
import '../conversations/presentation/controllers/conversation_controllers.dart';
import '../jobs/domain/entities/job.dart';
import '../jobs/domain/usecases/job_usecases.dart';
import '../jobs/presentation/controllers/job_controllers.dart';
import '../jobs/presentation/providers/job_providers.dart';
import '../notifications/data/models/notification_model.dart';
import '../notifications/domain/entities/app_notification.dart';
import '../notifications/presentation/controllers/notification_controllers.dart';
import '../reviews/presentation/controllers/review_controllers.dart';
import 'live_overlays.dart';

/// Tient la session « en direct » : ouvre la connexion temps réel quand un
/// compte est connecté, la ferme à la déconnexion, relit les données à la
/// reconnexion et au retour au premier plan, et affiche les cartes qui
/// s'imposent à l'écran (nouveau bara proche, goomboiste qui accepte).
class LiveSession extends ConsumerStatefulWidget {
  const LiveSession({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<LiveSession> createState() => _LiveSessionState();
}

class _LiveSessionState extends ConsumerState<LiveSession>
    with WidgetsBindingObserver {
  StreamSubscription<RealtimeEvent>? _events;
  StreamSubscription<void>? _reconnected;
  bool _connected = false;
  bool _sheetOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final service = ref.read(realtimeServiceProvider);
    if (service is WebSocketRealtimeService) {
      // Jeton refusé par le WebSocket (4401) : la session est revérifiée
      // par l'API, qui rafraîchit le jeton ou déconnecte.
      service.onAuthRejected =
          () => ref.read(authControllerProvider.notifier).refreshUser();
    }
    _events = service.events.listen(_onEvent);
    _reconnected = service.reconnected.listen((_) => _resync());
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _follow(ref.read(authControllerProvider)));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _events?.cancel();
    _reconnected?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Retour au premier plan : le temps réel a pu manquer des événements.
    if (state == AppLifecycleState.resumed && _connected) _resync();
  }

  /// Suit l'état de connexion du compte.
  void _follow(AuthState auth) {
    final ready =
        auth.status == AuthStatus.authenticated && !auth.needsProfile;
    final service = ref.read(realtimeServiceProvider);
    if (ready && !_connected) {
      // Mode démonstration : après un redémarrage, le magasin en mémoire
      // retrouve le compte enregistré sur l'appareil.
      if (AppEnvironment.useMockData) {
        MockStore.instance.currentUser ??= auth.user;
      }
      _connected = true;
      service.connect();
    } else if (!ready && _connected) {
      _connected = false;
      service.disconnect();
    }
  }

  void _resync() {
    if (!mounted || !_connected) return;
    ref.read(realtimeResyncProvider.notifier).state++;
    ref.read(notificationsUnreadProvider.notifier).refresh();
    ref.read(conversationsUnreadProvider.notifier).refresh();
    ref.read(availabilityControllerProvider.notifier).refresh();
    ref.invalidate(pendingReviewsProvider);
  }

  void _onEvent(RealtimeEvent event) {
    if (!mounted || !_connected) return;
    switch (event.name) {
      case RealtimeEvent.notificationNew:
        _onNotification(event.data);
      case RealtimeEvent.messageNew:
        ref.read(conversationsUnreadProvider.notifier).refresh();
        ref.invalidate(conversationsControllerProvider);
    }
  }

  void _onNotification(Map<String, dynamic> data) {
    final unread = data['unread_count'];
    if (unread is num) {
      ref.read(notificationsUnreadProvider.notifier).set(unread.toInt());
    } else {
      ref.read(notificationsUnreadProvider.notifier).refresh();
    }
    ref.read(notificationsControllerProvider.notifier).refresh();

    final raw = data['notification'];
    if (raw is! Map) return;
    final notification = NotificationModel.fromJson(raw.cast<String, dynamic>());
    final jobId = notification.jobId;

    switch (notification.kind) {
      case NotificationKind.jobNearby:
        ref.invalidate(nearbyControllerProvider);
        if (jobId != null) _showNewJob(jobId);
      case NotificationKind.candidateReceived:
        invalidateJobLists(ref.invalidate);
        if (jobId != null) {
          ref.invalidate(jobDetailControllerProvider(jobId));
          ref.invalidate(jobTeamControllerProvider(jobId));
          _showWorkerAccepted(jobId);
        }
      case NotificationKind.availabilityExpiring:
      case NotificationKind.availabilityExpired:
        ref.read(availabilityControllerProvider.notifier).refresh();
      case NotificationKind.messageNew:
        ref.read(conversationsUnreadProvider.notifier).refresh();
      case NotificationKind.jobCompleted:
      case NotificationKind.reviewReceived:
        ref.invalidate(pendingReviewsProvider);
        invalidateJobLists(ref.invalidate);
        if (jobId != null) ref.invalidate(jobDetailControllerProvider(jobId));
      default:
        // Tout autre changement touche un bara : les listes sont relues.
        invalidateJobLists(ref.invalidate);
        if (jobId != null) ref.invalidate(jobDetailControllerProvider(jobId));
    }
  }

  Future<void> _sheet(WidgetBuilder builder) async {
    final context = rootNavigatorKey.currentContext;
    if (context == null || _sheetOpen) return;
    _sheetOpen = true;
    try {
      await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: builder,
      );
    } finally {
      _sheetOpen = false;
    }
  }

  /// « Nouveau bara à 800 m ».
  Future<void> _showNewJob(int jobId) async {
    if (_sheetOpen) return;
    final result = await ref.read(getJobUseCaseProvider).call(
          GetJobParams(jobId, from: ref.read(lastPositionProvider)),
        );
    final job = result.toNullable();
    if (!mounted || job == null || !job.applicationsOpen || job.iAmAccepted) {
      return;
    }
    await _sheet((_) => NewJobSheet(job: job));
  }

  /// « Koffi arrive sur votre bara ». La notification ne dit pas qui :
  /// c'est la dernière personne prise dans l'équipe.
  Future<void> _showWorkerAccepted(int jobId) async {
    if (_sheetOpen) return;
    final team = await ref.read(getJobCandidatesUseCaseProvider).call(jobId);
    final job = await ref.read(getJobUseCaseProvider).call(GetJobParams(jobId));
    if (!mounted) return;
    final accepted = [
      for (final c in team.toNullable() ?? const <CandidateCard>[])
        if (c.status == CandidateStatus.accepted) c,
    ]..sort((a, b) => b.createdTime.compareTo(a.createdTime));
    final title = job.toNullable()?.title;
    if (accepted.isEmpty || title == null) return;
    await _sheet(
      (_) => WorkerAcceptedSheet(
        jobId: jobId,
        jobTitle: title,
        worker: accepted.first,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthState>(authControllerProvider, (_, next) => _follow(next));
    return widget.child;
  }
}
