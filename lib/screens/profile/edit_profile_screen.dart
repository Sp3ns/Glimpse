import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../core/config/app_config.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../../core/utils/image_validation.dart';
import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';
import '../../services/cloudinary_service.dart';
import '../../widgets/common.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});
  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: context.read<AuthProvider>().profile!.displayName);
  late final _bio = TextEditingController(text: context.read<AuthProvider>().profile!.bio);
  String? _newPhotoUrl;
  String? _newPhotoPublicId;
  bool _uploading = false, _saving = false;
  double _progress = 0;

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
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
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final err = await context.read<AuthProvider>().updateProfile(
          displayName: _name.text,
          bio: _bio.text,
          photoUrl: _newPhotoUrl,
          photoPublicId: _newPhotoPublicId,
        );
    if (!mounted) return;
    if (err != null) {
      setState(() => _saving = false);
      showSnack(context, err, error: true);
    } else {
      Navigator.pop(context);
      showSnack(context, 'Profile updated');
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<AuthProvider>().profile!;
    final busy = _saving || _uploading;
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Center(
              child: Stack(alignment: Alignment.center, children: [
                UserAvatar(url: _newPhotoUrl ?? me.photoUrl, name: me.displayName, radius: 52),
                if (_uploading) CircularProgressIndicator(value: _progress == 0 ? null : _progress),
              ]),
            ),
            const SizedBox(height: 8),
            Center(child: TextButton.icon(onPressed: busy ? null : _pickPhoto, icon: const Icon(Icons.photo_camera_outlined), label: const Text('Change photo'))),
            const SizedBox(height: 8),
            TextFormField(
              initialValue: '@${me.username}',
              enabled: false,
              decoration: const InputDecoration(labelText: 'Username / IGN', helperText: 'Usernames are permanent and unique'),
            ),
            const SizedBox(height: 14),
            TextFormField(controller: _name, enabled: !busy, decoration: const InputDecoration(labelText: 'Display name'), validator: Validators.displayName),
            const SizedBox(height: 14),
            TextFormField(controller: _bio, enabled: !busy, maxLength: 160, maxLines: 3, decoration: const InputDecoration(labelText: 'Bio', alignLabelWithHint: true), validator: Validators.bio),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: busy ? null : _save,
              child: _saving ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5)) : const Text('Save'),
            ),
          ]),
        ),
      ),
    );
  }
}
