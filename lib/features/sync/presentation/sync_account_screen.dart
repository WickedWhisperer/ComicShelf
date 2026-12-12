import 'package:material_ui/material_ui.dart';

import '../data/supabase_auth_client.dart';

class SyncAccountScreen extends StatefulWidget {
  const SyncAccountScreen({super.key});

  @override
  State<SyncAccountScreen> createState() => _SyncAccountScreenState();
}

class _SyncAccountScreenState extends State<SyncAccountScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  late final SupabaseAuthConfig? _config;
  SupabaseAuthClient? _client;
  SupabaseAuthSession? _session;
  bool _isSignUp = false;
  bool _isBusy = false;
  bool _isRestoring = true;
  String? _message;
  String? _error;

  @override
  void initState() {
    super.initState();
    _config = SupabaseAuthConfig.fromEnvironment();
    if (_config != null) {
      _client = SupabaseAuthClient(
        config: _config!,
        tokenStore: AndroidSyncRefreshTokenStore(),
      );
      _restoreSession();
    } else {
      _isRestoring = false;
    }
  }

  Future<void> _restoreSession() async {
    try {
      final session = await _client!.restoreSession();
      if (!mounted) return;
      setState(() {
        _session = session;
        _isRestoring = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isRestoring = false;
        _error = 'Could not check the saved account. Check your connection.';
      });
    }
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.length < 8) {
      setState(() {
        _error = 'Enter an email and a password with at least 8 characters.';
        _message = null;
      });
      return;
    }

    setState(() {
      _isBusy = true;
      _error = null;
      _message = null;
    });

    try {
      if (_isSignUp) {
        final session = await _client!.signUp(
          email: email,
          password: password,
        );
        if (!mounted) return;
        setState(() {
          _session = session;
          _message = session == null
              ? 'Account created. Follow the email confirmation instructions, then sign in.'
              : 'Account created and signed in.';
        });
      } else {
        final session = await _client!.signIn(
          email: email,
          password: password,
        );
        if (!mounted) return;
        setState(() {
          _session = session;
          _message = 'Signed in. Cloud sync is not enabled yet.';
        });
      }
    } on SupabaseAuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = switch (error.code) {
          'invalid_credentials' => 'Email or password is incorrect.',
          'email_not_confirmed' => 'Confirm your email before signing in.',
          'user_already_exists' => 'An account already exists for this email.',
          _ => 'Authentication failed. Check your details and try again.',
        };
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not reach the account service. Try again later.';
      });
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _signOut() async {
    setState(() {
      _isBusy = true;
      _error = null;
      _message = null;
    });
    try {
      await _client!.signOut();
      if (!mounted) return;
      setState(() {
        _session = null;
        _message = 'Signed out. Your local library remains on this device.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error =
            'Sign-out could not reach the service. Local credentials were cleared.';
        _session = null;
      });
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _client?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Account & sync')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Optional account',
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          const Text(
            'An account is optional. Your library and reading progress stay '
            'available locally, even when you are signed out or offline.',
          ),
          const SizedBox(height: 20),
          if (_config == null)
            const _ConfigurationNotice()
          else if (_isRestoring)
            const Center(child: CircularProgressIndicator())
          else if (_session != null)
            _SignedInPanel(
              session: _session!,
              isBusy: _isBusy,
              onSignOut: _signOut,
            )
          else
            _SignInForm(
              emailController: _emailController,
              passwordController: _passwordController,
              isSignUp: _isSignUp,
              isBusy: _isBusy,
              onSubmit: _submit,
              onModeChanged: (value) => setState(() {
                _isSignUp = value;
                _message = null;
                _error = null;
              }),
            ),
          if (_message != null) ...[
            const SizedBox(height: 16),
            Text(
              _message!,
              style: TextStyle(color: theme.colorScheme.primary),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 16),
            Text(
              _error!,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ],
        ],
      ),
    );
  }
}

class _ConfigurationNotice extends StatelessWidget {
  const _ConfigurationNotice();

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Account service is not configured'),
            SizedBox(height: 8),
            Text(
              'Build with SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY using '
              '--dart-define. No backend URL or key is bundled in the app.',
            ),
            SizedBox(height: 8),
            Text(
              'Example: flutter run '
              '--dart-define=SUPABASE_URL=https://your-project.supabase.co '
              '--dart-define=SUPABASE_PUBLISHABLE_KEY=your-publishable-key',
            ),
          ],
        ),
      ),
    );
  }
}

class _SignInForm extends StatelessWidget {
  const _SignInForm({
    required this.emailController,
    required this.passwordController,
    required this.isSignUp,
    required this.isBusy,
    required this.onSubmit,
    required this.onModeChanged,
  });

  final TextEditingController emailController;
  final TextEditingController passwordController;
  final bool isSignUp;
  final bool isBusy;
  final VoidCallback onSubmit;
  final ValueChanged<bool> onModeChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: emailController,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          decoration: const InputDecoration(
            labelText: 'Email',
            prefixIcon: Icon(Icons.email_outlined),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: passwordController,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Password',
            prefixIcon: Icon(Icons.lock_outline),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: isBusy ? null : onSubmit,
          child: isBusy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(isSignUp ? 'Create account' : 'Sign in'),
        ),
        TextButton(
          onPressed: isBusy ? null : () => onModeChanged(!isSignUp),
          child: Text(
            isSignUp
                ? 'Already have an account? Sign in'
                : 'New to ComicShelf? Create an account',
          ),
        ),
      ],
    );
  }
}

class _SignedInPanel extends StatelessWidget {
  const _SignedInPanel({
    required this.session,
    required this.isBusy,
    required this.onSignOut,
  });

  final SupabaseAuthSession session;
  final bool isBusy;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.account_circle_outlined),
                SizedBox(width: 8),
                Text('Signed in'),
              ],
            ),
            const SizedBox(height: 8),
            Text(session.email ?? session.userId),
            const SizedBox(height: 12),
            const Text(
              'Account authentication is available. Device sync and cloud '
              'backup are not active until their transport and initial '
              'account-link flow are implemented.',
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: isBusy ? null : onSignOut,
              child: const Text('Sign out'),
            ),
          ],
        ),
      ),
    );
  }
}
