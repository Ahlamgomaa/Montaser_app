import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_scope.dart';
import '../../../app/routes.dart';
import '../../../core/links.dart';
import '../../../core/theme/dimens.dart';
import '../../../core/theme/palette.dart';
import '../../../core/widgets/app_field.dart';
import '../../../data/api/api_failure.dart';
import '../../../data/store/fingerprint_lock.dart';

/// Deleting the account, for good.
///
/// Google Play requires it of any app that lets somebody create one. The
/// password is asked for because there is no undoing this: a phone left
/// unlocked on a counter should not be enough to end its owner's account.
///
/// A dialog rather than a sheet: a sheet opened from a tab sits under the
/// app's bottom bar, which covered the very button it was opened for.
class DeleteAccountDialog extends StatefulWidget {
  const DeleteAccountDialog({super.key});

  static Future<void> open(BuildContext context) => showDialog<void>(
    context: context,
    builder: (_) => const DeleteAccountDialog(),
  );

  @override
  State<DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<DeleteAccountDialog> {
  final _password = TextEditingController();

  bool _sending = false;
  String? _fault;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;

    /* Not dismissed underneath a deletion already on its way. */
    return PopScope(
      canPop: !_sending,
      child: AlertDialog(
        scrollable: true,
        icon: CircleAvatar(
          radius: 28,
          backgroundColor: colors.danger.withValues(alpha: 0.12),
          child: Icon(
            Icons.delete_outline_rounded,
            size: 28,
            color: colors.danger,
          ),
        ),
        title: const Text('حذف الحساب نهائياً؟', textAlign: TextAlign.center),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'سيُحذف حسابك ولن تستطيع استرجاعه أو الدخول به مرة أخرى.',
              textAlign: TextAlign.center,
              style: context.type.bodySmall?.copyWith(color: colors.inkSoft),
            ),
            if (onIphone) ...[
              Gap.h8,
              Text(
                'نحتفظ ببيانات الطلبات والفواتير السابقة للمدة التي تتطلبها '
                'الحسابات والقوانين.',
                textAlign: TextAlign.center,
                style: context.type.bodySmall?.copyWith(color: colors.inkSoft),
              ),
            ],
            Gap.h16,
            AppField(
              label: 'كلمة المرور',
              hint: 'اكتبها لتأكيد الحذف',
              controller: _password,
              glyph: Icons.lock_outline_rounded,
              obscure: true,
            ),
            if (_fault != null) ...[
              Gap.h12,
              Text(
                _fault!,
                style: context.type.bodySmall?.copyWith(color: colors.danger),
              ),
            ],
            Gap.h24,
            FilledButton(
              onPressed: _sending ? null : _send,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                backgroundColor: colors.danger,
              ),
              child: Text(_sending ? 'جارٍ الحذف…' : 'احذف حسابي نهائياً'),
            ),
            Gap.h8,
            OutlinedButton(
              onPressed: _sending
                  ? null
                  : () => Navigator.of(context).pop(),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              child: const Text('تراجع'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _send() async {
    if (_password.text.isEmpty) {
      setState(() => _fault = 'اكتب كلمة المرور لتأكيد الحذف.');

      return;
    }

    setState(() {
      _sending = true;
      _fault = null;
    });

    /* Taken first: the page underneath belongs to the account being ended. */
    final navigator = Navigator.of(context);
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);

    try {
      await AppScope.session(context).deleteAccount(password: _password.text);
    } on ApiFailure catch (fault) {
      if (mounted) {
        setState(() {
          _sending = false;
          _fault = fault.faultIn('password') ?? fault.message;
        });
      }

      return;
    }

    /*
     * Left at once for the account tab, which is open to a guest. Staying, the
     * router's guard would answer first and put up the sign-in form — for an
     * account that has just been deleted.
     */
    if (mounted) {
      navigator.pop();
    }

    router.go(Path.account);
    messenger
      ..clearSnackBars()
      ..showSnackBar(const SnackBar(content: Text('تم حذف حسابك.')));

    /* It guarded an account that no longer exists. */
    await FingerprintLock.instance.turnOff();
  }
}
