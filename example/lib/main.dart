import 'package:flutter/material.dart';
import 'package:gate_captcha_flutter/gate_captcha_flutter.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GateCaptcha Demo',
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: const Color(0xFF3D6BFF)),
      home: const SettingsScreen(),
    );
  }
}

/// Lets you point the demo at your local `dotnet run` instance. On a physical
/// device/emulator, `localhost` means the device itself - use your machine's
/// LAN IP, or `10.0.2.2` for the Android emulator.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _baseUrlController = TextEditingController(text: 'http://localhost:5073');
  final _captchaIdController = TextEditingController();

  @override
  void dispose() {
    _baseUrlController.dispose();
    _captchaIdController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('GateCaptcha Demo')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Run the API locally first (dotnet run --project src/GateCaptcha.Api), '
              'then paste the X-Captcha-Id it prints on startup below.',
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _baseUrlController,
              decoration: const InputDecoration(labelText: 'Base URL', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _captchaIdController,
              decoration: const InputDecoration(labelText: 'X-Captcha-Id', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () {
                if (_captchaIdController.text.trim().isEmpty) return;
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => CaptchaDemoScreen(
                      baseUrl: _baseUrlController.text.trim(),
                      captchaId: _captchaIdController.text.trim(),
                    ),
                  ),
                );
              },
              child: const Text('Slide puzzle'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () {
                if (_captchaIdController.text.trim().isEmpty) return;
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => OneTapDemoScreen(
                      baseUrl: _baseUrlController.text.trim(),
                      captchaId: _captchaIdController.text.trim(),
                    ),
                  ),
                );
              },
              child: const Text('One tap'),
            ),
          ],
        ),
      ),
    );
  }
}

class CaptchaDemoScreen extends StatelessWidget {
  final String baseUrl;
  final String captchaId;

  const CaptchaDemoScreen({super.key, required this.baseUrl, required this.captchaId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Verify you are human')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: GateCaptchaWidget(
            captchaId: captchaId,
            baseUrl: baseUrl,
            onVerified: (token) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Verified! token: ${token.substring(0, 12)}...')),
              );
              Navigator.of(context).pop();
            },
            onFailed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Verification failed - new puzzle loaded.')),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// A sign-up style form with the one-tap checkbox. Set the key to "One tap"
/// in the console; most taps pass at once, risky ones get the puzzle.
class OneTapDemoScreen extends StatefulWidget {
  final String baseUrl;
  final String captchaId;

  const OneTapDemoScreen({super.key, required this.baseUrl, required this.captchaId});

  @override
  State<OneTapDemoScreen> createState() => _OneTapDemoScreenState();
}

class _OneTapDemoScreenState extends State<OneTapDemoScreen> {
  String? _token;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create account')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const TextField(decoration: InputDecoration(labelText: 'Email', border: OutlineInputBorder())),
          const SizedBox(height: 16),
          GateCaptchaCheckbox(
            captchaId: widget.captchaId,
            baseUrl: widget.baseUrl,
            onVerified: (token) => setState(() => _token = token),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _token == null
                ? null
                : () => ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Send this to your server: ${_token!.substring(0, 12)}...')),
                    ),
            child: const Text('Sign up'),
          ),
        ],
      ),
    );
  }
}
