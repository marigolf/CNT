import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_state.dart';
import '../app_text.dart';
import '../main.dart' show kBrand;
import '../ypt_api.dart';
import 'language_settings.dart';

class ForgotPasswordScreen extends StatefulWidget {
  final String initialEmail;
  const ForgotPasswordScreen({super.key, this.initialEmail = ''});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  late final TextEditingController _emailController;
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  bool _sendingCode = false;
  bool _codeSent = false;
  bool _verifyingCode = false;
  String? _verifiedPair;
  bool _submitting = false;
  bool _obscurePw = true;
  bool _obscureConfirm = true;
  String? _errorText;
  String? _infoText;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  bool get _isCurrentCodeVerified {
    final pair =
        '${_emailController.text.trim()}|${_codeController.text.trim()}';
    return _verifiedPair != null &&
        _codeController.text.trim().isNotEmpty &&
        _verifiedPair == pair;
  }

  String _formatApiError(Object error, String Function(String) text) {
    final raw = error is YptApiException ? error.message : error.toString();
    final lower = raw.toLowerCase();
    if (lower.contains('captcha') ||
        lower.contains('recaptcha') ||
        lower.contains('turnstile') ||
        raw == 'http_429') {
      return text('captcha_guidance');
    }
    if (raw.startsWith('http_') || raw.length <= 4) {
      return errorMessage(raw);
    }
    return raw;
  }

  Future<void> _sendCode() async {
    final app = context.read<AppState>();
    String text(String key) => AppText.text(app.languageCode, key);
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
      setState(() {
        _errorText = text('invalid_email');
        _infoText = null;
      });
      return;
    }
    setState(() {
      _sendingCode = true;
      _errorText = null;
      _infoText = null;
    });
    try {
      await app.sendPasswordResetCode(email);
      if (!mounted) return;
      setState(() {
        _codeSent = true;
        _verifiedPair = null;
        _infoText = text('code_sent');
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorText = _formatApiError(e, text));
    } finally {
      if (mounted) setState(() => _sendingCode = false);
    }
  }

  Future<bool> _verifyCode() async {
    final app = context.read<AppState>();
    String text(String key) => AppText.text(app.languageCode, key);
    final email = _emailController.text.trim();
    final code = _codeController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _errorText = text('invalid_email'));
      return false;
    }
    if (code.isEmpty) {
      setState(() => _errorText = text('enter_verification_code'));
      return false;
    }
    setState(() {
      _verifyingCode = true;
      _errorText = null;
      _infoText = null;
    });
    try {
      await app.verifySignupCode(email, code);
      if (!mounted) return false;
      setState(() {
        _verifiedPair = '$email|$code';
        _infoText = text('code_verified');
      });
      return true;
    } catch (e) {
      if (!mounted) return false;
      setState(() => _errorText = _formatApiError(e, text));
      return false;
    } finally {
      if (mounted) setState(() => _verifyingCode = false);
    }
  }

  Future<void> _submitReset() async {
    if (_submitting) return;
    final app = context.read<AppState>();
    String text(String key) => AppText.text(app.languageCode, key);
    final email = _emailController.text.trim();
    final code = _codeController.text.trim();
    final pw = _passwordController.text;
    final confirm = _confirmController.text;

    if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
      setState(() => _errorText = text('invalid_email'));
      return;
    }
    if (code.isEmpty) {
      setState(() => _errorText = text('enter_verification_code'));
      return;
    }
    if (!AppState.isValidYptPassword(pw)) {
      setState(() => _errorText = text('password_rule_hint'));
      return;
    }
    if (pw != confirm) {
      setState(() => _errorText = text('passwords_do_not_match'));
      return;
    }

    setState(() {
      _submitting = true;
      _errorText = null;
      _infoText = null;
    });
    try {
      if (!_isCurrentCodeVerified) {
        await app.verifySignupCode(email, code);
        _verifiedPair = '$email|$code';
      }
      await app.resetPasswordAndLogin(
        email: email,
        password: pw,
        code: code,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorText = _formatApiError(e, text);
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    String text(String key) => AppText.text(st.languageCode, key);
    final pw = _passwordController.text;
    final pwValid = AppState.isValidYptPassword(pw);

    return Scaffold(
      appBar: AppBar(
        title: Text('CNT · ${text('reset_password_title')}'),
        actions: const [LanguageSettingsButton()],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'CNT',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 2),
                Text(
                  text('reset_password_title'),
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: kBrand,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        enabled: !_submitting,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: text('account_email'),
                          prefixIcon: const Icon(Icons.alternate_email),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 54,
                      child: OutlinedButton(
                        onPressed:
                            (_sendingCode || _submitting) ? null : _sendCode,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: kBrand,
                          side:
                              BorderSide(color: kBrand.withValues(alpha: 0.6)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: _sendingCode
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(
                                text(_codeSent ? 'resend_code' : 'send_code')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _codeController,
                        keyboardType: TextInputType.number,
                        enabled: !_submitting,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: text('verification_code'),
                          prefixIcon: const Icon(Icons.pin_outlined),
                          suffixIcon: _isCurrentCodeVerified
                              ? const Icon(Icons.check_circle,
                                  color: Colors.greenAccent, size: 20)
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 54,
                      child: OutlinedButton(
                        onPressed: (_verifyingCode ||
                                _submitting ||
                                _codeController.text.trim().isEmpty)
                            ? null
                            : _verifyCode,
                        style: OutlinedButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: _verifyingCode
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(text('verify_code')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _passwordController,
                  obscureText: _obscurePw,
                  enabled: !_submitting,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: text('new_password'),
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePw
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 18,
                      ),
                      onPressed: () => setState(() => _obscurePw = !_obscurePw),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  text('password_rule_hint'),
                  style: TextStyle(
                    fontSize: 11.5,
                    color: pw.isEmpty
                        ? Colors.grey[500]
                        : (pwValid ? Colors.greenAccent : kBrand),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _confirmController,
                  obscureText: _obscureConfirm,
                  enabled: !_submitting,
                  onSubmitted: (_) => _submitReset(),
                  decoration: InputDecoration(
                    labelText: text('confirm_new_password'),
                    prefixIcon: const Icon(Icons.lock_reset_outlined),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureConfirm
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 18,
                      ),
                      onPressed: () =>
                          setState(() => _obscureConfirm = !_obscureConfirm),
                    ),
                  ),
                ),
                if (_infoText != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _infoText!,
                    style: const TextStyle(
                        color: Colors.greenAccent, fontSize: 12.5),
                  ),
                ],
                if (_errorText != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _errorText!,
                    style: const TextStyle(
                        color: Colors.redAccent, fontSize: 12.5),
                  ),
                ],
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: _submitting ? null : _submitReset,
                  style: FilledButton.styleFrom(
                    backgroundColor: kBrand,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _submitting
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          text('reset_password_action'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
