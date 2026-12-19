import 'package:flutter/material.dart';
import '../../core/branding.dart';
import '../../core/utils/username_rules.dart';
import '../../widgets/glimpse_logo.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/blocks_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/dialogs.dart';
import '../auth/interests_screen.dart';
import '../profile/edit_profile_screen.dart';
import 'blocked_accounts_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _set(BuildContext context, Map<String, Object?> changes) async {
    final err = await context.read<AuthProvider>().updateSettings(changes);
    if (err != null && context.mounted) showSnack(context, err, error: true);
  }

  Future<void> _logout(BuildContext context) async {
    final ok = await confirmDialog(context, title: 'Log out?', message: 'You can log back in at any time.', confirmLabel: 'Log out');
    if (!ok || !context.mounted) return;
    final auth = context.read<AuthProvider>();
    Navigator.of(context).popUntil((r) => r.isFirst);
    await auth.signOut();
  }

  Future<void> _delete(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final googleOnly = auth.usesGoogleOnly;
    final ctrl = TextEditingController();
    final pw = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete account?'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(googleOnly
              ? 'This permanently deletes your profile, posts, collections and followers. You will be asked to confirm with Google.'
              : 'This permanently deletes your profile, posts, collections and followers. Enter your password to confirm.'),
          if (!googleOnly) ...[
            const SizedBox(height: 12),
            TextField(controller: ctrl, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
          ],
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(100, 44), backgroundColor: Theme.of(ctx).colorScheme.error, foregroundColor: Theme.of(ctx).colorScheme.onError),
            onPressed: () => Navigator.pop(ctx, googleOnly ? 'google' : ctrl.text),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (pw == null || (!googleOnly && pw.isEmpty) || !context.mounted) return;
    final nav = Navigator.of(context);
    final err = await auth.deleteAccount(password: googleOnly ? null : pw);
    if (err != null && context.mounted) {
      showSnack(context, err, error: true);
    } else {
      nav.popUntil((r) => r.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final blocks = context.watch<BlocksProvider>();
    final u = auth.profile;
    if (u == null) return const Scaffold(body: LoadingView());
    final t = Theme.of(context);
    final cooldown = usernameChangeRemaining(u.usernameChangedAt);

    // Grouped sections read as one unit each: a heading, then a card of rows.
    Widget section(String title, List<Widget> rows) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
              child: Text(
                title.toUpperCase(),
                style: t.textTheme.labelMedium?.copyWith(
                  color: t.colorScheme.primary,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
            ),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: t.colorScheme.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: t.colorScheme.outlineVariant),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0) const Divider(indent: 56, endIndent: 16),
                  rows[i],
                ],
              ]),
            ),
          ],
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(children: [
        section('Account', [
          ListTile(leading: const Icon(Icons.mail_outline), title: const Text('Email'), subtitle: Text(auth.email ?? '-')),
          ListTile(
            leading: const Icon(Icons.alternate_email),
            title: const Text('Username / IGN'),
            subtitle: Text(cooldown > Duration.zero
                ? '@${u.username} · next change in ${formatUsernameCooldown(cooldown)}'
                : '@${u.username} · can be changed now'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EditProfileScreen())),
          ),
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: const Text('Edit profile'),
            subtitle: const Text('Photo, display name, bio and IGN'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EditProfileScreen())),
          ),
          ListTile(
            leading: const Icon(Icons.interests_outlined),
            title: const Text('Your interests'),
            subtitle: Text(u.interests.isEmpty ? 'None selected' : u.interests.join(', ')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const InterestsScreen(editing: true))),
          ),
          if (!auth.usesGoogleOnly)
            ListTile(
              leading: const Icon(Icons.password_outlined),
              title: const Text('Change password'),
              subtitle: const Text('We will email you a reset link'),
              onTap: () async {
                final err = await auth.resetPassword(auth.email ?? '');
                if (context.mounted) showSnack(context, err ?? 'Password reset email sent', error: err != null);
              },
            ),
        ]),
        section('Privacy', [
          SwitchListTile(
            secondary: const Icon(Icons.lock_outline),
            title: const Text('Private by default'),
            subtitle: const Text('New uploads are visible only to you'),
            value: u.defaultPrivate,
            onChanged: (v) => _set(context, {'defaultPrivate': v}),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.person_search_outlined),
            title: const Text('Appear in people search'),
            subtitle: const Text('Others can find your profile by name or @username'),
            value: u.searchable,
            onChanged: (v) => _set(context, {'searchable': v}),
          ),
          ListTile(
            leading: const Icon(Icons.block),
            title: const Text('Blocked accounts'),
            subtitle: Text(blocks.blocked.isEmpty ? 'None' : '${blocks.blocked.length} blocked'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BlockedAccountsScreen())),
          ),
        ]),
        section('Notifications', [
          SwitchListTile(
            secondary: const Icon(Icons.bookmark_outline),
            title: const Text('When someone saves my image'),
            value: u.notifyOnSave,
            onChanged: (v) => _set(context, {'notifyOnSave': v}),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.person_add_alt_1_outlined),
            title: const Text('When someone follows me'),
            value: u.notifyOnFollow,
            onChanged: (v) => _set(context, {'notifyOnFollow': v}),
          ),
        ]),
        section('About', [
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('About Glimpse'),
            subtitle: const Text('Version 1.0.0'),
            onTap: () => showAboutDialog(
              context: context,
              applicationName: Branding.appName,
              applicationVersion: '1.0.0',
              applicationIcon: const GlimpseLogo(size: 48),
              children: const [Text('Discover, save and share images. Built with Flutter, Firebase and Cloudinary.')],
            ),
          ),
        ]),
        section('Session', [
          ListTile(leading: const Icon(Icons.logout), title: const Text('Log out'), onTap: () => _logout(context)),
          ListTile(
            leading: Icon(Icons.delete_forever_outlined, color: t.colorScheme.error),
            title: Text('Delete account', style: TextStyle(color: t.colorScheme.error, fontWeight: FontWeight.w600)),
            onTap: () => _delete(context),
          ),
        ]),
        const SizedBox(height: 40),
      ]),
    );
  }
}
