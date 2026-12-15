import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../core/config/app_config.dart';
import '../core/utils/image_validation.dart';
import '../models/picked_image.dart';
import '../models/post.dart';
import '../repositories/post_repository.dart';
import '../services/cloudinary_service.dart';
import 'user_scoped_notifier.dart';

enum UploadStatus { idle, uploading, saving }

class UploadProvider extends UserScopedNotifier {
  UploadProvider(this._cloud, this._posts);
  final CloudinaryService _cloud;
  final PostRepository _posts;
  final _picker = ImagePicker();

  PickedImage? image;
  String? imageError, publishError;
  bool cancelled = false;
  double progress = 0;
  UploadStatus status = UploadStatus.idle;
  CancelToken? _cancel;
  CloudinaryUpload? _uploaded; // kept so a retry after a Firestore failure doesn't re-upload

  bool get busy => status != UploadStatus.idle;

  @override
  void onUserChanged(String? uid) => clear();

  Future<void> pick(ImageSource source) async {
    imageError = null;
    try {
      final x = await _picker.pickImage(source: source, maxWidth: 2400, imageQuality: 90);
      if (x == null) return;
      final bytes = await x.readAsBytes();
      final mime = x.mimeType;
      final err = ImageValidation.validate(
        name: x.name,
        mimeType: mime,
        sizeBytes: bytes.lengthInBytes,
        maxBytes: AppConfig.maxUploadBytes,
        allowHeic: !kIsWeb,
      );
      if (err != null) {
        imageError = err;
      } else {
        image = PickedImage(bytes: bytes, name: x.name.isEmpty ? 'photo.jpg' : x.name, mimeType: mime);
        _uploaded = null;
      }
    } on PlatformException {
      imageError = 'Could not access the photo library or camera. Check app permissions in Settings.';
    } catch (_) {
      imageError = 'Could not load that image.';
    }
    notifyListeners();
  }

  void clear() {
    image = null;
    imageError = null;
    publishError = null;
    cancelled = false;
    progress = 0;
    status = UploadStatus.idle;
    _uploaded = null;
    notifyListeners();
  }

  void cancel() => _cancel?.cancel();

  Future<Post?> publish({
    required String title,
    required String description,
    required String category,
    required bool isPublic,
  }) async {
    if (busy) return null; // never publish twice from a double tap
    final owner = user;
    if (owner == null || image == null) return null;
    publishError = null;
    cancelled = false;
    progress = 0;
    status = UploadStatus.uploading;
    notifyListeners();
    try {
      if (_uploaded == null) {
        _cancel = CancelToken();
        _uploaded = await _cloud.uploadBytes(image!.bytes, filename: image!.name, uid: owner.uid, cancelToken: _cancel, onProgress: (p) {
          progress = p;
          notifyListeners();
        });
      }
      status = UploadStatus.saving;
      notifyListeners();
      final post = await _posts.create(
        owner: owner, title: title, description: description,
        category: category, image: _uploaded!, isPublic: isPublic,
      );
      image = null;
      _uploaded = null;
      return post;
    } on UploadCancelled {
      cancelled = true;
    } on UploadException catch (e) {
      publishError = e.message;
    } on FirebaseException catch (e) {
      debugPrint('Publish failed: ${e.code} ${e.message}');
      publishError = e.code == 'permission-denied'
          ? 'Image uploaded, but Firestore refused the post (permission denied). Deploy the latest firestore.rules, then tap Publish again.'
          : 'Image uploaded, but publishing failed (${e.code}). Tap Publish to try again.';
    } catch (e) {
      debugPrint('Publish failed: $e');
      publishError = 'Image uploaded, but publishing failed. Tap Publish to try again.';
    } finally {
      status = UploadStatus.idle;
      notifyListeners();
    }
    return null;
  }
}
