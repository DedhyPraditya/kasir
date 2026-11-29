import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'offline_store.dart';
import 'pos_page.dart';
import 'brand_colors.dart';

const String backendUrl = 'https://kasir.madignet.site/api';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final FocusNode _passwordFocusNode = FocusNode();

  bool _loading = false;
  bool _obscurePassword = true;
  String? _usernameError;
  String? _passwordError;
  String? _errorMessage;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _passwordFocusNode.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final username = _usernameController.text.trim();
    final password = _passwordController.text.trim();

    final usernameErr = username.isEmpty ? 'Username wajib diisi.' : null;
    final passwordErr = password.isEmpty ? 'Password wajib diisi.' : null;

    if (usernameErr != null || passwordErr != null) {
      setState(() {
        _usernameError = usernameErr;
        _passwordError = passwordErr;
        _errorMessage = null;
      });
      return;
    }

    setState(() {
      _loading = true;
      _usernameError = null;
      _passwordError = null;
      _errorMessage = null;
    });

    try {
      final response = await http
          .post(
            Uri.parse('$backendUrl/login'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'username': username,
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 12));

      Map<String, dynamic>? body;
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          body = decoded;
        }
      } catch (_) {}

      if (response.statusCode == 200 &&
          body != null &&
          body['success'] == true &&
          body['token'] != null) {
        final apiToken = body['token'] as String;
        final kasirName =
            (body['user']?['name'] ?? body['name'] ?? 'Kasir') as String;

        await OfflineStore.saveSession(apiToken, kasirName);

        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => PosHomePage(
              apiToken: apiToken,
              kasirName: kasirName,
            ),
          ),
        );
        return;
      }

      final serverMsg = body?['message']?.toString().trim();
      setState(() {
        _errorMessage = (serverMsg != null && serverMsg.isNotEmpty)
            ? serverMsg
            : (response.statusCode >= 500
                ? 'Server sedang bermasalah. Silakan coba beberapa saat lagi.'
                : 'Username atau password salah.');
      });
    } on SocketException {
      setState(() {
        _errorMessage =
            'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.';
      });
    } on http.ClientException {
      setState(() {
        _errorMessage =
            'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.';
      });
    } on TimeoutException {
      setState(() {
        _errorMessage =
            'Koneksi ke server terlalu lama. Silakan coba lagi.';
      });
    } on FormatException {
      setState(() {
        _errorMessage =
            'Respons server tidak valid. Silakan coba beberapa saat lagi.';
      });
    } catch (_) {
      setState(() {
        _errorMessage = 'Gagal masuk ke aplikasi. Silakan coba lagi.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const themeColor = kBrandBlue;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              themeColor.withValues(alpha: 0.08),
              Colors.white,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding:
                  const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset(
                    'assets/images/logo-apps.png',
                    height: 140,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(height: 28),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Card(
                      color: Colors.white,
                      elevation: 4,
                      shadowColor: themeColor.withValues(alpha: 0.15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: AutofillGroup(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextField(
                                controller: _usernameController,
                                enabled: !_loading,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.username],
                                onSubmitted: (_) =>
                                    _passwordFocusNode.requestFocus(),
                                onChanged: (_) {
                                  if (_usernameError != null ||
                                      _errorMessage != null) {
                                    setState(() {
                                      _usernameError = null;
                                      _errorMessage = null;
                                    });
                                  }
                                },
                                decoration: InputDecoration(
                                  labelText: 'Username',
                                  errorText: _usernameError,
                                  prefixIcon: const Icon(
                                    Icons.person_outline,
                                    color: themeColor,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide:
                                        BorderSide(color: Colors.grey.shade300),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(
                                      color: themeColor,
                                      width: 2,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              TextField(
                                controller: _passwordController,
                                focusNode: _passwordFocusNode,
                                enabled: !_loading,
                                obscureText: _obscurePassword,
                                textInputAction: TextInputAction.done,
                                autofillHints: const [AutofillHints.password],
                                onSubmitted: (_) {
                                  if (!_loading) _login();
                                },
                                onChanged: (_) {
                                  if (_passwordError != null ||
                                      _errorMessage != null) {
                                    setState(() {
                                      _passwordError = null;
                                      _errorMessage = null;
                                    });
                                  }
                                },
                                decoration: InputDecoration(
                                  labelText: 'Password',
                                  errorText: _passwordError,
                                  prefixIcon: const Icon(
                                    Icons.lock_outline,
                                    color: themeColor,
                                  ),
                                  suffixIcon: IconButton(
                                    icon: Icon(
                                      _obscurePassword
                                          ? Icons.visibility_off_outlined
                                          : Icons.visibility_outlined,
                                      color: Colors.grey.shade600,
                                    ),
                                    tooltip: _obscurePassword
                                        ? 'Tampilkan password'
                                        : 'Sembunyikan password',
                                    onPressed: () {
                                      setState(() {
                                        _obscurePassword = !_obscurePassword;
                                      });
                                    },
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide:
                                        BorderSide(color: Colors.grey.shade300),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(
                                      color: themeColor,
                                      width: 2,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 20),
                              if (_errorMessage != null) ...[
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.red.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                    border:
                                        Border.all(color: Colors.red.shade200),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.error_outline,
                                        color: Colors.red,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          _errorMessage!,
                                          style: const TextStyle(
                                            color: Colors.red,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 20),
                              ],
                              SizedBox(
                                width: double.infinity,
                                height: 52,
                                child: ElevatedButton(
                                  onPressed: _loading ? null : _login,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: themeColor,
                                    foregroundColor: Colors.white,
                                    elevation: 1,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: _loading
                                      ? const SizedBox(
                                          height: 24,
                                          width: 24,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.5,
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                              Colors.white,
                                            ),
                                          ),
                                        )
                                      : const Text(
                                          'MASUK',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: 1.2,
                                          ),
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
