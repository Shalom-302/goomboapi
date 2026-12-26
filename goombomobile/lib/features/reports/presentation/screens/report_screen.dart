import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../shared/widgets/badges.dart';
import '../../domain/entities/report.dart';
import '../providers/report_providers.dart';

/// M15 Signaler : motif, précisions, envoi. Le bara et la personne
/// concernés viennent de l'écran d'origine.
class ReportScreen extends ConsumerStatefulWidget {
  const ReportScreen({super.key, this.jobId, this.userId});

  final int? jobId;
  final int? userId;

  @override
  ConsumerState<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends ConsumerState<ReportScreen> {
  final _details = TextEditingController();
  ReportReason? _reason;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    FocusScope.of(context).unfocus();
    final draft = ReportDraft(
      targetUserId: widget.userId,
      jobId: widget.jobId,
      reason: _reason,
      details: _details.text.trim(),
    );
    final error = draft.validate();
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _error = null;
      _sending = true;
    });
    final result = await ref.read(createReportUseCaseProvider).call(draft);
    if (!mounted) return;
    setState(() => _sending = false);
    result.match(
      (failure) => setState(() => _error = failure.message),
      (_) {
        showMessage(
          context,
          'Signalement envoyé. Notre équipe va l\'examiner.',
        );
        context.pop();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final aboutPerson = widget.userId != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Signaler')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Text(
            aboutPerson
                ? 'Que s\'est-il passé avec cette personne ?'
                : 'Qu\'est-ce qui ne va pas avec ce bara ?',
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'Votre signalement reste confidentiel : seule l\'équipe GOOMBO '
            'le lit.',
            style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 8),
          for (final reason in ReportReason.values)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                _reason == reason
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: _reason == reason
                    ? AppColors.primary
                    : AppColors.textSecondary,
              ),
              title: Text(reason.label),
              onTap: () => setState(() => _reason = reason),
            ),
          const SizedBox(height: 8),
          TextField(
            controller: _details,
            maxLength: 1000,
            minLines: 4,
            maxLines: 8,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Précisions',
              hintText: 'Expliquez ce qui s\'est passé (10 caractères au moins).',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 16),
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
              onPressed: _sending ? null : _send,
              child: Text(_sending ? 'Envoi…' : 'Envoyer le signalement'),
            ),
          ),
        ],
      ),
    );
  }
}
