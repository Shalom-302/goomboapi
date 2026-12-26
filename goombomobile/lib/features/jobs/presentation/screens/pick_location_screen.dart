import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/utils/geo.dart';
import '../../../../shared/widgets/app_map.dart';
import '../../../../shared/widgets/badges.dart';
import '../../../catalog/domain/entities/catalog.dart';

/// Ce que M5 reçoit de l'écran d'origine.
class PickLocationArgs {
  const PickLocationArgs({this.initial, this.commune});

  /// Point déjà choisi, s'il y en a un.
  final GeoPoint? initial;

  /// Commune choisie dans le formulaire : sert de centre sans ma position.
  final Commune? commune;
}

/// M5 Choisir le lieu : carte centrée sur ma position, sinon sur le centre
/// de la commune choisie ; toucher pour placer le point.
class PickLocationScreen extends ConsumerStatefulWidget {
  const PickLocationScreen({super.key, this.args = const PickLocationArgs()});

  final PickLocationArgs args;

  @override
  ConsumerState<PickLocationScreen> createState() => _PickLocationScreenState();
}

class _PickLocationScreenState extends ConsumerState<PickLocationScreen> {
  final _map = MapController();
  late GeoPoint _center;
  GeoPoint? _picked;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    final commune = widget.args.commune;
    _picked = widget.args.initial;
    _center = widget.args.initial ??
        ref.read(lastPositionProvider) ??
        (commune == null
            ? Geo.angre
            : GeoPoint(commune.latitude, commune.longitude));
    // Ma position, si elle peut être lue sans rien demander.
    if (widget.args.initial == null && ref.read(lastPositionProvider) == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _locate(silent: true));
    }
  }

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  Future<void> _locate({bool silent = false}) async {
    final service = ref.read(locationServiceProvider);
    if (silent && !await service.canLocateSilently()) return;
    if (!mounted) return;
    setState(() => _locating = true);
    final result = await service.current();
    if (!mounted) return;
    setState(() => _locating = false);
    result.match(
      (failure) {
        if (!silent) showMessage(context, failure.message, error: true);
      },
      (point) {
        ref.read(lastPositionProvider.notifier).state = point;
        _map.move(LatLng(point.latitude, point.longitude), 15.5);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final picked = _picked;
    return Scaffold(
      appBar: AppBar(title: const Text('Lieu du bara')),
      body: Stack(
        children: [
          AppMap(
            controller: _map,
            center: _center,
            zoom: widget.args.initial != null ? 15.5 : 14,
            onTap: (point) => setState(() => _picked = point),
            markers: [
              if (picked != null) pinMarker(picked, icon: Icons.place_rounded),
            ],
          ),
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                picked == null
                    ? 'Touchez la carte à l\'endroit exact du bara.'
                    : 'Point placé. Touchez ailleurs pour le déplacer. Seuls '
                        'les goomboistes qui prennent le bara le verront.',
              ),
            ),
          ),
          Positioned(
            right: 12,
            bottom: 28,
            child: FloatingActionButton.small(
              heroTag: 'my-position',
              tooltip: 'Ma position',
              onPressed: _locating ? null : _locate,
              child: _locating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location_rounded),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: picked == null ? null : () => context.pop(picked),
              child: const Text('Valider ce lieu'),
            ),
          ),
        ),
      ),
    );
  }
}
