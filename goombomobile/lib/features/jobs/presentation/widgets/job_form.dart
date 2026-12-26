import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/geo.dart';
import '../../../../shared/widgets/app_image.dart';
import '../../../../shared/widgets/badges.dart';
import '../../../../shared/widgets/pickers.dart';
import '../../../catalog/domain/entities/catalog.dart';
import '../../../catalog/presentation/providers/catalog_providers.dart';
import '../../domain/entities/job.dart';
import '../../domain/entities/job_draft.dart';
import '../providers/job_providers.dart';
import '../screens/job_type_picker_screen.dart';
import '../screens/pick_location_screen.dart';
import 'job_widgets.dart';

/// Le formulaire d'un bara : publication (M4) quand [initial] est nul,
/// modification (M6) sinon. Mêmes bornes que le serveur ([JobDraft]).
class JobForm extends ConsumerStatefulWidget {
  const JobForm({
    super.key,
    this.initial,
    required this.submitLabel,
    required this.onSubmit,
  });

  final JobDetail? initial;
  final String submitLabel;

  /// Reçoit le bara complet (création) ou les seuls champs changés
  /// (modification) ; renvoie un message d'erreur, ou `null` si tout va bien.
  final Future<String?> Function(JobDraft draft) onSubmit;

  @override
  ConsumerState<JobForm> createState() => _JobFormState();
}

class _JobFormState extends ConsumerState<JobForm> {
  /// Durées proposées, en minutes (15 min à 24 h).
  static const List<int> _durations = [
    15, 30, 45, 60, 90, 120, 180, 240, 300, 360, 480, 600, 720, 1440,
  ];

  final _title = TextEditingController();
  final _description = TextEditingController();
  final _pay = TextEditingController();
  final _quartier = TextEditingController();
  final _address = TextEditingController();

  JobType? _type;

  bool _typeChosen = false;
  int? _categoryId;
  PayUnit _unit = PayUnit.forfait;
  int? _duration;
  int _workers = 1;
  DateTime? _scheduledAt;
  Commune? _commune;
  GeoPoint? _point;
  int? _skillId;

  /// Photos téléversées : (clé à envoyer, URL à afficher).
  final List<UploadedPhoto> _photos = [];
  bool _uploading = false;
  bool _submitting = false;
  String? _error;

  bool get _editing => widget.initial != null;

  /// Des personnes ont déjà pris le bara : montant, unité, date, durée et
  /// lieu ne se modifient plus.
  bool get _locked => widget.initial?.lockedFields ?? false;

  @override
  void initState() {
    super.initState();
    final job = widget.initial;
    if (job == null) return;
    _typeChosen = true;
    _type = job.jobType;
    _title.text = job.title;
    _description.text = job.description;
    _pay.text = '${job.payAmount}';
    _quartier.text = job.quartier;
    _address.text = job.location?.address ?? '';
    _categoryId = job.category.id;
    _unit = job.payUnit;
    _duration = job.durationMinutes;
    _workers = job.workersNeeded;
    _scheduledAt = job.scheduledAt;
    _commune = job.commune;
    _point = job.location?.point;
    _skillId = job.requiredSkill?.id;
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _pay.dispose();
    _quartier.dispose();
    _address.dispose();
    super.dispose();
  }

  // --- Choix ---

  Future<void> _pickType() async {
    final choice = await Navigator.of(context).push<JobTypeChoice>(
      MaterialPageRoute(builder: (_) => const JobTypePickerScreen()),
    );
    if (choice == null || !mounted) return;
    setState(() {
      _typeChosen = true;
      _type = choice.type;
      if (choice.type != null) {
        // Choisir un type remplit le titre et la catégorie.
        _title.text = choice.type!.name;
        _categoryId = choice.type!.categoryId;
      } else {
        _title.text = choice.typed;
        _categoryId = null;
      }
    });
  }

  Future<void> _pickCategory(List<JobCategory> categories) async {
    final picked = await pickOption<int>(
      context,
      title: 'Catégorie',
      selected: _categoryId,
      options: [for (final c in categories) PickOption(c.id, c.name)],
    );
    if (picked?.value == null) return;
    setState(() {
      _categoryId = picked!.value;
      // Le type doit appartenir à la catégorie : sinon l'intitulé devient libre.
      if (_type != null && _type!.categoryId != _categoryId) _type = null;
    });
  }

  Future<void> _pickUnit() async {
    final picked = await pickOption<PayUnit>(
      context,
      title: 'Le montant est',
      selected: _unit,
      options: [for (final u in PayUnit.values) PickOption(u, u.label)],
    );
    if (picked?.value == null) return;
    setState(() => _unit = picked!.value!);
  }

