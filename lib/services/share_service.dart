import 'package:share_plus/share_plus.dart';
import '../models/post.dart';

class ShareService {
  Future<void> sharePost(Post p) async {
    await Share.share('${p.title} by @${p.ownerUsername} on Glimpse\n${p.imageUrl}', subject: p.title);
  }

  /// Only public posts are included in the shared text.
  Future<void> shareCollection(String name, List<Post> posts) async {
    final pub = posts.where((p) => p.isPublic).toList();
    final lines = pub.take(10).map((p) => '• ${p.title}: ${p.imageUrl}').join('\n');
    await Share.share('Check out my "$name" collection on Glimpse (${pub.length} images)\n\n$lines', subject: name);
  }
}
