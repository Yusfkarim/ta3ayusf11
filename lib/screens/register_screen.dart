import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';
import '../services/language_service.dart';
import 'home_screen.dart';
import '../theme/app_theme.dart';
import '../widgets/clay_widgets.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _authService = AuthService();

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  String? _errorMessage;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1000));
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(parent: _animationController, curve: Curves.easeInOut));
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await _authService.createAccountWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        displayName: _nameController.text.trim(),
      );
      if (mounted)
        Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (_) => const HomeScreen()),
            (route) => false);
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
      });
    } finally {
      if (mounted)
        setState(() {
          _isLoading = false;
        });
    }
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required LanguageService lang,
    bool isPassword = false,
    bool obscureText = false,
    VoidCallback? toggleObscure,
    TextInputType keyboardType = TextInputType.text,
    TextDirection textDirection = TextDirection.rtl,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      textDirection: textDirection,
      style: const TextStyle(fontSize: 15),
      decoration: InputDecoration(
        labelText: label,
        labelStyle:
            lang.getTextStyle(color: AppDesign.textSecondary, fontSize: 14),
        prefixIcon: Icon(icon, color: AppDesign.primary, size: 20),
        suffixIcon: isPassword
            ? IconButton(
                icon: Icon(
                    obscureText
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                    color: AppDesign.textSecondary,
                    size: 20),
                onPressed: toggleObscure,
              )
            : null,
      ),
      validator: validator,
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageService>(context);

    return Directionality(
      textDirection: lang.textDirection,
      child: Scaffold(
        backgroundColor: AppDesign.background,
        body: SafeArea(
          child: Column(
            children: [
              // Back button
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Align(
                  alignment:
                      lang.isRTL ? Alignment.centerRight : Alignment.centerLeft,
                  child: GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppDesign.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppDesign.border),
                      ),
                      child: Icon(
                        lang.isRTL
                            ? Icons.arrow_forward_ios_rounded
                            : Icons.arrow_back_ios_rounded,
                        color: AppDesign.primary,
                        size: 18,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 24),
                    child: FadeTransition(
                      opacity: _fadeAnimation,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // Logo
                            Container(
                              width: 84,
                              height: 84,
                              decoration: BoxDecoration(
                                gradient: AppDesign.primaryGradient,
                                borderRadius: BorderRadius.circular(24),
                                boxShadow: AppDesign.cardShadow,
                              ),
                              child: const Icon(Icons.person_add_alt_1_rounded,
                                  size: 44, color: Colors.white),
                            ),
                            const SizedBox(height: 24),
                            // Title
                            Text(
                              lang.createAccount,
                              style: lang.getTextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                  color: AppDesign.textPrimary),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              lang.joinUs,
                              style: lang.getTextStyle(
                                  fontSize: 14, color: AppDesign.textSecondary),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 36),
                            // Form Card
                            Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: AppDesign.surface,
                                borderRadius:
                                    BorderRadius.circular(AppDesign.radiusLg),
                                border: Border.all(color: AppDesign.border),
                                boxShadow: AppDesign.cardShadow,
                              ),
                              child: Form(
                                key: _formKey,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _buildInputField(
                                      controller: _nameController,
                                      label: lang.fullName,
                                      icon: Icons.person_outlined,
                                      lang: lang,
                                      validator: (value) =>
                                          value == null || value.isEmpty
                                              ? lang.enterName
                                              : null,
                                    ),
                                    const SizedBox(height: 14),
                                    _buildInputField(
                                      controller: _emailController,
                                      label: lang.email,
                                      icon: Icons.email_outlined,
                                      lang: lang,
                                      keyboardType: TextInputType.emailAddress,
                                      textDirection: TextDirection.ltr,
                                      validator: (value) {
                                        if (value == null || value.isEmpty)
                                          return lang.enterEmail;
                                        if (!value.contains('@'))
                                          return lang.invalidEmail;
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: 14),
                                    _buildInputField(
                                      controller: _passwordController,
                                      label: lang.password,
                                      icon: Icons.lock_outlined,
                                      lang: lang,
                                      isPassword: true,
                                      obscureText: _obscurePassword,
                                      textDirection: TextDirection.ltr,
                                      toggleObscure: () => setState(() =>
                                          _obscurePassword = !_obscurePassword),
                                      validator: (value) {
                                        if (value == null || value.isEmpty)
                                          return lang.enterPassword;
                                        if (value.length < 6)
                                          return lang.passwordTooShort;
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: 14),
                                    _buildInputField(
                                      controller: _confirmPasswordController,
                                      label: lang.confirmPassword,
                                      icon: Icons.lock_outlined,
                                      lang: lang,
                                      isPassword: true,
                                      obscureText: _obscureConfirmPassword,
                                      textDirection: TextDirection.ltr,
                                      toggleObscure: () => setState(() =>
                                          _obscureConfirmPassword =
                                              !_obscureConfirmPassword),
                                      validator: (value) {
                                        if (value == null || value.isEmpty)
                                          return lang.confirmPasswordRequired;
                                        if (value != _passwordController.text)
                                          return lang.passwordMismatch;
                                        return null;
                                      },
                                    ),
                                    if (_errorMessage != null) ...[
                                      const SizedBox(height: 14),
                                      Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: Colors.red[50],
                                          borderRadius: BorderRadius.circular(
                                              AppDesign.radiusSm),
                                          border: Border.all(
                                              color: Colors.red[200]!),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(Icons.error_outline_rounded,
                                                color: Colors.red[700],
                                                size: 20),
                                            const SizedBox(width: 8),
                                            Expanded(
                                                child: Text(_errorMessage!,
                                                    style: lang.getTextStyle(
                                                        color: Colors.red[700],
                                                        fontSize: 13))),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                    ],
                                    const SizedBox(height: 8),
                                    // Register Button
                                    RaisedPillButton(
                                      label: lang.createAccount,
                                      onPressed:
                                          _isLoading ? null : _register,
                                      isLoading: _isLoading,
                                      textStyle: lang.getTextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white),
                                      height: 56,
                                      width: double.infinity,
                                    ),
                                    const SizedBox(height: 12),
                                    TextButton(
                                      onPressed: () => Navigator.pop(context),
                                      child: RichText(
                                        text: TextSpan(
                                          children: [
                                            TextSpan(
                                                text: '${lang.haveAccount} ',
                                                style: lang.getTextStyle(
                                                    color:
                                                        AppDesign.textSecondary,
                                                    fontSize: 14)),
                                            TextSpan(
                                                text: lang.loginNow,
                                                style: lang.getTextStyle(
                                                    color: AppDesign.primary,
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 14)),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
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
        ),
      ),
    );
  }
}
