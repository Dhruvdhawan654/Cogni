import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';
import '../models/user_profile.dart';
import '../core/responsive.dart';
import 'home_shell.dart';

/// Onboarding screen shown when the user opens the app for the first time.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _nameCtrl = TextEditingController();
  final _ageCtrl = TextEditingController();

  @override
  void dispose() { _nameCtrl.dispose(); _ageCtrl.dispose(); super.dispose(); }

  Future<void> _continue() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter your name')));
      return;
    }
    final age = int.tryParse(_ageCtrl.text.trim()) ?? 0;
    await context.read<AppState>().saveProfile(UserProfile(name: name, age: age));
    if (mounted) Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const HomeShell()));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                  horizontal: Responsive.horizontalPadding(context), vertical: 24),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.psychology_rounded, size: 80, color: theme.colorScheme.primary),
                const SizedBox(height: 16),
                Text('Welcome to CogniTrain', style: theme.textTheme.displayMedium, textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text('Your personal brain training companion', style: theme.textTheme.bodyMedium, textAlign: TextAlign.center),
                const SizedBox(height: 48),
                TextField(controller: _nameCtrl, style: theme.textTheme.bodyLarge,
                  decoration: const InputDecoration(hintText: 'Your name', prefixIcon: Icon(Icons.person_rounded))),
                const SizedBox(height: 16),
                TextField(controller: _ageCtrl, keyboardType: TextInputType.number,
                  style: theme.textTheme.bodyLarge,
                  decoration: const InputDecoration(hintText: 'Your age (optional)', prefixIcon: Icon(Icons.cake_rounded))),
                const SizedBox(height: 32),
                SizedBox(width: double.infinity,
                  child: ElevatedButton(onPressed: _continue, child: const Text('Get Started'))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
