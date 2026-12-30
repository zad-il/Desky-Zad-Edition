import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/localization/app_translation.dart';
import '../../core/oauth/oauth_user_info.dart';
import '../../shared/widgets/app_title_bar.dart';
import 'auth_notifier.dart';
import 'signup_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => LoginScreenState();
}

class LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submitLogin() {
    if (_formKey.currentState?.validate() == true) {
      ref.read(authStateProvider.notifier).signInWithEmail(
            email: _emailController.text.trim(),
            password: _passwordController.text.trim(),
          );
    }
  }

  void _handleGoogleSignIn() {
    ref.read(authStateProvider.notifier).signInWithGoogle(
      onSignUpRequired: (userInfo) {
        if (!mounted) return;
        showAccountNotFoundDialog(context, userInfo);
      },
    );
  }

  void showAccountNotFoundDialog(BuildContext context, OAuthUserInfo userInfo) {
    final t = ref.read(appTranslationProvider);
    final desc = t
        .tr(
          'google_account_not_found_desc',
          fallback:
              'Nenhuma conta do Desky / Yeolpumta está vinculada a este e-mail do Google (${userInfo.email}). Deseja criar uma nova conta agora?',
        )
        .replaceAll('{email}', userInfo.email);

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.appCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: context.appBorder),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: context.appPrimary.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.person_add_alt_1_outlined,
                color: context.appPrimary,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                t.tr('account_not_found', fallback: 'Conta não encontrada'),
                style: TextStyle(
                  color: context.appTextPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          desc,
          style: TextStyle(
            color: context.appTextSecondary,
            fontSize: 14,
            height: 1.4,
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              t.tr('cancel', fallback: 'Cancelar'),
              style: TextStyle(
                color: context.appTextMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              if (!mounted) return;
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SignUpScreen(
                    oauthInfo: userInfo,
                    initialEmail: userInfo.email,
                    initialName: userInfo.name,
                  ),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: context.appPrimary,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            child: Text(
              t.tr('create_account', fallback: 'Criar Conta'),
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  void _showForgotPasswordDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ForgotPasswordDialog(
        initialEmail: _emailController.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final t = ref.watch(appTranslationProvider);
    final fieldFillColor = context.appSurface;

    return Scaffold(
      backgroundColor: context.appBackground,
      body: Column(
        children: [
          const AppTitleBar(title: 'Desky'),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                              Text(
                                t.tr('login_title',
                                    fallback: 'Entrar na sua conta'),
                                style: AppTextStyles.displayMedium
                                    .copyWith(color: context.appTextPrimary),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                t.tr('login_subtitle',
                                    fallback:
                                        'Insira suas credenciais para continuar'),
                                style: AppTextStyles.bodyMedium
                                    .copyWith(color: context.appTextSecondary),
                              ),
                              const SizedBox(height: 28),

                              // Error Banner if authentication failed
                              if (authState.errorMessage != null) ...[
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color:
                                        AppColors.error.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: AppColors.error),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.error_outline,
                                          color: AppColors.error, size: 20),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          t.tr(authState.errorMessage!,
                                              fallback:
                                                  authState.errorMessage!),
                                          style: TextStyle(
                                            color: AppColors.error,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 20),
                              ],

                              // Email Field
                              TextFormField(
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                style: TextStyle(color: context.appTextPrimary),
                                decoration: InputDecoration(
                                  labelText: t.tr('email', fallback: 'E-mail'),
                                  labelStyle: TextStyle(
                                      color: context.appTextSecondary),
                                  filled: true,
                                  fillColor: fieldFillColor,
                                  prefixIcon: Icon(Icons.email_outlined,
                                      color: context.appTextSecondary),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide:
                                        BorderSide(color: context.appBorder),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide:
                                        BorderSide(color: context.appBorder),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide:
                                        BorderSide(color: context.appPrimary),
                                  ),
                                ),
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return t.tr('enter_email',
                                        fallback: 'Por favor digite o e-mail');
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 16),

                              // Password Field
                              TextFormField(
                                controller: _passwordController,
                                obscureText: _obscurePassword,
                                style: TextStyle(color: context.appTextPrimary),
                                decoration: InputDecoration(
                                  labelText:
                                      t.tr('password', fallback: 'Senha'),
                                  labelStyle: TextStyle(
                                      color: context.appTextSecondary),
                                  filled: true,
                                  fillColor: fieldFillColor,
                                  prefixIcon: Icon(Icons.lock_outline,
                                      color: context.appTextSecondary),
                                  suffixIcon: IconButton(
                                    icon: Icon(
                                      _obscurePassword
                                          ? Icons.visibility_off_outlined
                                          : Icons.visibility_outlined,
                                      color: context.appTextSecondary,
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        _obscurePassword = !_obscurePassword;
                                      });
                                    },
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide:
                                        BorderSide(color: context.appBorder),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide:
                                        BorderSide(color: context.appBorder),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide:
                                        BorderSide(color: context.appPrimary),
                                  ),
                                ),
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return t.tr('enter_password',
                                        fallback: 'Por favor digite a senha');
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 8),

                              // Forgot Password Link
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: () =>
                                      _showForgotPasswordDialog(context),
                                  child: Text(
                                    t.tr('forgot_password',
                                        fallback: 'Esqueci minha senha'),
                                    style: TextStyle(
                                      color: context.appPrimary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                              // Login Submit Button
                              SizedBox(
                                height: 48,
                                child: ElevatedButton(
                                  onPressed:
                                      authState.isLoading ? null : _submitLogin,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: context.appPrimary,
                                    foregroundColor:
                                        Theme.of(context).colorScheme.onPrimary,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: authState.isLoading
                                      ? SizedBox(
                                          width: 24,
                                          height: 24,
                                          child: CircularProgressIndicator(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onPrimary,
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : Text(
                                          t.tr('login', fallback: 'Entrar'),
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onPrimary,
                                          ),
                                        ),
                                ),
                              ),
                              const SizedBox(height: 20),

                              // Or continue with Divider
                              Row(
                                children: [
                                  Expanded(
                                      child: Divider(color: context.appBorder)),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14),
                                    child: Text(
                                      t.tr('or', fallback: 'or').toUpperCase(),
                                      style: TextStyle(
                                        color: context.appTextMuted,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 1.2,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                      child: Divider(color: context.appBorder)),
                                ],
                              ),
                              const SizedBox(height: 16),
                              // Google Login Button
                              SizedBox(
                                height: 46,
                                width: double.infinity,
                                child: ElevatedButton(
                                  onPressed: authState.isLoading
                                      ? null
                                      : _handleGoogleSignIn,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: const Color(0xFF191919),
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      side:
                                          BorderSide(color: context.appBorder),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Image.asset(
                                        'assets/icons/google_icon.png',
                                        height: 20,
                                        width: 20,
                                        errorBuilder: (_, __, ___) =>
                                            const SizedBox.shrink(),
                                      ),
                                      const SizedBox(width: 12),
                                      Text(
                                        t.tr('continue_with_google',
                                            fallback: 'Continuar com o Google'),
                                        style: TextStyle(
                                          color: Color(0xFF191919),
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 24),

                              // Sign up link
                              Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    t.tr('dont_have_account',
                                        fallback: 'Não tem uma conta? '),
                                    style: TextStyle(
                                        color: context.appTextSecondary),
                                  ),
                                  TextButton(
                                    onPressed: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => const SignUpScreen(),
                                        ),
                                      );
                                    },
                                    child: Text(
                                      t.tr('sign_up', fallback: 'Cadastre-se'),
                                      style: TextStyle(
                                        color: context.appPrimary,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Text(
                                t.tr('legal_disclaimer',
                                    fallback:
                                        'O Desky é um cliente de terceiros independente e de código aberto, não sendo afiliado, endossado, patrocinado ou associado à Pallo Inc. ou ao Yeolpumta (YPT). Todas as marcas registradas pertencem aos seus respectivos proprietários.'),
                                style: TextStyle(
                                  color: context.appTextMuted,
                                  fontSize: 11,
                                  height: 1.3,
                                ),
                                textAlign: TextAlign.center,
                              ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ForgotPasswordDialog extends ConsumerStatefulWidget {
  final String initialEmail;

  const _ForgotPasswordDialog({required this.initialEmail});

  @override
  ConsumerState<_ForgotPasswordDialog> createState() =>
      _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends ConsumerState<_ForgotPasswordDialog> {
  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  late final TextEditingController _emailController;
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();

  int _step = 1; // 1: Send Code, 2: Verify Code, 3: Reset Password
  bool _isLoading = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _newPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    final t = ref.read(appTranslationProvider);
    final authRepo = ref.read(authRepositoryProvider);
    final authNotifier = ref.read(authStateProvider.notifier);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    setState(() {
      _isLoading = true;
      _errorText = null;
    });

    try {
      if (_step == 1) {
        final email = _emailController.text.trim();
        if (email.isEmpty || !_emailPattern.hasMatch(email)) {
          throw Exception(
            t.tr('invalid_email', fallback: 'Please enter a valid email address.'),
          );
        }
        final sent = await authRepo.sendPasswordResetCode(email);
        if (!sent) {
          throw Exception(
            t.tr(
              'auth_send_code_failed',
              fallback: 'Failed to send password reset code.',
            ),
          );
        }
        if (!mounted) return;
        setState(() {
          _step = 2;
          _isLoading = false;
        });
      } else if (_step == 2) {
        final code = _codeController.text.trim();
        if (code.length < 6) {
          throw Exception(
            t.tr(
              'verification_code_min_length',
              fallback: 'Please enter the 6-digit verification code.',
            ),
          );
        }
        final verified = await authRepo.verifyPasswordResetCode(
          _emailController.text.trim(),
          code,
        );
        if (!verified) {
          throw Exception(
            t.tr('auth_invalid_code', fallback: 'Invalid verification code.'),
          );
        }
        if (!mounted) return;
        setState(() {
          _step = 3;
          _isLoading = false;
        });
      } else {
        final pass = _newPasswordController.text;
        if (pass.length < 8) {
          throw Exception(
            t.tr(
              'password_min_length',
              fallback: 'Password must be at least 8 characters long.',
            ),
          );
        }
        final user = await authRepo.resetPassword(
          email: _emailController.text.trim(),
          password: pass,
          code: _codeController.text.trim(),
        );
        if (!mounted) return;
        navigator.pop();
        if (user.jwtToken.isNotEmpty) {
          await authNotifier.checkAuthStatus();
        } else {
          messenger.showSnackBar(
            SnackBar(
              content: Text(
                t.tr(
                  'password_reset_success',
                  fallback: 'Password reset successfully! Please log in.',
                ),
              ),
              backgroundColor: AppColors.success,
            ),
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorText = e
            .toString()
            .replaceAll('Exception: ', '')
            .replaceAll('ApiException: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(appTranslationProvider);

    return AlertDialog(
      backgroundColor: context.appCard,
      title: Text(
        _step == 1
            ? t.tr('forgot_password', fallback: 'Forgot Password')
            : _step == 2
                ? t.tr('enter_verification_code',
                    fallback: 'Enter Verification Code')
                : t.tr('new_password', fallback: 'New Password'),
        style: TextStyle(color: context.appTextPrimary),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_errorText != null) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.error),
                ),
                child: Text(
                  _errorText!,
                  style: const TextStyle(color: AppColors.error, fontSize: 13),
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (_step == 1) ...[
              Text(
                t.tr(
                  'forgot_password_desc',
                  fallback:
                      'Enter your email to receive a 6-digit password reset code:',
                ),
                style: TextStyle(color: context.appTextSecondary, fontSize: 14),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _emailController,
                style: TextStyle(color: context.appTextPrimary),
                decoration: InputDecoration(
                  hintText: t.tr('email', fallback: 'Registered email'),
                  hintStyle: TextStyle(color: context.appTextMuted),
                  filled: true,
                  fillColor: context.appSurface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: context.appBorder),
                  ),
                ),
              ),
            ] else if (_step == 2) ...[
              Text(
                '${t.tr('verification_code_sent', fallback: 'We sent a verification code to')} ${_emailController.text.trim()}:',
                style: TextStyle(color: context.appTextSecondary, fontSize: 14),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _codeController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                style: TextStyle(
                  color: context.appTextPrimary,
                  fontSize: 22,
                  letterSpacing: 6,
                ),
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  hintText: '123456',
                  hintStyle: TextStyle(color: context.appTextMuted),
                  filled: true,
                  fillColor: context.appSurface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: context.appBorder),
                  ),
                ),
              ),
            ] else ...[
              Text(
                t.tr(
                  'new_password_prompt',
                  fallback: 'Create a new password for your account (at least 8 characters):',
                ),
                style: TextStyle(color: context.appTextSecondary, fontSize: 14),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _newPasswordController,
                obscureText: true,
                style: TextStyle(color: context.appTextPrimary),
                decoration: InputDecoration(
                  hintText: t.tr('new_password', fallback: 'New password'),
                  hintStyle: TextStyle(color: context.appTextMuted),
                  filled: true,
                  fillColor: context.appSurface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: context.appBorder),
                  ),
                ),
              ),
            ],
          ],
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
          onPressed: _isLoading ? null : _handleSubmit,
          style: ElevatedButton.styleFrom(
            backgroundColor: context.appPrimary,
            foregroundColor: Theme.of(context).colorScheme.onPrimary,
          ),
          child: _isLoading
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    color: Theme.of(context).colorScheme.onPrimary,
                    strokeWidth: 2,
                  ),
                )
              : Text(
                  _step == 1
                      ? t.tr('send_code', fallback: 'Send Code')
                      : _step == 2
                          ? t.tr('verify_code', fallback: 'Verify')
                          : t.tr('reset_password', fallback: 'Reset Password'),
                  style:
                      TextStyle(color: Theme.of(context).colorScheme.onPrimary),
                ),
        ),
      ],
    );
  }
}
