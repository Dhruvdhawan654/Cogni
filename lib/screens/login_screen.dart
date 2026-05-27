import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import 'home_shell.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {

  final TextEditingController emailController =
  TextEditingController();

  final TextEditingController passwordController =
  TextEditingController();

  final AuthService authService = AuthService();
  bool isPasswordHidden = true;

  bool isLogin = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("CogniTrain Auth"),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [

            TextField(
              controller: emailController,
              decoration: const InputDecoration(
                labelText: "Email",
              ),
            ),

            const SizedBox(height: 20),

            TextField(
              controller: passwordController,
              obscureText: isPasswordHidden,

              decoration: InputDecoration(
                labelText: "Password",

                suffixIcon: IconButton(
                  onPressed: () {
                    setState(() {
                      isPasswordHidden = !isPasswordHidden;
                    });
                  },

                  icon: Icon(
                    isPasswordHidden
                        ? Icons.visibility
                        : Icons.visibility_off,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 30),

            ElevatedButton(
              onPressed: () async {

                String email = emailController.text.trim();
                String password =
                passwordController.text.trim();

                if (isLogin) {

                  var user = await authService.login(
                    email,
                    password,
                  );

                  if (user != null) {
                    Navigator.pushReplacement(
                      context,
                      PageRouteBuilder(
                        transitionDuration: const Duration(milliseconds: 500),

                        pageBuilder: (_, animation, secondaryAnimation) =>
                        const HomeShell(),

                        transitionsBuilder:
                            (_, animation, secondaryAnimation, child) {

                          return FadeTransition(
                            opacity: animation,
                            child: child,
                          );
                        },
                      ),
                    );
                  }

                } else {

                  var user = await authService.signUp(
                    email,
                    password,
                  );

                  if (user != null) {
                    Navigator.pushReplacement(
                      context,
                      PageRouteBuilder(
                        transitionDuration: const Duration(milliseconds: 500),

                        pageBuilder: (_, animation, secondaryAnimation) =>
                        const HomeShell(),

                        transitionsBuilder:
                            (_, animation, secondaryAnimation, child) {

                          return FadeTransition(
                            opacity: animation,
                            child: child,
                          );
                        },
                      ),
                    );
                  }
                }
              },
              child: Text(
                isLogin ? "Login" : "Signup",
              ),
            ),

            TextButton(
              onPressed: () {
                setState(() {
                  isLogin = !isLogin;
                });
              },
              child: Text(
                isLogin
                    ? "Create Account"
                    : "Already have account?",
              ),
            ),
          ],
        ),
      ),
    );
  }
}