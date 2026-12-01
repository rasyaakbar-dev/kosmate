import 'package:flutter/material.dart';

import '../../core/di/service_locator.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/kosmate_app_bar.dart';
import '../shared/splash_screen.dart';

import 'package:kosmate/core/errors/user_facing_error.dart';

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isSubmitting = false;
  bool _isComplete = false;
  bool _obscurePassword = true;
  bool _obscureConfirmation = true;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    try {
      await sl.auth.updatePassword(_passwordController.text);
      if (!mounted) return;
      _passwordController.clear();
      _confirmPasswordController.clear();
      setState(() {
        _isComplete = true;
        _isSubmitting = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Gagal memperbarui kata sandi. ${userFacingError(error)}',
          ),
          backgroundColor: AppTheme.destructiveColor,
        ),
      );
    }
  }

  void _continueToApp() {
    Navigator.of(context).pushAndRemoveUntil<void>(
      MaterialPageRoute<void>(builder: (_) => const SplashScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const KosMateAppBar(title: 'Atur Ulang Kata Sandi'),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: _isComplete ? _buildSuccess() : _buildForm(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForm() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            Icons.lock_reset_rounded,
            size: 52,
            color: AppTheme.accentColor,
          ),
          const SizedBox(height: 16),
          const Text(
            'Buat kata sandi baru',
            textAlign: TextAlign.center,
            style: AppTheme.headingMedium,
          ),
          const SizedBox(height: 8),
          const Text(
            'Masukkan dan konfirmasi kata sandi baru untuk akun Anda.',
            textAlign: TextAlign.center,
            style: AppTheme.bodyMuted,
          ),
          const SizedBox(height: 24),
          TextFormField(
            controller: _passwordController,
            enabled: !_isSubmitting,
            obscureText: _obscurePassword,
            decoration: InputDecoration(
              labelText: 'Kata sandi baru',
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              suffixIcon: IconButton(
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Masukkan kata sandi baru';
              }
              if (value.length < 6) {
                return 'Kata sandi harus terdiri dari minimal 6 karakter';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _confirmPasswordController,
            enabled: !_isSubmitting,
            obscureText: _obscureConfirmation,
            decoration: InputDecoration(
              labelText: 'Konfirmasi kata sandi baru',
              prefixIcon: const Icon(Icons.lock_clock_outlined),
              suffixIcon: IconButton(
                onPressed: () => setState(
                  () => _obscureConfirmation = !_obscureConfirmation,
                ),
                icon: Icon(
                  _obscureConfirmation
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Konfirmasi kata sandi baru Anda';
              }
              if (value != _passwordController.text) {
                return 'Kata sandi tidak cocok';
              }
              return null;
            },
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _isSubmitting ? null : _submit,
            icon: _isSubmitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.save_outlined),
            label: Text(
              _isSubmitting ? 'Memperbarui...' : 'Perbarui kata sandi',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuccess() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(
          Icons.check_circle_outline_rounded,
          size: 56,
          color: AppTheme.successColor,
        ),
        const SizedBox(height: 16),
        const Text(
          'Kata sandi diperbarui',
          textAlign: TextAlign.center,
          style: AppTheme.headingMedium,
        ),
        const SizedBox(height: 8),
        const Text(
          'Kata sandi Anda telah diubah. Lanjutkan ke akun KosMate Anda.',
          textAlign: TextAlign.center,
          style: AppTheme.bodyMuted,
        ),
        const SizedBox(height: 24),
        ElevatedButton.icon(
          onPressed: _continueToApp,
          icon: const Icon(Icons.arrow_forward_rounded),
          label: const Text('Lanjutkan'),
        ),
      ],
    );
  }
}
