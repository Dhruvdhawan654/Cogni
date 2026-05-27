import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/theme.dart';
import 'providers/app_state.dart';
import 'services/storage_service.dart';
import 'screens/onboarding_screen.dart';
import 'screens/home_shell.dart';
import 'screens/games/pattern_game_screen.dart';
import 'screens/games/card_match_game_screen.dart';
import 'screens/games/sequence_game_screen.dart';
import 'screens/games/word_game_screen.dart';
import 'package:firebase_core/firebase_core.dart';
import 'screens/login_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  final storage = StorageService();
  await storage.init();
  runApp(CogniTrainApp(storage: storage));
}

class CogniTrainApp extends StatelessWidget {
  final StorageService storage;
  const CogniTrainApp({super.key, required this.storage});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppState(storage)..load(),
      child: Consumer<AppState>(
        builder: (context, state, _) {
          return MaterialApp(
            title: 'CogniTrain',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            home: FirebaseAuth.instance.currentUser != null
                ? const HomeShell()
                : const LoginScreen(),
            routes: {
              '/game/pattern': (_) => const PatternGameScreen(),
              '/game/card_match': (_) => const CardMatchGameScreen(),
              '/game/sequence': (_) => const SequenceGameScreen(),
              '/game/word': (_) => const WordGameScreen(),
            },
          );
        },
      ),
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.psychology_rounded, size: 80, color: AppTheme.primarySeed),
            const SizedBox(height: 16),
            Text('CogniTrain', style: Theme.of(context).textTheme.displayMedium),
            const SizedBox(height: 24),
            const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
