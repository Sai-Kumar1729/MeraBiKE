import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../data/cloud_account.dart';
import 'components.dart';
import 'format.dart';
import 'theme/app_theme.dart';

/// Phone number and a one-time SMS code: no passwords. Offered at first run
/// (skippable) and from Settings.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, this.firstRun = false, required this.onDone});

  final bool firstRun;

  /// Signed in (and synced), or skipped.
  final VoidCallback onDone;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

/// Indian mobile numbers: 10 digits starting 6–9.
final _mobile = RegExp(r'^[6-9]\d{9}$');

class _SignInScreenState extends State<SignInScreen> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  String? _verificationId;
  int? _resendToken;
  String? _error;
  bool _busy = false;
  bool _finished = false;
  int _resendIn = 0;
  Timer? _countdown;

  String get _number => '+91${_phone.text.trim()}';

  @override
  void dispose() {
    _countdown?.cancel();
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    // Android may read the SMS and sign in by itself.
    if (state.signedIn && !_finished) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _finish());
    }
    final theme = Theme.of(context);
    final waitingForCode = _verificationId != null;
    return Scaffold(
      appBar: widget.firstRun ? null : AppBar(title: const Text('Sign in')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            if (widget.firstRun) const SizedBox(height: 24),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: Brand.of(context).limeTint,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  waitingForCode
                      ? Icons.sms_outlined
                      : Icons.cloud_done_outlined,
                  size: 30,
                  color: Brand.of(context).onLimeTint,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              waitingForCode ? 'Enter the code' : 'Keep your data safe',
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              waitingForCode
                  ? 'We sent a 6-digit code to +91 ${_phone.text}.'
                  : 'Sign in with your phone number and your refuels come '
                        'back on any phone. We send a one-time code by SMS; '
                        'there is no password.',
            ),
            const SizedBox(height: 24),
            if (!waitingForCode)
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumberNational],
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                decoration: const InputDecoration(
                  labelText: 'Phone number',
                  // Keeps "+91" in view before the rider taps the field.
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                  prefixText: '+91 ',
                  hintText: '10-digit mobile number',
                ),
                onSubmitted: (_) => _send(),
              )
            else
              TextField(
                controller: _code,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                decoration: const InputDecoration(labelText: '6-digit code'),
                onChanged: (code) {
                  if (code.length == 6) _verify();
                },
              ),
            if (_error case final error?) ...[
              const SizedBox(height: 12),
              Text(error, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 20),
            BrandButton(
              label: waitingForCode ? 'Verify' : 'Send code',
              busy: _busy,
              onPressed: waitingForCode ? _verify : _send,
            ),
            if (waitingForCode)
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                            _verificationId = null;
                            _code.clear();
                            _error = null;
                          }),
                    child: const Text('Change number'),
                  ),
                  TextButton(
                    onPressed: _busy || _resendIn > 0 ? null : _send,
                    child: Text(
                      _resendIn > 0
                          ? 'Send again in ${_resendIn}s'
                          : 'Send again',
                    ),
                  ),
                ],
              ),
            if (widget.firstRun) ...[
              const SizedBox(height: 12),
              TextButton(
                onPressed: _busy ? null : widget.onDone,
                child: const Text('Skip for now'),
              ),
              Text(
                'Your data stays on this phone. You can sign in any time '
                'from Settings.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _send() async {
    if (!_mobile.hasMatch(_phone.text.trim())) {
      setState(() => _error = 'Enter your 10-digit mobile number.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await AppScope.read(context)
          .sendCode(_number, resendToken: _resendToken);
      switch (result) {
        case CodeSent(:final verificationId, :final resendToken):
          setState(() {
            _verificationId = verificationId;
            _resendToken = resendToken;
            _busy = false;
          });
          _startCountdown();
        case AutoVerified():
          await _finish();
      }
    } on AccountException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  Future<void> _verify() async {
    final id = _verificationId;
    if (id == null || _busy) return;
    if (_code.text.length != 6) {
      setState(() => _error = 'Enter the 6-digit code from the SMS.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AppScope.read(context).confirmCode(id, _code.text);
      await _finish();
    } on AccountException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  void _startCountdown() {
    _countdown?.cancel();
    setState(() => _resendIn = 30);
    _countdown = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _resendIn <= 1) {
        timer.cancel();
        if (mounted) setState(() => _resendIn = 0);
        return;
      }
      setState(() => _resendIn--);
    });
  }

  /// Signed in: bring phone and account together, then move on.
  Future<void> _finish() async {
    if (_finished || !mounted) return;
    _finished = true;
    setState(() => _busy = true);
    final state = AppScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    final outcome = await state.completeSignIn();
    // A restored bike ends the first run, which closes this screen: say
    // hello before checking whether it is still here.
    switch (outcome) {
      case SignInOutcome.restored when state.log.isNotEmpty:
        messenger.showSnackBar(
          const SnackBar(content: Text('Welcome back! Your data is restored.')),
        );
      case SignInOutcome.failed:
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              "Signed in, but your account couldn't be reached just now. "
              'Your data is safe on this phone; try again from Settings.',
            ),
          ),
        );
      case SignInOutcome.restored ||
          SignInOutcome.uploaded ||
          SignInOutcome.upToDate ||
          SignInOutcome.conflict:
        break;
    }
    if (!mounted) return;
    if (outcome == SignInOutcome.conflict) await _askWhichData(state);
    if (mounted) widget.onDone();
  }

  Future<void> _askWhichData(AppState state) async {
    final conflict = state.syncConflict;
    if (conflict == null) return;
    final saved = conflict.cloud.savedAt;
    setState(() => _busy = false); // the question replaces the spinner
    final useAccount = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Which data should we keep?'),
        content: Text(
          'This phone has ${conflict.phoneRefuels} refuels. Your account '
          'has ${conflict.cloud.refuels}'
          '${saved == null ? '' : ', saved ${date(context, saved)}'}. '
          'The one you choose replaces the other.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Keep this phone's"),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Use my account's"),
          ),
        ],
      ),
    );
    await state.resolveConflict(useAccount: useAccount ?? true);
  }
}
