import 'dart:typed_data';
import 'package:dio/dio.dart';
import '../core/config/app_config.dart';

class CloudinaryUpload {
  const CloudinaryUpload({required this.url, required this.publicId, required this.width, required this.height});
  final String url, publicId;
  final int width, height;
}

class UploadCancelled implements Exception {}

class UploadException implements Exception {
  UploadException(this.message);
  final String message;
  @override
  String toString() => message;
}

enum UploadKind { post, avatar }

/// Unsigned upload: only the public cloud name + upload preset are used. No API secret in the app.
/// Each user's images go into `glimpse/<posts|avatars>/<uid>`.
class CloudinaryService {
  CloudinaryService()
      : _dio = Dio(BaseOptions(
          connectTimeout: const Duration(seconds: 20),
          sendTimeout: const Duration(minutes: 3),
          receiveTimeout: const Duration(seconds: 60),
        ));
  final Dio _dio;

  /// Uploads raw bytes (works on Web and Android; no file path is needed).
  /// [uid] is the signed-in user, used to build the per-user folder.
  Future<CloudinaryUpload> uploadBytes(
    Uint8List bytes, {
    required String filename,
    required String uid,
    UploadKind kind = UploadKind.post,
    void Function(double progress)? onProgress,
    CancelToken? cancelToken,
  }) async {
    try {
      final base = kind == UploadKind.post ? AppConfig.postsFolder : AppConfig.avatarsFolder;
      final form = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: filename),
        'upload_preset': AppConfig.uploadPreset,
        'folder': '$base/$uid',
      });
      final res = await _dio.post(
        'https://api.cloudinary.com/v1_1/${AppConfig.cloudName}/image/upload',
        data: form,
        cancelToken: cancelToken,
        onSendProgress: (sent, total) {
          if (total > 0) onProgress?.call(sent / total);
        },
      );
      final d = res.data as Map<String, dynamic>;
      return CloudinaryUpload(
        url: d['secure_url'] as String,
        publicId: d['public_id'] as String,
        width: (d['width'] as num?)?.toInt() ?? 1000,
        height: (d['height'] as num?)?.toInt() ?? 1000,
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) throw UploadCancelled();
      final apiMsg = (e.response?.data is Map) ? (e.response!.data['error']?['message'] as String?) : null;
      if (apiMsg != null) throw UploadException('Upload rejected: $apiMsg');
      if (e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.sendTimeout) {
        throw UploadException('Network problem while uploading. Check your connection and try again.');
      }
      throw UploadException('Upload failed. Please try again.');
    }
  }
}
