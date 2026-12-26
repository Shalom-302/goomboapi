import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../shared/widgets/app_image.dart';
import '../../../../shared/widgets/badges.dart';
import '../../../../shared/widgets/pickers.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../catalog/domain/entities/catalog.dart';
import '../../../catalog/presentation/providers/catalog_providers.dart';
import '../../domain/entities/profile.dart';
import '../controllers/profile_controllers.dart';

/// M12 Modifier mon profil : photo, nom ou pseudo, commune, quartier,
/// description et compétences (8 au plus).
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _name = TextEditingController();
  final _quartier = TextEditingController();
  final _bio = TextEditingController();
  Commune? _commune;
  final Set<int> _skillIds = {};
  bool _loaded = false;
  bool _saving = false;
  bool _uploading = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _quartier.dispose();
    _bio.dispose();
    super.dispose();
  }

  void _fill(Profile profile) {
    if (_loaded) return;
    _loaded = true;
    _name.text = profile.fullName;
    _quartier.text = profile.quartier ?? '';
    _bio.text = profile.bio ?? '';
    _commune = profile.commune;
    _skillIds.addAll(profile.skills.map((s) => s.id));
  }

  Future<void> _pickCommune() async {
    final communes = ref.read(communesProvider).valueOrNull;
    final picked = await pickOption<Commune>(
      context,
      title: 'Commune',
      allLabel: 'Ne pas préciser',
      selected: _commune,
      options: [
        if (communes != null)
          for (final c in communes)
            if (c.commune != null) PickOption(c.commune!, c.label),
        if (communes == null)
          for (final c in Commune.values) PickOption(c, c.label),
      ],
    );
    if (picked == null) return;
    setState(() => _commune = picked.value);
  }

  Future<void> _changePhoto(ImageSource source) async {
    final XFile? file;
    try {
      file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1200,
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
    final result = await ref
        .read(myProfileControllerProvider.notifier)
        .uploadPhoto(file.path);
    if (!mounted) return;
    setState(() => _uploading = false);
    result.match(
      (failure) => showMessage(context, failure.message, error: true),
      (_) => showMessage(context, 'Photo mise à jour.'),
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
                _changePhoto(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choisir dans la galerie'),
              onTap: () {
                Navigator.of(sheet).pop();
                _changePhoto(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final update = ProfileUpdate(
      fullName: _name.text.trim(),
      commune: _commune,
      quartier: _quartier.text.trim().isEmpty ? null : _quartier.text.trim(),
      bio: _bio.text.trim().isEmpty ? null : _bio.text.trim(),
      skillIds: _skillIds.toList(),
    );
    final error = update.validate();
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _error = null;
      _saving = true;
    });
    final result =
        await ref.read(myProfileControllerProvider.notifier).save(update);
    if (!mounted) return;
    setState(() => _saving = false);
    result.match(
      (failure) => setState(() => _error = failure.message),
      (_) {
        // Le nom affiché ailleurs vient de la session : on la relit.
        ref.read(authControllerProvider.notifier).refreshUser();
        showMessage(context, 'Profil enregistré.');
        context.pop();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(myProfileControllerProvider);
    final skills = ref.watch(skillsProvider);
    ref.watch(communesProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Modifier mon profil')),
      body: state.when(
        skipLoadingOnRefresh: true,
        skipLoadingOnReload: true,
        loading: () => const LoadingSpinner(),
        error: (error, _) => ErrorView(
          error: error,
          onRetry: () => ref.read(myProfileControllerProvider.notifier).refresh(),
        ),
        data: (profile) {
          _fill(profile);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              Center(
                child: Stack(
                  children: [
                    UserAvatar(
                      name: profile.fullName,
                      photoUrl: profile.photoUrl,
                      radius: 46,
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: IconButton.filled(
                        tooltip: 'Changer la photo',
                        onPressed: _uploading ? null : _choosePhotoSource,
                        icon: _uploading
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.photo_camera_outlined, size: 18),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _name,
                maxLength: 40,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Votre nom ou pseudo',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 14),
              PickerField(
                label: 'Commune',
                value: _commune?.label,
                onTap: _pickCommune,
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _quartier,
                maxLength: 80,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Quartier',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _bio,
                maxLength: 500,
                minLines: 3,
                maxLines: 6,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Quelques mots sur vous',
                  hintText: 'Ce que vous savez faire, votre expérience…',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 14),
              Text('Mes compétences', style: textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                '${_skillIds.length} / ${ProfileUpdate.maxSkills}. Les bara qui '
                'demandent une compétence ne sont proposés qu\'à ceux qui l\'ont.',
                style:
                    textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 8),
              skills.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(16),
                  child: LoadingSpinner(),
                ),
                error: (error, _) => ErrorView(
                  error: error,
                  onRetry: () => ref.invalidate(skillsProvider),
                ),
                data: (all) => Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final skill in all)
                      FilterChip(
                        label: Text(skill.name),
                        selected: _skillIds.contains(skill.id),
                        onSelected: (selected) => setState(() {
                          if (!selected) {
                            _skillIds.remove(skill.id);
                          } else if (_skillIds.length <
                              ProfileUpdate.maxSkills) {
                            _skillIds.add(skill.id);
                          } else {
                            _error = 'Choisissez ${ProfileUpdate.maxSkills} '
                                'compétences au plus.';
                          }
                        }),
                      ),
                  ],
                ),
              ),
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
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? 'Enregistrement…' : 'Enregistrer'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
