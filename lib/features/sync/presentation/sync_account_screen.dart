import 'package:material_ui/material_ui.dart';

import '../../library/data/comic_shelf_database.dart';
import '../data/supabase_auth_client.dart';
import '../data/sync_account_link_service.dart';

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
  String? _linkError;
  SyncAccountLinkPreview? _linkPreview;
  SyncAccountLinkChoice? _linkChoice;
  bool _isLoadingLinkPreview = false;
  bool _isSavingLinkChoice = false;

  @override
  void initState() {
    super.initState();
    _config = SupabaseAuthConfig.fromEnvironment();
    if (_config != null) {
      _client = SupabaseAuthClient(
        config: _config,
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
      if (session != null) await _loadAccountLinkPreview();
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
        final session = await _client!.signUp(email: email, password: password);
        if (!mounted) return;
        setState(() {
          _session = session;
          _message = session == null
              ? 'Account created. Follow the email confirmation instructions, then sign in.'
              : 'Account created and signed in.';
        });
        if (session != null) await _loadAccountLinkPreview();
      } else {
        final session = await _client!.signIn(email: email, password: password);
        if (!mounted) return;
        setState(() {
          _session = session;
          _message = 'Signed in. Review the first-sync options below.';
        });
        await _loadAccountLinkPreview();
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

  Future<void> _loadAccountLinkPreview() async {
    final session = _session;
    final client = _client;
    if (session == null || client == null) return;
    setState(() {
      _isLoadingLinkPreview = true;
      _linkError = null;
    });
    ComicShelfDatabase? database;
    try {
      database = await ComicShelfDatabase.open();
      final service = SyncAccountLinkService(
        database: database,
        authClient: client,
      );
      final preview = await service.loadPreview();
      final savedChoice = await service.getSavedChoice(session.userId);
      if (!mounted) return;
      setState(() {
        _linkPreview = preview;
        _linkChoice = savedChoice;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _linkError = 'Could not load the account preview. Check your connection and retry.';
      });
    } finally {
      await database?.close();
      if (mounted) setState(() => _isLoadingLinkPreview = false);
    }
  }

  Future<void> _saveAccountLinkChoice() async {
    final session = _session;
    final choice = _linkChoice;
    if (session == null || choice == null) return;
    setState(() {
      _isSavingLinkChoice = true;
      _linkError = null;
    });
    ComicShelfDatabase? database;
    try {
      database = await ComicShelfDatabase.open();
      await SyncAccountLinkService(
        database: database,
        authClient: _client!,
      ).saveChoice(userId: session.userId, choice: choice);
      if (!mounted) return;
      setState(() {
        _message = 'First-sync preference saved on this device. No data has been uploaded or downloaded.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _linkError = 'Could not save this preference. Please try again.';
      });
    } finally {
      await database?.close();
      if (mounted) setState(() => _isSavingLinkChoice = false);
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
        _error = 'Sign-out could not reach the service. Local credentials were cleared.';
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
          Text('Optional account', style: theme.textTheme.headlineSmall),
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
          if (_session != null) ...[
            const SizedBox(height: 20),
            _AccountLinkPanel(
              preview: _linkPreview,
              choice: _linkChoice,
              isLoading: _isLoadingLinkPreview,
              isSaving: _isSavingLinkChoice,
              error: _linkError,
              onChoiceChanged: (choice) {
                if (choice != null) setState(() => _linkChoice = choice);
              },
              onSave: _saveAccountLinkChoice,
              onRefresh: _loadAccountLinkPreview,
            ),
          ],
          if (_message != null) ...[
            const SizedBox(height: 16),
            Text(_message!, style: TextStyle(color: theme.colorScheme.primary)),
          ],
          if (_error != null) ...[
            const SizedBox(height: 16),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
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
              'Account authentication is available. Review and save a first-sync '
              'preference below. Data transfer remains disabled until the sync '
              'transport and typed event handlers are complete.',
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

class _AccountLinkPanel extends StatelessWidget {
  const _AccountLinkPanel({
    required this.preview,
    required this.choice,
    required this.isLoading,
    required this.isSaving,
    required this.error,
    required this.onChoiceChanged,
    required this.onSave,
    required this.onRefresh,
  });

  final SyncAccountLinkPreview? preview;
  final SyncAccountLinkChoice? choice;
  final bool isLoading;
  final bool isSaving;
  final String? error;
  final ValueChanged<SyncAccountLinkChoice?> onChoiceChanged;
  final VoidCallback onSave;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('First sync', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            const Text(
              'Review what is currently on this device and in the account '
              'before choosing how they should be linked.',
            ),
            const SizedBox(height: 12),
            if (isLoading)
              const Center(child: CircularProgressIndicator())
            else if (preview == null)
              OutlinedButton.icon(
                onPressed: onRefresh,
                icon: const Icon(Icons.refresh),
                label: const Text('Load account preview'),
              )
            else ...[
              Text(
                'This device: ${preview!.localRecordCount} syncable records',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                preview!.localCounts.entries
                    .map(
                      (entry) =>
                          '${_formatCountLabel(entry.key)}: ${entry.value}',
                    )
                    .join(' · '),
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Text(
                'Cloud: ${preview!.cloudEventCount} stored sync events',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'The cloud number is an event count, not a distinct-record '
                'count. The current server stores an append-only event log; '
                'a record-level preview will be available with the projection '
                'and sync transport.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              AbsorbPointer(
                absorbing: isSaving,
                child: RadioGroup<SyncAccountLinkChoice>(
                  groupValue: choice,
                  onChanged: onChoiceChanged,
                  child: Column(
                    children: [
                      for (final option in SyncAccountLinkChoice.values)
                        RadioListTile<SyncAccountLinkChoice>(
                          contentPadding: EdgeInsets.zero,
                          value: option,
                          title: Text(option.label),
                          subtitle: Text(option.description),
                        ),
                    ],
                  ),
                ),
              ),
              if (choice == null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Choose one option before saving. No option is selected by default.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              FilledButton(
                onPressed: isSaving || choice == null ? null : onSave,
                child: isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save first-sync preference'),
              ),
              TextButton.icon(
                onPressed: isLoading ? null : onRefresh,
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh preview'),
              ),
            ],
            if (error != null) ...[
              const SizedBox(height: 8),
              Text(error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 8),
            Text(
              'Saving this choice does not start a transfer. Local records '
              'remain untouched, and you can change the preference later.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  String _formatCountLabel(String key) => switch (key) {
    'librarySeries' => 'Series',
    'libraryIssues' => 'Issues',
    'seriesStates' => 'Series states',
    'issueStates' => 'Issue states',
    'readSessions' => 'Read sessions',
    'bookmarks' => 'Bookmarks',
    'readingLists' => 'Lists',
    'readingListItems' => 'List entries',
    'categories' => 'Categories',
    _ => key,
  };
}
