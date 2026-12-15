import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/app_keys.dart';
import 'core/theme.dart';
import 'providers/auth_provider.dart';
import 'providers/blocks_provider.dart';
import 'providers/collections_provider.dart';
import 'providers/discover_provider.dart';
import 'providers/following_feed_provider.dart';
import 'providers/home_provider.dart';
import 'providers/notifications_provider.dart';
import 'providers/search_provider.dart';
import 'providers/shell_controller.dart';
import 'providers/upload_provider.dart';
import 'repositories/activity_repository.dart';
import 'repositories/collection_repository.dart';
import 'repositories/follow_repository.dart';
import 'repositories/moderation_repository.dart';
import 'repositories/notification_repository.dart';
import 'repositories/post_repository.dart';
import 'repositories/user_repository.dart';
import 'screens/auth/auth_gate.dart';
import 'screens/notifications/notification_router.dart';
import 'services/auth_service.dart';
import 'services/cloudinary_service.dart';
import 'services/messaging_service.dart';
import 'services/recommendation_service.dart';
import 'services/share_service.dart';

class GlimpseApp extends StatelessWidget {
  const GlimpseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Repositories & services (stateless)
        Provider(create: (_) => UserRepository()),
        Provider(create: (_) => PostRepository()),
        Provider(create: (_) => ActivityRepository()),
        Provider(create: (_) => NotificationRepository()),
        Provider(create: (_) => ModerationRepository()),
        Provider(create: (c) => FollowRepository(c.read<UserRepository>())),
        Provider(
          create: (c) => CollectionRepository(
            posts: c.read<PostRepository>(),
            users: c.read<UserRepository>(),
            activity: c.read<ActivityRepository>(),
            notifications: c.read<NotificationRepository>(),
          ),
        ),
        Provider(create: (_) => CloudinaryService()),
        Provider(create: (_) => ShareService()),
        Provider(
          create: (c) => RecommendationService(
            posts: c.read<PostRepository>(),
            activity: c.read<ActivityRepository>(),
            collections: c.read<CollectionRepository>(),
          ),
        ),
        // Auth
        ChangeNotifierProvider(
          create: (c) => AuthProvider(
            AuthService(),
            c.read<UserRepository>(),
            MessagingService(c.read<UserRepository>(), onOpen: openNotificationTarget),
            c.read<CollectionRepository>(),
          ),
        ),
        // Account-scoped state: reset automatically whenever the signed-in account changes.
        ChangeNotifierProxyProvider<AuthProvider, CollectionsProvider>(
          lazy: false,
          create: (c) => CollectionsProvider(c.read<CollectionRepository>()),
          update: (c, a, p) => p!..bindUser(a.readyUser),
        ),
        ChangeNotifierProxyProvider<AuthProvider, NotificationsProvider>(
          lazy: false,
          create: (c) => NotificationsProvider(c.read<NotificationRepository>()),
          update: (c, a, p) => p!..bindUser(a.readyUser),
        ),
        ChangeNotifierProxyProvider<AuthProvider, BlocksProvider>(
          lazy: false,
          create: (c) => BlocksProvider(c.read<ModerationRepository>()),
          update: (c, a, p) => p!..bindUser(a.readyUser),
        ),
        ChangeNotifierProvider(create: (_) => ShellController()),
        ChangeNotifierProxyProvider<AuthProvider, FollowingFeedProvider>(
          lazy: false,
          create: (c) => FollowingFeedProvider(c.read<PostRepository>(), c.read<FollowRepository>()),
          update: (c, a, p) => p!..bindUser(a.readyUser),
        ),
        ChangeNotifierProxyProvider<AuthProvider, DiscoverProvider>(
          lazy: false,
          create: (c) => DiscoverProvider(c.read<PostRepository>()),
          update: (c, a, p) => p!..bindUser(a.readyUser),
        ),
        ChangeNotifierProxyProvider<AuthProvider, SearchProvider>(
          lazy: false,
          create: (c) => SearchProvider(c.read<PostRepository>(), c.read<UserRepository>()),
          update: (c, a, p) => p!..bindUser(a.readyUser),
        ),
        ChangeNotifierProxyProvider<AuthProvider, HomeProvider>(
          lazy: false,
          create: (c) => HomeProvider(c.read<PostRepository>(), c.read<CollectionRepository>(), c.read<RecommendationService>()),
          update: (c, a, p) => p!..bindUser(a.readyUser),
        ),
        ChangeNotifierProxyProvider<AuthProvider, UploadProvider>(
          lazy: false,
          create: (c) => UploadProvider(c.read<CloudinaryService>(), c.read<PostRepository>()),
          update: (c, a, p) => p!..bindUser(a.readyUser),
        ),
      ],
      child: Builder(
        builder: (context) => MaterialApp(
          title: 'Glimpse',
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: messengerKey,
          navigatorKey: navigatorKey,
          theme: AppTheme.light(),
          home: const AuthGate(),
        ),
      ),
    );
  }
}
