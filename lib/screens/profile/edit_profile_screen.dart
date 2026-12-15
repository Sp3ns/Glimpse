import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../core/config/app_config.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../../core/utils/image_validation.dart';
import '../../core/utils/username_rules.dart';
import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';
import '../../services/cloudinary_service.dart';
import '../../widgets/common.dart';
import '../../widgets/username_field.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});
  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _bio;
  late final TextEditingController _username;
  UsernameStatus _usernameStatus = UsernameStatus.idle;
  String? _newPhotoUrl;
  String? _newPhotoPublicId;
  bool _uploading = false, _saving = false;
  double _progress = 0;

  @override
  void initState() {
    super.initState();
    final me = context.read<AuthProvider>().profile!;
    _name = TextEditingController(text: me.displayName);
    _bio = TextEditingController(text: me.bio);
    _username = TextEditingController(text: me.username);
  }

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
    _username.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 85);
      if (x == null) return;
      final bytes = await x.readAsBytes();
      final err = ImageValidation.validate(
        name: x.name,
        mimeType: x.mimeType,
        sizeBytes: bytes.lengthInBytes,
        maxBytes: AppConfig.maxUploadBytes,
        allowHeic: !kIsWeb,
      );
      if (err != null) {
        if (mounted) showSnack(context, err, error: true);
        return;
      }
      setState(() {
        _uploading = true;
        _progress = 0;
      });
      final res = await context.read<CloudinaryService>().uploadBytes(bytes,
          filename: x.name.isEmpty ? 'avatar.jpg' : x.name,
          uid: context.read<AuthProvider>().profile!.uid,
          kind: UploadKind.avatar,
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          });
      if (!mounted) return;
      setState(() {
        _newPhotoUrl = res.url;
        _newPhotoPublicId = res.publicId;
      });
    } on UploadException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } catch (_) {
      if (mounted) showSnack(context, 'Could not update the photo.', error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    if (_saving || _uploading) return;
    if (!_form.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final me = auth.profile!;
    final nextUsername = normalizeUsernameInput(_username.text);
    final usernameChanged = nextUsername.toLowerCase() != me.username.toLowerCase();

    if (usernameChanged && _usernameStatus == UsernameStatus.taken) {
      showSnack(context, 'That username is already taken. Choose another.', error: true);
      return;
    }
    if (usernameChanged && !canChangeUsername(me.usernameChangedAt)) {
      showSnack(context, 'You can change your username again in '
          '${formatUsernameCooldown(usernameChangeRemaining(me.usernameChangedAt))}.', error: true);
      return;
    }

    setState(() => _saving = true);

    if (usernameChanged) {
      final err = await auth.changeUsername(nextUsername);
      if (err != null) {
        if (!mounted) return;
        setState(() => _saving = false);
        showSnack(context, err, error: true);
        return;
      }
    }

    final err = await auth.updateProfile(
      displayName: _name.text,
      bio: _bio.text,
      photoUrl: _newPhotoUrl,
      photoPublicId: _newPhotoPublicId,
    );
    if (!mounted) return;
    if (err != null) {
      setState(() => _saving = false);
      showSnack(
        context,
        usernameChanged ? 'Your IGN changed, but the other profile changes could not be saved. Try again.' : err,
        error: true,
      );
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    messenger.showSnackBar(SnackBar(content: Text(usernameChanged ? 'Profile and IGN updated' : 'Profile updated')));
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<AuthProvider>().profile!;
    final busy = _saving || _uploading;
    final t = Theme.of(context);
    final cooldown = usernameChangeRemaining(me.usernameChangedAt);
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile', style: TextStyle(fontWeight: FontWeight.w800))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Form(
              key: _form,
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
                _Section(
                  title: 'Profile photo',
                  child: Column(children: [
                    Stack(alignment: Alignment.center, children: [
                      UserAvatar(url: _newPhotoUrl ?? me.photoUrl, name: me.displayName, radius: 52),
                      if (_uploading) CircularProgressIndicator(value: _progress == 0 ? null : _progress),
                    ]),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: busy ? null : _pickPhoto,
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: const Text('Change photo'),
                    ),
                  ]),
                ),
                const SizedBox(height: 16),
                _Section(
                  title: 'About you',
                  child: Column(children: [
                    TextFormField(
                      controller: _name,
                      enabled: !busy,
                      decoration: const InputDecoration(labelText: 'Display name', prefixIcon: Icon(Icons.badge_outlined)),
                      validator: Validators.displayName,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _bio,
                      enabled: !busy,
                      maxLength: 160,
                      maxLines: 3,
                      decoration: const InputDecoration(labelText: 'Bio', alignLabelWithHint: true),
                      validator: Validators.bio,
                    ),
                  ]),
                ),
                const SizedBox(height: 16),
                _Section(
                  title: 'Username (IGN)',
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    UsernameField(
                      controller: _username,
                      enabled: !busy,
                      currentUsername: me.username,
                      cooldownUntil: me.nextUsernameChangeAt,
                      isAvailable: context.read<AuthProvider>().isUsernameAvailable,
                      onStatusChanged: (s) {
                        if (mounted) setState(() => _usernameStatus = s);
                      },
                      onSubmitted: _save,
                    ),
                    const SizedBox(height: 6),
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(Icons.info_outline, size: 16, color: t.colorScheme.onSurfaceVariant),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          cooldown > Duration.zero
                              ? 'You changed your IGN recently. It can be changed again in ${formatUsernameCooldown(cooldown)}.'
                              : 'You can change your IGN once every 14 days. It must be unique.',
                          style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                        ),
                      ),
                    ]),
                  ]),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: busy ? null : _save,
                  child: _saving
                      ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                      : const Text('Save changes'),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: t.colorScheme.outlineVariant),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 14),
        child,
      ]),
    );
  }
}
