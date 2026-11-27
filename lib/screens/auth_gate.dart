import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase_config.dart';
import '../models/patient_profile.dart';
import '../services/supabase_service.dart';
import 'auth/auth_screen.dart';
import 'home/home_screen.dart';
import 'profile/patient_profile_screen.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    if (!SupabaseConfig.isConfigured || SupabaseConfig.client == null) {
      return const AuthScreen();
    }

    return StreamBuilder<AuthState>(
      stream: SupabaseConfig.client!.auth.onAuthStateChange,
      builder: (context, snapshot) {
        // While checking initial local session
        if (snapshot.connectionState == ConnectionState.waiting &&
            SupabaseConfig.client!.auth.currentSession == null) {
          return const Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.psychology_rounded,
                    size: 64,
                    color: Colors.deepPurple,
                  ),
                  SizedBox(height: 16),
                  CircularProgressIndicator(),
                ],
              ),
            ),
          );
        }

        final session = snapshot.hasData
            ? snapshot.data!.session
            : SupabaseConfig.client!.auth.currentSession;

        if (session != null) {
          // Check if patient profile exists in Supabase
          return FutureBuilder<PatientProfile?>(
            future: SupabaseService().getProfile(session.user.id),
            builder: (context, profileSnapshot) {
              if (profileSnapshot.connectionState == ConnectionState.waiting) {
                return const Scaffold(
                  body: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.psychology_rounded,
                          size: 64,
                          color: Colors.deepPurple,
                        ),
                        SizedBox(height: 16),
                        CircularProgressIndicator(),
                      ],
                    ),
                  ),
                );
              }

              final profile = profileSnapshot.data;
              if (profile == null) {
                // First-time patient profile creation
                return const PatientProfileScreen(isInitialSetup: true);
              }

              return const HomeScreen();
            },
          );
        } else {
          return const AuthScreen();
        }
      },
    );
  }
}
