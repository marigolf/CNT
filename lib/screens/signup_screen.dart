import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_state.dart';
import '../app_text.dart';
import '../main.dart' show kBrand, kCard, kCard2;
import '../models.dart';
import '../ypt_api.dart';
import 'language_settings.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();
  final TextEditingController _nicknameController = TextEditingController();

  int _step = 0; // 0: Sign up, 1: Create nickname, 2: Category
  bool _sendingCode = false;
  bool _codeSent = false;
  bool _verifyingCode = false;
  String? _verifiedPair; // "$email|$code"
  bool _submitting = false;
  bool _obscurePw = true;
  bool _obscureConfirm = true;
  String? _errorText;
  String? _infoText;

  // Step 3 (Category) state
  int _selectedCountryId = 22; // TURKEY default
  List<CountryOption> _countries = const [
    CountryOption(
      id: 22,
      title: 'TURKEY',
      code: 'TR',
      timezone: 'Europe/Istanbul',
    ),
  ];
  List<CategoryOption> _categories = CategoryOption.verifiedTurkeyDefaults;
  int? _selectedCategoryId = 194; // Lise 9–12, mezun ve YKS
  bool _categoriesLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    _nicknameController.dispose();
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
      await app.sendSignupCode(email);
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

  Future<void> _submitStep1() async {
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
      await app.beginEmailAccountSignup(
        email: email,
        password: pw,
        code: code,
      );
      if (!mounted) return;
      setState(() {
        _step = 1;
        _submitting = false;
        _errorText = null;
        _infoText = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorText = _formatApiError(e, text);
        _submitting = false;
      });
    }
  }

  Future<void> _submitStep2Nickname() async {
    if (_submitting) return;
    final app = context.read<AppState>();
    String text(String key) => AppText.text(app.languageCode, key);
    final nickname = _nicknameController.text.trim();
    final bytes = AppState.utf8ByteLength(nickname);
    if (nickname.isEmpty) {
      setState(() => _errorText = text('nickname_empty_error'));
      return;
    }
    if (bytes > 60) {
      setState(() => _errorText = text('nickname_too_long_error'));
      return;
    }
    setState(() {
      _submitting = true;
      _errorText = null;
    });
    try {
      await app.submitSignupNickname(nickname);
      if (!mounted) return;
      setState(() {
        _step = 2;
        _submitting = false;
        _errorText = null;
      });
      _loadCountriesAndCategories(_selectedCountryId);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorText = _formatApiError(e, text);
        _submitting = false;
      });
    }
  }

  Future<void> _loadCountriesAndCategories(int countryId) async {
    final app = context.read<AppState>();
    setState(() => _categoriesLoading = true);
    try {
      final results = await Future.wait<Object>([
        app.fetchSignupCountries().catchError((_) => _countries),
        app.fetchSignupCategories(countryId),
      ]);
      if (!mounted) return;
      final fetchedCountries = results[0] as List<CountryOption>;
      final fetchedCategories = results[1] as List<CategoryOption>;
      setState(() {
        if (fetchedCountries.isNotEmpty) {
          _countries = fetchedCountries;
        }
        if (fetchedCategories.isNotEmpty) {
          _categories = fetchedCategories;
          if (!_categories.any((c) => c.id == _selectedCategoryId)) {
            final yks = _categories.where((c) => c.id == 194);
            _selectedCategoryId =
                yks.isNotEmpty ? 194 : _categories.first.id;
          }
        }
      });
    } catch (e) {
      if (!mounted) return;
      String text(String key) => AppText.text(app.languageCode, key);
      setState(() => _errorText = _formatApiError(e, text));
    } finally {
      if (mounted) setState(() => _categoriesLoading = false);
    }
  }

  Future<void> _changeCountry(int? nextCountryId) async {
    if (nextCountryId == null || nextCountryId == _selectedCountryId) return;
    final app = context.read<AppState>();
    setState(() {
      _selectedCountryId = nextCountryId;
      _categoriesLoading = true;
      _errorText = null;
    });
    try {
      final list = await app.fetchSignupCategories(nextCountryId);
      if (!mounted) return;
      setState(() {
        _categories = list;
        _selectedCategoryId = list.isNotEmpty ? list.first.id : null;
      });
    } catch (e) {
      if (!mounted) return;
      String text(String key) => AppText.text(app.languageCode, key);
      setState(() => _errorText = _formatApiError(e, text));
    } finally {
      if (mounted) setState(() => _categoriesLoading = false);
    }
  }

  Future<void> _submitStep3Category() async {
    final categoryId = _selectedCategoryId;
    if (_submitting || categoryId == null) return;
    final app = context.read<AppState>();
    String text(String key) => AppText.text(app.languageCode, key);
    setState(() {
      _submitting = true;
      _errorText = null;
    });
    try {
      await app.completeSignupCategory(categoryId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(text('account_created_success'))),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorText = _formatApiError(e, text);
        _submitting = false;
      });
    }
  }

  Future<void> _handleBack() async {
    if (_submitting) return;
    if (_step == 2) {
      setState(() {
        _step = 1;
        _errorText = null;
      });
      return;
    }
    final app = context.read<AppState>();
    if (app.onboardingInProgress) {
      await app.logout();
    }
    if (mounted) Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    String text(String key) => AppText.text(st.languageCode, key);

    return PopScope(
      canPop: _step == 0 && !st.onboardingInProgress,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleBack();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _submitting ? null : _handleBack,
          ),
          title: Text(
            _step == 0
                ? 'CNT · ${text('sign_up')}'
                : _step == 1
                    ? text('create_nickname')
                    : text('select_category'),
          ),
          actions: const [LanguageSettingsButton()],
        ),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: _step == 2 ? 460 : 380),
              child: _step == 0
                  ? _buildStep1SignUp(text)
                  : _step == 1
                      ? _buildStep2Nickname(text)
                      : _buildStep3Category(text),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStep1SignUp(String Function(String) text) {
    final pw = _passwordController.text;
    final pwValid = AppState.isValidYptPassword(pw);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'CNT',
          style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 2),
        Text(
          text('sign_up'),
          style: const TextStyle(
            fontSize: 26,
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
                  suffixIcon: _emailController.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: _submitting
                              ? null
                              : () {
                                  _emailController.clear();
                                  setState(() => _verifiedPair = null);
                                },
                        ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 54,
              child: OutlinedButton(
                onPressed: (_sendingCode || _submitting) ? null : _sendCode,
                style: OutlinedButton.styleFrom(
                  foregroundColor: kBrand,
                  side: BorderSide(color: kBrand.withValues(alpha: 0.6)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _sendingCode
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(text(_codeSent ? 'resend_code' : 'send_code')),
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
                        child: CircularProgressIndicator(strokeWidth: 2),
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
            labelText: text('enter_password'),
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
          onSubmitted: (_) => _submitStep1(),
          decoration: InputDecoration(
            labelText: text('confirm_password'),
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
            style: const TextStyle(color: Colors.greenAccent, fontSize: 12.5),
          ),
        ],
        if (_errorText != null) ...[
          const SizedBox(height: 10),
          Text(
            _errorText!,
            style: const TextStyle(color: Colors.redAccent, fontSize: 12.5),
          ),
        ],
        const SizedBox(height: 18),
        FilledButton(
          onPressed: _submitting ? null : _submitStep1,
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
                  text('continue_step'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildStep2Nickname(String Function(String) text) {
    final byteLen = AppState.utf8ByteLength(_nicknameController.text.trim());
    final overLimit = byteLen > 60;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Text(
            text('create_nickname'),
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 28),
        Center(
          child: Text(
            '$byteLen/60 ${text('bytes_label')}',
            style: TextStyle(
              fontSize: 13,
              color: overLimit ? Colors.redAccent : Colors.grey[400],
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _nicknameController,
          autofocus: true,
          textAlign: TextAlign.center,
          enabled: !_submitting,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _submitStep2Nickname(),
          decoration: InputDecoration(
            hintText: text('enter_your_nickname'),
          ),
        ),
        if (_errorText != null) ...[
          const SizedBox(height: 12),
          Text(
            _errorText!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.redAccent, fontSize: 12.5),
          ),
        ],
        const SizedBox(height: 22),
        FilledButton(
          onPressed: (_submitting || overLimit) ? null : _submitStep2Nickname,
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
                  text('done'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildStep3Category(String Function(String) text) {
    // Preserve server section order as received.
    final grouped = <String, List<CategoryOption>>{};
    for (final cat in _categories) {
      final key = cat.section.isNotEmpty ? cat.section : text('select_category');
      grouped.putIfAbsent(key, () => []).add(cat);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          text('select_category'),
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          text('category_24h_notice'),
          style: TextStyle(color: Colors.grey[400], fontSize: 13),
        ),
        const SizedBox(height: 16),
        if (_countries.length > 1) ...[
          InputDecorator(
            decoration: InputDecoration(
              labelText: text('country_label'),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                isExpanded: true,
                value: _countries.any((c) => c.id == _selectedCountryId)
                    ? _selectedCountryId
                    : _countries.first.id,
                items: _countries
                    .map(
                      (c) => DropdownMenuItem<int>(
                        value: c.id,
                        child: Text(c.title),
                      ),
                    )
                    .toList(),
                onChanged: _submitting ? null : _changeCountry,
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
        if (_categoriesLoading && _categories.isEmpty)
          const Padding(
            padding: EdgeInsets.all(28),
            child: Center(child: CircularProgressIndicator()),
          )
        else
          ...grouped.entries.map((entry) {
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: kCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
              ),
              child: Column(
                children: [
                  Text(
                    entry.key,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[400],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: entry.value.map((cat) {
                      final selected = _selectedCategoryId == cat.id;
                      return InkWell(
                        borderRadius: BorderRadius.circular(24),
                        onTap: _submitting
                            ? null
                            : () =>
                                setState(() => _selectedCategoryId = cat.id),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: selected ? kBrand : kCard2,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: selected
                                  ? kBrand
                                  : Colors.white.withValues(alpha: 0.14),
                            ),
                          ),
                          child: Text(
                            cat.title,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight:
                                  selected ? FontWeight.bold : FontWeight.w500,
                              color: selected ? Colors.white : Colors.grey[200],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            );
          }),
        if (_errorText != null) ...[
          const SizedBox(height: 8),
          Text(
            _errorText!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.redAccent, fontSize: 12.5),
          ),
        ],
        const SizedBox(height: 14),
        FilledButton(
          onPressed: (_submitting || _selectedCategoryId == null)
              ? null
              : _submitStep3Category,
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
                  text('done'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
        ),
      ],
    );
  }
}