  Future<void> _pickDuration() async {
    final picked = await pickOption<int>(
      context,
      title: 'Durée prévue',
      selected: _duration,
      options: [
        for (final m in {..._durations, if (_duration != null) _duration!}.toList()
          ..sort())
          PickOption(m, Formatters.duration(m)),
      ],
    );
    if (picked?.value == null) return;
    setState(() => _duration = picked!.value);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final current = _scheduledAt ?? now.add(const Duration(hours: 2));
    final day = await showDatePicker(
      context: context,
      initialDate: current.isBefore(now) ? now : current,
      firstDate: now,
      lastDate: now.add(const Duration(days: JobDraft.maxDaysAhead)),
      helpText: 'Jour du bara',
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
      helpText: 'Heure du bara',
    );
    if (time == null) return;
    setState(() {
      _scheduledAt =
          DateTime(day.year, day.month, day.day, time.hour, time.minute);
    });
  }

  Future<void> _pickCommune() async {
    final communes = ref.read(communesProvider).valueOrNull;
    final picked = await pickOption<Commune>(
      context,
      title: 'Commune',
      selected: _commune,
      options: [
        if (communes != null)
          for (final c in communes)
            if (c.commune != null) PickOption(c.commune!, c.label),
        if (communes == null)
          for (final c in Commune.values) PickOption(c, c.label),
      ],
    );
    if (picked?.value == null) return;
    setState(() => _commune = picked!.value);
  }

  Future<void> _pickSkill(List<Skill> skills) async {
    final picked = await pickOption<int>(
      context,
      title: 'Compétence demandée',
      allLabel: 'Aucune : ouvert à tous',
      selected: _skillId,
      options: [for (final s in skills) PickOption(s.id, s.name)],
    );
    if (picked == null) return;
    setState(() => _skillId = picked.value);
  }

  Future<void> _pickLocation() async {
    final point = await context.push<GeoPoint>(
      AppRoutes.publishLocation,
      extra: PickLocationArgs(initial: _point, commune: _commune),
    );
    if (point == null) return;
    setState(() => _point = point);
  }

