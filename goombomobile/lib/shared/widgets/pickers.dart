import 'package:flutter/material.dart';

import '../../core/config/app_theme.dart';

/// Une option d'une liste de choix.
class PickOption<T> {
  const PickOption(this.value, this.label);

  final T value;
  final String label;
}

/// Résultat d'un choix : [cleared] quand « Tout » a été choisi.
class Picked<T> {
  const Picked(this.value) : cleared = false;
  const Picked.cleared()
      : value = null,
        cleared = true;

  final T? value;
  final bool cleared;
}

/// Feuille de choix dans une liste. [allLabel] ajoute l'option « Tout… »
/// qui efface le filtre. Renvoie `null` si la feuille est fermée sans choix.
Future<Picked<T>?> pickOption<T>(
  BuildContext context, {
  required String title,
  required List<PickOption<T>> options,
  T? selected,
  String? allLabel,
}) {
  return showModalBottomSheet<Picked<T>>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.7,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(title, style: Theme.of(context).textTheme.titleMedium),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  if (allLabel != null)
                    _OptionTile(
                      label: allLabel,
                      selected: selected == null,
                      onTap: () =>
                          Navigator.of(context).pop(Picked<T>.cleared()),
                    ),
                  for (final option in options)
                    _OptionTile(
                      label: option.label,
                      selected: option.value == selected,
                      onTap: () =>
                          Navigator.of(context).pop(Picked<T>(option.value)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(label),
      trailing: selected
          ? const Icon(Icons.check_rounded, color: AppColors.primary)
          : null,
      onTap: onTap,
    );
  }
}

/// Puce de filtre : son libellé dit la valeur choisie, toucher ouvre le choix.
class FilterPill extends StatelessWidget {
  const FilterPill({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InputChip(
        avatar: icon == null ? null : Icon(icon, size: 16),
        label: Text(label),
        selected: active,
        showCheckmark: false,
        onPressed: onTap,
      ),
    );
  }
}

/// Champ d'un formulaire qui ouvre un choix (liste, date, carte).
class PickerField extends StatelessWidget {
  const PickerField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.icon = Icons.expand_more_rounded,
    this.enabled = true,
    this.helper,
  });

  final String label;

  /// `null` : rien de choisi.
  final String? value;
  final VoidCallback onTap;
  final IconData icon;
  final bool enabled;
  final String? helper;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InputDecorator(
        isEmpty: value == null,
        decoration: InputDecoration(
          labelText: label,
          helperText: helper,
          helperMaxLines: 2,
          enabled: enabled,
          suffixIcon: Icon(enabled ? icon : Icons.lock_outline_rounded),
        ),
        child: value == null
            ? null
            : Text(
                value!,
                style: TextStyle(
                  color: enabled ? AppColors.ink : AppColors.textSecondary,
                ),
              ),
      ),
    );
  }
}
