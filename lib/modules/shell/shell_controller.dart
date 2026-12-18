import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';

import '../../data/models/project_model.dart';
import '../../data/models/schedule_config_model.dart';
import '../../data/models/tracking_item_model.dart';
import '../../data/services/auth_service.dart';
import '../../data/services/firestore_service.dart';
import '../../data/services/notification_service.dart';
import '../../routes/app_routes.dart';

/// Root controller for the 4-tab App Shell, managing user session streams,
/// initial Firestore seeding, and notification deep-link routing.
class ShellController extends GetxController {
  ShellController({
    AuthService? authService,
    FirestoreService? firestoreService,
    NotificationService? notificationService,
  }) : _authService = authService ?? Get.find<AuthService>(),
       _firestoreService = firestoreService ?? Get.find<FirestoreService>(),
       _notificationService =
           notificationService ?? Get.find<NotificationService>();

  final AuthService _authService;
  final FirestoreService _firestoreService;
  final NotificationService _notificationService;

  final RxInt currentIndex = 0.obs;
  final Rxn<User> currentUser = Rxn<User>();
  final RxList<ProjectModel> projects = <ProjectModel>[].obs;
  final RxList<TrackingItemModel> trackingItems = <TrackingItemModel>[].obs;
  final Rx<ScheduleConfigModel> scheduleConfig =
      const ScheduleConfigModel().obs;
  final RxBool isSeeding = false.obs;

  StreamSubscription<User?>? _authSub;
  StreamSubscription<List<ProjectModel>>? _projectsSub;
  StreamSubscription<List<TrackingItemModel>>? _itemsSub;
  StreamSubscription<ScheduleConfigModel>? _configSub;
  StreamSubscription<String>? _tokenRefreshSub;
  String? _initializedUid;

  @override
  void onInit() {
    super.onInit();
    final pendingRoute = _notificationService.consumePendingRoute();
    if (pendingRoute != null && pendingRoute.isNotEmpty) {
      handleNotificationRoute(pendingRoute);
    }

    final initialUser = _authService.currentUser;
    currentUser.value = initialUser;
    if (initialUser != null) {
      _onAuthenticated(initialUser);
    }

    _authSub = _authService.authStateChanges.listen((User? user) {
      currentUser.value = user;
      if (user == null) {
        _clearUserSession();
        if (Get.currentRoute != AppRoutes.login) {
          Get.offAllNamed<dynamic>(AppRoutes.login);
        }
      } else if (user.uid != _initializedUid) {
        _onAuthenticated(user);
      }
    });
  }

  /// Switches the active shell tab if [index] is within `0..3`.
  void changeTab(int index) {
    if (index < 0 || index > 3) {
      return;
    }
    currentIndex.value = index;
  }

  /// Maps notification route payloads (`'/daily'`, `'/weekly'`) to shell tabs.
  void handleNotificationRoute(String route) {
    switch (route) {
      case '/daily':
        changeTab(0);
      case '/weekly':
        changeTab(2);
    }
  }

  /// Signs out the current user.
  Future<void> signOut() => _authService.signOut();

  Future<void> _onAuthenticated(User user) async {
    _initializedUid = user.uid;
    await _cancelDataSubscriptions();

    isSeeding.value = true;
    try {
      await _firestoreService.ensureUserProfile(user);
      await _firestoreService.seedDefaultDataIfEmpty(user.uid);
    } catch (_) {
      // Allow live stream subscriptions to proceed even if offline seeding fails.
    } finally {
      isSeeding.value = false;
    }

    if (_initializedUid != user.uid) {
      return;
    }

    _projectsSub = _firestoreService
        .watchProjects(user.uid)
        .listen(projects.assignAll);
    _itemsSub = _firestoreService
        .watchTrackingItems(user.uid)
        .listen(trackingItems.assignAll);
    _configSub = _firestoreService
        .watchScheduleConfig(user.uid)
        .listen((ScheduleConfigModel config) {
          scheduleConfig.value = config;
        });

    await _registerNotificationsAndToken(user.uid);
  }

  Future<void> _registerNotificationsAndToken(String uid) async {
    try {
      await _notificationService.requestPermissions();
      if (_initializedUid != uid) {
        return;
      }
      final token = await _notificationService.getFcmToken();
      if (_initializedUid != uid) {
        return;
      }
      if (token != null && token.isNotEmpty) {
        await _firestoreService.saveFcmToken(uid, token);
      }
      if (_initializedUid != uid) {
        return;
      }
      _tokenRefreshSub = _notificationService.onTokenRefresh.listen((
        String newToken,
      ) {
        if (newToken.isNotEmpty) {
          _firestoreService.saveFcmToken(uid, newToken);
        }
      });
    } catch (_) {
      // Notification permissions or FCM registration may be unsupported on test/desktop.
    }
  }

  Future<void> _clearUserSession() async {
    _initializedUid = null;
    await _cancelDataSubscriptions();
    projects.clear();
    trackingItems.clear();
    scheduleConfig.value = const ScheduleConfigModel();
  }

  Future<void> _cancelDataSubscriptions() async {
    await _projectsSub?.cancel();
    await _itemsSub?.cancel();
    await _configSub?.cancel();
    await _tokenRefreshSub?.cancel();
    _projectsSub = null;
    _itemsSub = null;
    _configSub = null;
    _tokenRefreshSub = null;
  }

  @override
  void onClose() {
    _authSub?.cancel();
    _projectsSub?.cancel();
    _itemsSub?.cancel();
    _configSub?.cancel();
    _tokenRefreshSub?.cancel();
    super.onClose();
  }
}
