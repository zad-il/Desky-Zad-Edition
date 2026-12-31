import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/localization/app_translation.dart';
import '../../auth/auth_notifier.dart';

class DeleteAccountDialog extends ConsumerStatefulWidget {
  const DeleteAccountDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const DeleteAccountDialog(),
    );
  }

  @override
  ConsumerState<DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<DeleteAccountDialog> {
  final _confirmationController = TextEditingController();
  bool _isConsentChecked = false;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _confirmationController.dispose();
    super.dispose();
  }

  bool _canDelete(String requiredPhrase) {
    final input = _confirmationController.text.trim().toLowerCase();
    return _isConsentChecked &&
        (input == requiredPhrase.toLowerCase() ||
            input == 'delete' ||
            input == 'excluir minha conta');
  }

  Future<void> _handleDeleteAccount() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final success =
        await ref.read(authStateProvider.notifier).deleteAccount();

    if (mounted) {
      setState(() => _isLoading = false);
      if (success) {
        Navigator.of(context).pop();
      } else {
        setState(() {
          _errorMessage = ref.read(authStateProvider).errorMessage ??
              trMsg('account_delete_failed', fallback: 'Failed to delete account. Check your connection.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(appTranslationProvider);
    final requiredPhrase = t.tr('delete_confirm_phrase', fallback: 'delete');

    return AlertDialog(
      backgroundColor: context.appCard,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 28),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              t.tr('delete_account_title', fallback: 'Delete Account'),
              style: TextStyle(
                color: context.appTextPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.tr('delete_account_warning_intro', fallback: 'This action is permanent and irreversible. Deleting your account will:'),
                style: TextStyle(color: context.appTextSecondary, fontSize: 14),
              ),
              const SizedBox(height: 16),

              _buildBullet(
                icon: Icons.delete_forever_outlined,
                text: t.tr('delete_account_warning_1', fallback: 'Permanently erase all study logs, subjects, goals, and time history.'),
              ),
              const SizedBox(height: 12),
              _buildBullet(
                icon: Icons.group_off_outlined,
                text: t.tr('delete_account_warning_2', fallback: 'Remove you from all study groups, challenges, and community rankings.'),
              ),
              const SizedBox(height: 12),
              _buildBullet(
                icon: Icons.person_off_outlined,
                text: t.tr('delete_account_warning_3', fallback: 'Delete all acquired avatars, items, and achievements without refund.'),
              ),
              const SizedBox(height: 20),

              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.error),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(color: AppColors.error, fontSize: 13),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Consent Checkbox
              InkWell(
                onTap: () {
                  setState(() => _isConsentChecked = !_isConsentChecked);
                },
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Checkbox(
                        value: _isConsentChecked,
                        activeColor: AppColors.error,
                        onChanged: (val) {
                          setState(() => _isConsentChecked = val ?? false);
                        },
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          t.tr('delete_account_consent', fallback: 'I understand the consequences and confirm I want to permanently delete my account.'),
                          style: TextStyle(
                            color: context.appTextPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Confirmation Phrase Input
              Text(
                '${t.tr("type_to_confirm", fallback: "Type exactly")} "$requiredPhrase" ${t.tr("to_confirm", fallback: "to confirm:")}',
                style: TextStyle(
                  color: context.appTextSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _confirmationController,
                style: TextStyle(color: context.appTextPrimary),
                decoration: InputDecoration(
                  hintText: requiredPhrase,
                  hintStyle: TextStyle(color: context.appTextMuted),
                  filled: true,
                  fillColor: context.appSurface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: context.appBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: AppColors.error),
                  ),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
          child: Text(
            t.tr('cancel', fallback: 'Cancel'),
            style: TextStyle(color: context.appTextMuted),
          ),
        ),
        ElevatedButton(
          onPressed: _canDelete(requiredPhrase) && !_isLoading ? _handleDeleteAccount : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.error,
            foregroundColor: Theme.of(context).colorScheme.onError,
            disabledBackgroundColor: AppColors.error.withValues(alpha: 0.3),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          child: _isLoading
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    color: Theme.of(context).colorScheme.onError,
                    strokeWidth: 2,
                  ),
                )
              : Text(
                  t.tr('delete_account', fallback: 'Permanently Delete Account'),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
        ),
      ],
    );
  }

  Widget _buildBullet({required IconData icon, required String text}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.warning, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(color: context.appTextSecondary, fontSize: 13),
          ),
        ),
      ],
    );
  }
}
