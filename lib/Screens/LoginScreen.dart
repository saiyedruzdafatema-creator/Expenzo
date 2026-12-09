
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'SignInScreen.dart';
import 'HomeScreen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _tfEmailOrName =
  TextEditingController();
  final TextEditingController _tfPass =
  TextEditingController();

  bool _hidePassword = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _tfEmailOrName.dispose();
    _tfPass.dispose();
    super.dispose();
  }

  void _showCustomSnackBar(
      String message, {
        bool isError = false,
      }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError
                  ? Icons.error_outline_rounded
                  : Icons.check_circle_outline_rounded,
              color: Colors.white,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: isError
            ? const Color(0xFFD32F2F)
            : const Color(0xff718F2F),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        margin: const EdgeInsets.all(16),
        elevation: 6,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // Forgot Password Dialog
  Future<void> _showForgotPasswordDialog(
      BuildContext context) async {
    final TextEditingController emailController =
    TextEditingController(
      text: _tfEmailOrName.text.trim(),
    );

    bool isSending = false;

    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                title: const Text(
                  "Reset Password",
                  style: TextStyle(
                    color: Color(0xff4F6525),
                    fontWeight: FontWeight.bold,
                  ),
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      "Enter your registered email address. "
                          "We'll send you a link to reset your password.",
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: emailController,
                      keyboardType: TextInputType.emailAddress,
                      enabled: !isSending,
                      decoration: const InputDecoration(
                        labelText: "Registered Email",
                        prefixIcon: Icon(Icons.email_outlined),
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: isSending
                        ? null
                        : () => Navigator.pop(dialogContext),
                    child: const Text(
                      "Cancel",
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: isSending
                        ? null
                        : () async {
                      final email =
                      emailController.text.trim();

                      if (email.isEmpty) {
                        _showCustomSnackBar(
                          "Please enter your email",
                          isError: true,
                        );
                        return;
                      }

                      final emailPattern = RegExp(
                        r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                      );

                      if (!emailPattern.hasMatch(email)) {
                        _showCustomSnackBar(
                          "Please enter a valid email address",
                          isError: true,
                        );
                        return;
                      }

                      setDialogState(() {
                        isSending = true;
                      });

                      try {
                        await FirebaseAuth.instance
                            .sendPasswordResetEmail(
                          email: email,
                        );

                        if (!dialogContext.mounted) return;

                        Navigator.pop(dialogContext);

                        _showCustomSnackBar(
                          "If an account exists for this email, "
                              "a password reset email will be sent.",
                        );
                      } on FirebaseAuthException catch (e) {
                        if (!dialogContext.mounted) return;

                        setDialogState(() {
                          isSending = false;
                        });

                        String message;

                        switch (e.code) {
                          case 'invalid-email':
                            message =
                            'Please enter a valid email address.';
                            break;
                          case 'user-not-found':
                            message =
                            'No account found for this email.';
                            break;
                          case 'too-many-requests':
                            message =
                            'Too many attempts. Please try again later.';
                            break;
                          case 'network-request-failed':
                            message =
                            'Check your internet connection.';
                            break;
                          default:
                            message =
                            'Could not send reset email. Please try again.';
                        }

                        _showCustomSnackBar(
                          message,
                          isError: true,
                        );
                      } catch (e) {
                        if (!dialogContext.mounted) return;

                        setDialogState(() {
                          isSending = false;
                        });

                        _showCustomSnackBar(
                          "Something went wrong. Please try again.",
                          isError: true,
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xff718F2F),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: isSending
                        ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                        : const Text("Send Reset Link"),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      emailController.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 25),

                Center(
                  child: Container(
                    width: 85,
                    height: 85,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(25),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x35718F2F),
                          blurRadius: 18,
                          offset: Offset(0, 7),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.account_balance_wallet_rounded,
                      size: 45,
                      color: Color(0xff718F2F),
                    ),
                  ),
                ),

                const SizedBox(height: 22),

                const Center(
                  child: Text(
                    "Welcome Back",
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      color: Color(0xff4F6525),
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                const Center(
                  child: Text(
                    "Manage your money smartly",
                    style: TextStyle(
                      fontSize: 15,
                      color: Colors.grey,
                    ),
                  ),
                ),

                const SizedBox(height: 35),

                const Text(
                  "Email",
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 8),

                TextField(
                  controller: _tfEmailOrName,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    hintText: "Enter your email",
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                ),

                const SizedBox(height: 20),

                const Text(
                  "Password",
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 8),

                TextField(
                  controller: _tfPass,
                  obscureText: _hidePassword,
                  decoration: InputDecoration(
                    hintText: "Enter your password",
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _hidePassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                      onPressed: () {
                        setState(() {
                          _hidePassword = !_hidePassword;
                        });
                      },
                    ),
                  ),
                ),

                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () =>
                        _showForgotPasswordDialog(context),
                    child: const Text(
                      "Forgot Password?",
                      style: TextStyle(
                        color: Color(0xff718F2F),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: ElevatedButton(
                    onPressed: _isLoading
                        ? null
                        : () async {
                      String input =
                      _tfEmailOrName.text.trim();
                      String enteredPassword =
                      _tfPass.text.trim();

                      if (input.isEmpty ||
                          enteredPassword.isEmpty) {
                        _showCustomSnackBar(
                          "Please fill all fields",
                          isError: true,
                        );
                        return;
                      }

                      setState(() {
                        _isLoading = true;
                      });

                      try {
                        await FirebaseAuth.instance
                            .signInWithEmailAndPassword(
                          email: input,
                          password: enteredPassword,
                        );

                        if (!mounted) return;

                        setState(() {
                          _isLoading = false;
                        });

                        _showCustomSnackBar(
                          "Login Successful",
                        );

                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                            const HomeScreen(),
                          ),
                        );
                      } on FirebaseAuthException catch (e) {
                        String errorMessage;

                        switch (e.code) {
                          case 'invalid-credential':
                          case 'wrong-password':
                            errorMessage =
                            'Incorrect email or password. Please try again.';
                            break;

                          case 'user-not-found':
                            errorMessage =
                            'No account found with this email. Please sign up first.';
                            break;

                          case 'invalid-email':
                            errorMessage =
                            'Please enter a valid email address.';
                            break;

                          case 'too-many-requests':
                            errorMessage =
                            'Too many attempts. Please try again later.';
                            break;

                          case 'network-request-failed':
                            errorMessage =
                            'Please check your internet connection.';
                            break;

                          case 'user-disabled':
                            errorMessage =
                            'This account has been disabled.';
                            break;

                          default:
                            errorMessage =
                            'Unable to log in. Please try again.';
                        }

                        if (!mounted) return;

                        setState(() {
                          _isLoading = false;
                        });

                        _showCustomSnackBar(
                          errorMessage,
                          isError: true,
                        );
                      } catch (e) {
                        if (!mounted) return;

                        setState(() {
                          _isLoading = false;
                        });

                        _showCustomSnackBar(
                          'Unable to log in. Please try again.',
                          isError: true,
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xff718F2F),
                      foregroundColor: Colors.white,
                      elevation: 4,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.5,
                      ),
                    )
                        : const Text(
                      "Login",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 25),

                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                          const SignInScreen(),
                        ),
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(
                        color: Color(0xff718F2F),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      "Create New Account",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Color(0xff5F7F27),
                      ),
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