  Future<void> _addPhoto(ImageSource source) async {
    final XFile? file;
    try {
      file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 82,
      );
    } on PlatformException {
      if (mounted) {
        showMessage(context, 'Impossible d\'ouvrir les photos.', error: true);
      }
      return;
    }
    if (file == null || !mounted) return;
    setState(() => _uploading = true);
    final result = await ref.read(uploadJobPhotoUseCaseProvider).call(file.path);
    if (!mounted) return;
    setState(() => _uploading = false);
    result.match(
      (failure) => showMessage(context, failure.message, error: true),
      (photo) => setState(() => _photos.add(photo)),
    );
  }

  void _choosePhotoSource() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Prendre une photo'),
              onTap: () {
                Navigator.of(sheet).pop();
                _addPhoto(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choisir dans la galerie'),
              onTap: () {
                Navigator.of(sheet).pop();
                _addPhoto(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  // --- Envoi ---

  JobDraft _fullDraft() {
    return JobDraft(
      title: _title.text.trim(),
      jobTypeId: _type?.id,
      categoryId: _categoryId,
      description: _description.text.trim(),
      payAmount: int.tryParse(_pay.text.replaceAll(RegExp(r'\D'), '')),
      payUnit: _unit,
      durationMinutes: _duration,
      workersNeeded: _workers,
      scheduledAt: _scheduledAt,
      commune: _commune,
      quartier: _quartier.text.trim().isEmpty ? null : _quartier.text.trim(),
      address: _address.text.trim().isEmpty ? null : _address.text.trim(),
      latitude: _point?.latitude,
      longitude: _point?.longitude,
      requiredSkillId: _skillId,
      photos: _photos.isEmpty ? null : [for (final p in _photos) p.key],
    );
  }

  /// Modification : seuls les champs changés sont envoyés, jamais les
  /// champs verrouillés.
  JobDraft _changes(JobDetail job) {
    final full = _fullDraft();
    final address = _address.text.trim();
    final oldAddress = job.location?.address ?? '';
    final moved = _point != null && _point != job.location?.point;
    return JobDraft(
      title: full.title != job.title ? full.title : null,
      // Intitulé retouché ou catégorie changée : le bara n'est plus un type
      // du catalogue.
      clearJobType: _type == null && job.jobType != null,
      categoryId: full.categoryId != job.category.id ? full.categoryId : null,
      description:
          full.description != job.description ? full.description : null,
      workersNeeded:
          _workers != job.workersNeeded ? _workers : null,
      requiredSkillId:
          _skillId != null && _skillId != job.requiredSkill?.id ? _skillId : null,
      clearRequiredSkill: _skillId == null && job.requiredSkill != null,
      payAmount: !_locked && full.payAmount != job.payAmount ? full.payAmount : null,
      payUnit: !_locked && _unit != job.payUnit ? _unit : null,
      durationMinutes:
          !_locked && _duration != job.durationMinutes ? _duration : null,
      scheduledAt:
          !_locked && _scheduledAt != job.scheduledAt ? _scheduledAt : null,
      commune: !_locked && _commune != job.commune ? _commune : null,
      quartier: !_locked && full.quartier != null && full.quartier != job.quartier
          ? full.quartier
          : null,
      address: !_locked && address != oldAddress ? address : null,
      latitude: !_locked && moved ? _point!.latitude : null,
      longitude: !_locked && moved ? _point!.longitude : null,
    );
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final job = widget.initial;
    final JobDraft draft;
    String? error;
    if (job == null) {
      draft = _fullDraft();
      if (!_typeChosen) {
        error = 'Dites quel bara vous proposez.';
      } else {
        error = draft.validate(creating: true);
      }
    } else {
      draft = _changes(job);
      if (draft.isEmpty) {
        error = 'Vous n\'avez rien modifié.';
      } else if (_title.text.trim().isEmpty) {
        error = 'Dites quel bara vous proposez.';
      } else {
        error = draft.validate(creating: false);
        if (error == null && _workers < job.acceptedCount) {
          error = '${job.acceptedCount} personnes ont déjà pris ce bara : '
              'vous ne pouvez pas descendre en dessous.';
        }
      }
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _error = null;
      _submitting = true;
    });
    final failure = await widget.onSubmit(draft);
    if (!mounted) return;
    setState(() {
      _submitting = false;
      _error = failure;
    });
  }

  // --- Affichage ---

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider).valueOrNull ?? const [];
    final skills = ref.watch(skillsProvider).valueOrNull ?? const [];
    ref.watch(communesProvider);
    final category = categories.where((c) => c.id == _categoryId).firstOrNull;
    final skill = skills.where((s) => s.id == _skillId).firstOrNull;
    final textTheme = Theme.of(context).textTheme;
    const gap = SizedBox(height: 14);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        // --- Quel bara ? ---
        if (!_editing) ...[
          Text('Quel bara ?', style: textTheme.titleMedium),
          const SizedBox(height: 8),
          if (!_typeChosen)
            InkWell(
              onTap: _pickType,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: const IgnorePointer(
                child: TextField(
                  readOnly: true,
                  decoration: InputDecoration(
                    hintText: 'Chercher : décharger un camion, ménage…',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
              ),
            )
          else
            Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: CategoryImage(slug: category?.slug ?? ''),
                  ),
                ),
                title: Text(
                  _type?.name ?? 'Autre : écrire mon bara',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(category?.name ?? 'Catégorie à choisir'),
                trailing: TextButton(
                  onPressed: _pickType,
                  child: const Text('Changer'),
                ),
              ),
            ),
          gap,
        ],
        if (_typeChosen) ...[
          TextField(
            controller: _title,
            maxLength: JobDraft.titleMax,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (value) {
              // Un intitulé retouché n'est plus celui du catalogue.
              if (_type != null && value.trim() != _type!.name) {
                setState(() => _type = null);
              }
            },
            decoration: const InputDecoration(
              labelText: 'Intitulé du bara',
              helperText: 'Vous pouvez le préciser : « Décharger un camion de '
                  'cartons ».',
              helperMaxLines: 2,
            ),
          ),
          gap,
          PickerField(
            label: 'Catégorie',
            value: category?.name,
            onTap: () => _pickCategory(categories),
          ),
          gap,
        ],
        TextField(
          controller: _description,
          maxLength: JobDraft.descriptionMax,
          minLines: 3,
          maxLines: 6,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Le travail à faire',
            hintText: 'Ce qu\'il y a à faire, le matériel fourni, ce qu\'il '
                'faut apporter…',
            alignLabelWithHint: true,
          ),
        ),
        gap,
        if (_locked)
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.infoBg,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: const Row(
              children: [
                Icon(Icons.lock_outline_rounded, color: AppColors.infoFg, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Des goomboistes ont déjà pris ce bara : le montant, la '
                    'date, la durée et le lieu ne se modifient plus.',
                    style: TextStyle(color: AppColors.infoFg),
                  ),
                ),
              ],
            ),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: _pay,
                enabled: !_locked,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(7),
                ],
                decoration: const InputDecoration(
                  labelText: 'Montant',
                  suffixText: 'FCFA',
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PickerField(
                label: 'Payé',
                value: _unit.label,
                enabled: !_locked,
                onTap: _pickUnit,
              ),
            ),
          ],
        ),
        gap,
        PickerField(
          label: 'Date et heure',
          value: _scheduledAt == null ? null : Formatters.dateTime(_scheduledAt!),
          icon: Icons.event_rounded,
          enabled: !_locked,
          onTap: _pickDate,
        ),
        gap,
        PickerField(
          label: 'Durée prévue',
          value: _duration == null ? null : Formatters.duration(_duration!),
          enabled: !_locked,
          onTap: _pickDuration,
        ),
        gap,
        InputDecorator(
          decoration: const InputDecoration(labelText: 'Nombre de personnes'),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Une personne de moins',
                onPressed: _workers > JobDraft.workersMin
                    ? () => setState(() => _workers--)
                    : null,
                icon: const Icon(Icons.remove_circle_outline_rounded),
              ),
              Expanded(
                child: Text(
                  '$_workers personne${_workers > 1 ? 's' : ''}',
                  textAlign: TextAlign.center,
                  style: textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: 'Une personne de plus',
                onPressed: _workers < JobDraft.workersMax
                    ? () => setState(() => _workers++)
                    : null,
                icon: const Icon(Icons.add_circle_outline_rounded),
              ),
            ],
          ),
        ),
        gap,
        PickerField(
          label: 'Compétence demandée (facultatif)',
          value: skill?.name ?? (_skillId == null ? null : 'Compétence choisie'),
          helper: 'Avec une compétence, seuls les goomboistes qui l\'ont '
              'sont prévenus.',
          onTap: () => _pickSkill(skills),
        ),
        const SizedBox(height: 22),
        Text('Le lieu', style: textTheme.titleMedium),
        const SizedBox(height: 8),
        PickerField(
          label: 'Commune',
          value: _commune?.label,
          enabled: !_locked,
          onTap: _pickCommune,
        ),
        gap,
        TextField(
          controller: _quartier,
          enabled: !_locked,
          maxLength: JobDraft.quartierMax,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Quartier',
            hintText: 'Angré 7e tranche',
            counterText: '',
          ),
        ),
        gap,
        TextField(
          controller: _address,
          enabled: !_locked,
          maxLength: JobDraft.addressMax,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Adresse ou repère (facultatif)',
            hintText: 'Près de la pharmacie, portail vert',
            helperText: 'Montrée seulement à ceux qui prennent le bara.',
            counterText: '',
          ),
        ),
        gap,
        PickerField(
          label: 'Point sur la carte',
          value: _point == null ? null : 'Lieu placé sur la carte',
          icon: Icons.map_outlined,
          enabled: !_locked,
          helper: 'Les autres ne voient qu\'une zone approximative.',
          onTap: _pickLocation,
        ),
        if (!_editing) ...[
          const SizedBox(height: 22),
          Text('Photos (facultatif)', style: textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Jusqu\'à ${JobDraft.maxPhotos} photos. Sans photo, l\'image de la '
            'catégorie est affichée.',
            style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final photo in _photos)
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      child: SizedBox(
                        width: 78,
                        height: 78,
                        child: AppImage(url: photo.url),
                      ),
                    ),
                    Positioned(
                      top: 2,
                      right: 2,
                      child: InkWell(
                        onTap: () => setState(() => _photos.remove(photo)),
                        child: const CircleAvatar(
                          radius: 11,
                          backgroundColor: AppColors.ink,
                          child: Icon(Icons.close_rounded,
                              size: 14, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              if (_photos.length < JobDraft.maxPhotos)
                InkWell(
                  onTap: _uploading ? null : _choosePhotoSource,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: Container(
                    width: 78,
                    height: 78,
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.border),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Center(
                      child: _uploading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.add_a_photo_outlined,
                              color: AppColors.primary),
                    ),
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 24),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              _error!,
              style: const TextStyle(
                color: AppColors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        SizedBox(
          height: 52,
          child: FilledButton(
            onPressed: _submitting || _uploading ? null : _submit,
            child: _submitting
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : Text(widget.submitLabel),
          ),
        ),
      ],
    );
  }
}
