import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthChangeEvent, AuthState;

import '../../features/guide/guide_screen.dart';
import '../../features/guide/guide_pages.dart';
import '../../features/admin/presentation/admin_screen.dart';
import '../../features/ai_scan/data/datasources/scan_result_local_datasource.dart';
import '../../features/ai_scan/presentation/screens/photo_scan_bottom_sheet.dart';
import '../../features/ai_scan/presentation/screens/scan_result_overlay_screen.dart';
import '../../features/auth/presentation/screens/auth_screen.dart';
import '../../features/auth/presentation/screens/reset_password_screen.dart';
import '../../features/chat/presentation/operational_chat_overlay.dart';
import '../../features/class_battle/class_battle_screen.dart';
import '../../features/daily_hunt/daily_hunt_screen.dart';
import '../../features/duo_pet/duo_pet_screen.dart';
import '../../features/flashcards/flashcards_screen.dart';
import '../../features/friends/presentation/screens/friends_leaderboard_screen.dart';
import '../../features/groups/presentation/groups_screen.dart';
import '../../features/home/presentation/providers/home_provider.dart';
import '../../features/home/presentation/screens/home_screen.dart';
import '../../features/library/presentation/screens/object_box_editor_screen.dart';
import '../../features/library/presentation/screens/storage_album_screen.dart';
import '../../features/my_words/my_words_screen.dart';
import '../../features/my_words/word_game_screen.dart';
import '../../features/solo_arena/domain/arena_models.dart' show ArenaGame;
import '../../features/library/domain/entities/photo_note.dart';
import '../../features/link_challenge/presentation/link_challenge_screen.dart';
import '../../features/link_challenge/presentation/my_challenges_screen.dart';
import '../../features/mini_games/application/lesson_session_controller.dart';
import '../../features/mini_games/presentation/screens/lesson_session_screen.dart';
import '../../features/monthly_recap/monthly_recap_screen.dart';
import '../../features/notifications/presentation/screens/notification_center_screen.dart';
import '../../features/onboarding/application/onboarding_status_store.dart';
import '../../features/onboarding/presentation/screens/onboarding_wizard_screen.dart';
import '../../features/pet_shop/presentation/screens/pet_shop_screen.dart';
import '../../features/pet_shop/presentation/widgets/shop_shelves.dart';
import '../../features/quests/presentation/screens/quest_screen.dart';
import '../../features/settings/presentation/screens/avatar_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';
import '../../features/solo_arena/domain/arena_models.dart';
import '../../features/solo_arena/presentation/screens/arena_match_screen.dart';
import '../../features/solo_arena/presentation/screens/solo_lobby_screen.dart';
import '../../features/study_quiz/domain/study_quiz.dart';
import '../../features/study_quiz/presentation/study_quiz_screen.dart';
import '../../features/word_card/word_card_screen.dart';
import '../../shared/navigation/bottom_nav_bar.dart';
import '../../shared/navigation/popup_box.dart';
import '../../shared/widgets/graph_paper_background.dart';
import '../../shared/widgets/ink_card.dart';
import '../../shared/widgets/sticker_button.dart';
import '../../shared/widgets/web_update_bar.dart';
import '../constants/app_colors.dart';
import '../services/web_update/web_update.dart' show webUpdateRoutes;
import '../theme/app_theme.dart';
import '../i18n/tr.dart';

/// Ánh xạ routing tương đương activateView(viewId) trong bản HTML gốc.
class AppRouter {
  AppRouter({
    required String? Function() currentUserId,
    required Stream<String?> authUserIds,
    required OnboardingStatusStore onboardingStatusStore,
    Stream<AuthState>? authStates,
    String initialLocation = '/auth',
    List<RouteBase>? routes,
  }) {
    _refreshListenable = _RouterRefreshListenable(
      initialUserId: currentUserId(),
      authUserIds: authUserIds,
      authStates: authStates,
      onboardingStatusStore: onboardingStatusStore,
    );
    router = GoRouter(
      initialLocation: initialLocation,
      refreshListenable: _refreshListenable,
      redirect: (context, state) {
        final userId = currentUserId();
        final isOnAuthScreen = state.matchedLocation == '/auth';
        final isOnOnboardingScreen = state.matchedLocation == '/onboarding';
        final isOnResetPasswordScreen =
            state.matchedLocation == '/reset-password';

        if (_refreshListenable.isPasswordRecovery && userId != null) {
          return isOnResetPasswordScreen ? null : '/reset-password';
        }

        // Pages behind a shared link work before anyone signs up.
        if (isPublicPage(state.matchedLocation)) return null;

        if (userId == null) {
          return isOnAuthScreen || isOnResetPasswordScreen ? null : '/auth';
        }

        final status = onboardingStatusStore.statusFor(userId);
        if (status == OnboardingStatus.incomplete) {
          return isOnOnboardingScreen ? null : '/onboarding';
        }

        // Unknown intentionally fails open so a persisted session can reach
        // local/offline features while the background refresh is unavailable.
        if (isOnAuthScreen || isOnOnboardingScreen || isOnResetPasswordScreen) {
          return '/home';
        }

        return null;
      },
      errorBuilder: (_, __) => const _UnknownPage(),
      routes: [
        // The bare web address, also reached from a running session.
        GoRoute(path: '/', redirect: (_, __) => '/home'),
        ...routes ?? _buildAppRoutes(_refreshListenable, currentUserId),
      ],
    );
  }

  late final GoRouter router;
  late final _RouterRefreshListenable _refreshListenable;

  void dispose() {
    router.dispose();
    _refreshListenable.dispose();
  }
}

/// Pages a visitor may open from a shared link without an account.
@visibleForTesting
bool isPublicPage(String location) =>
    location == '/quiz' || location.startsWith('/c/');

class _UnknownPage extends StatelessWidget {
  const _UnknownPage();

  @override
  Widget build(BuildContext context) => GraphPaperScaffold(
        body: InkMessage(
          icon: Icons.explore_off_rounded,
          title: tr('Không tìm thấy trang này.'),
          action: StickerButton(
            label: tr('Về Trang chủ'),
            onPressed: () => context.go('/home'),
            surfaceColor: AppColors.duoGreen,
            minHeight: 48,
            fontSize: 15,
          ),
        ),
      );
}

List<RouteBase> _buildAppRoutes(
  _RouterRefreshListenable refreshListenable,
  String? Function() currentUserId,
) {
  return [
    GoRoute(
      path: '/c/:code',
      pageBuilder: (context, state) => _softPage(
        state,
        child: LinkChallengeScreen(code: state.pathParameters['code']!),
      ),
    ),
    GoRoute(
      path: '/quiz',
      pageBuilder: (context, state) => _softPage(
        state,
        child: StudyQuizScreen(
          isSignedIn: currentUserId() != null,
          friend: studyZodiacById(state.uri.queryParameters['from']),
        ),
      ),
    ),
    GoRoute(
      path: '/lesson',
      pageBuilder: (context, state) {
        final request = state.extra;
        return _softPage(
          state,
          child: request is LessonStartRequest
              ? LessonSessionScreen(request: request)
              : GraphPaperScaffold(
                  body: Center(
                    child: Text(tr('Không tìm thấy nhiệm vụ để bắt đầu.')),
                  ),
                ),
        );
      },
    ),
    // Its own frame, without the menu and chat of the learning app.
    GoRoute(path: '/admin', redirect: (_, __) => '/admin/overview'),
    GoRoute(
      path: '/admin/:tab',
      pageBuilder: (context, state) => _softPage(
        state,
        child: AdminScreen(
          tab: AdminTab.values.asNameMap()[state.pathParameters['tab']] ??
              AdminTab.overview,
        ),
      ),
    ),
    // Outside the shell so the chat bubble never covers a timed question.
    GoRoute(
      path: '/solo-arena/:matchId',
      pageBuilder: (context, state) => _softPage(
        state,
        child: ArenaMatchScreen(matchId: state.pathParameters['matchId']!),
      ),
    ),
    // Outside the shell as well: the bubble would cover the answer buttons.
    GoRoute(
      path: '/flashcards',
      pageBuilder: (context, state) => _softPage(
        state,
        child: FlashcardsScreen(
          photoNoteId: state.uri.queryParameters['photo'],
          reviewTaskId: state.uri.queryParameters['review'],
          ownLanguage: state.uri.queryParameters['mine'],
          today: state.uri.queryParameters.containsKey('today'),
        ),
      ),
    ),
    GoRoute(
      path: '/word-game/:game',
      redirect: (_, state) => ArenaGame.playable
              .any((game) => game.name == state.pathParameters['game'])
          ? null
          : '/storage/words',
      pageBuilder: (context, state) => _softPage(
        state,
        child: WordGameScreen(
          game: ArenaGame.values.byName(state.pathParameters['game']!),
          language: state.uri.queryParameters['lang'],
        ),
      ),
    ),
    ShellRoute(
      builder: (context, state, child) => OperationalChatOverlay(
        showBubble: chatBubbleRoutes.contains(openRoutes(context).lastOrNull),
        child: RouterNavShell(
          child: WebUpdateBar(
            show: webUpdateRoutes.contains(openRoutes(context).lastOrNull),
            child: child,
          ),
        ),
      ),
      routes: [
        GoRoute(
          path: '/auth',
          pageBuilder: (context, state) => _softPage(
            state,
            child: AuthScreen(
              startWithSignUp: state.uri.queryParameters['mode'] == 'signup',
              initialMessage:
                  state.uri.queryParameters['passwordReset'] == 'success'
                      ? tr('Đổi mật khẩu thành công. Hãy đăng nhập lại.')
                      : null,
            ),
          ),
        ),
        GoRoute(
          path: '/reset-password',
          pageBuilder: (context, state) => _softPage(
            state,
            child: ResetPasswordScreen(
              canResetPassword: refreshListenable.isPasswordRecovery,
            ),
          ),
        ),
        GoRoute(
          path: '/onboarding',
          pageBuilder: (context, state) => _softPage(
            state,
            child: const OnboardingWizardScreen(),
          ),
        ),
        GoRoute(
          path: '/home',
          pageBuilder: (context, state) => _softPage(
            state,
            child: const HomeScreen(),
          ),
        ),
        GoRoute(
          path: '/storage',
          pageBuilder: (context, state) {
            final from = int.tryParse(
              state.uri.queryParameters['from'] ?? '',
            );
            final to = int.tryParse(state.uri.queryParameters['to'] ?? '');
            final range = from != null && to != null && from < to
                ? DateTimeRange(
                    start: DateTime.fromMillisecondsSinceEpoch(
                      from,
                      isUtc: true,
                    ),
                    end: DateTime.fromMillisecondsSinceEpoch(
                      to,
                      isUtc: true,
                    ),
                  )
                : null;
            return _softPage(
              state,
              child: StorageAlbumScreen(initialCapturedRange: range),
            );
          },
        ),
        GoRoute(
          path: '/storage/words',
          pageBuilder: (context, state) => _softPage(
            state,
            child: const MyWordsScreen(),
          ),
        ),
        GoRoute(
          path: '/storage/vocabulary',
          pageBuilder: (context, state) {
            final notes = state.extra;
            return _softPage(
              state,
              child: notes is List<PhotoNote>
                  ? SelectedPhotoVocabularyScreen(notes: notes)
                  : GraphPaperScaffold(
                      body: Center(
                        child: Text(tr('Không tìm thấy ảnh đã chọn.')),
                      ),
                    ),
            );
          },
        ),
        GoRoute(
          path: '/storage/trash',
          pageBuilder: (context, state) => _softPage(
            state,
            child: const LibraryTrashScreen(),
          ),
        ),
        GoRoute(
          path: '/storage/:photoNoteId',
          pageBuilder: (context, state) => _softPage(
            state,
            child: LibraryPhotoNoteDetailScreen(
              photoNoteId: state.pathParameters['photoNoteId']!,
            ),
          ),
        ),
        GoRoute(
          path: '/scan',
          pageBuilder: (context, state) => _softPage(
            state,
            opaque: false,
            barrierColor: const Color(0x66000000), // ~40% dark dimming backdrop
            barrierDismissible: true,
            child: const PhotoScanBottomSheet(),
          ),
        ),
        GoRoute(
          path: '/scan-overlay',
          pageBuilder: (context, state) {
            final record = state.extra;
            if (record is! ScanResultRecord) {
              return _softPage(
                state,
                child: GraphPaperScaffold(
                  body: Center(child: Text(tr('Không tìm thấy kết quả quét.'))),
                ),
              );
            }
            return _softPage(
              state,
              child: ScanResultOverlayScreen(record: record),
            );
          },
        ),
        GoRoute(
          path: '/solo-arena',
          pageBuilder: (context, state) => popupBoxPage(
            context,
            state,
            child: SoloLobbyScreen(
              friend: state.extra is ArenaFriend
                  ? state.extra! as ArenaFriend
                  : null,
            ),
          ),
        ),
        GoRoute(
          path: '/challenge',
          pageBuilder: (context, state) => popupBoxPage(
            context,
            state,
            child: const MyChallengesScreen(),
          ),
        ),
        GoRoute(
          path: '/word-card',
          pageBuilder: (context, state) => popupBoxPage(
            context,
            state,
            child: WordCardScreen(
              photoNoteId: state.uri.queryParameters['photo'],
              word: state.uri.queryParameters['word'],
            ),
          ),
        ),
        GoRoute(
          path: '/object-box',
          pageBuilder: (context, state) => popupBoxPage(
            context,
            state,
            child: ObjectBoxEditorScreen(
              photoNoteId: state.uri.queryParameters['photo'] ?? '',
              detectionId: state.uri.queryParameters['detection'] ?? '',
            ),
          ),
        ),
        GoRoute(
          path: '/hunt',
          pageBuilder: (context, state) => popupBoxPage(
            context,
            state,
            child: const DailyHuntScreen(),
          ),
        ),
        GoRoute(
          path: '/class',
          pageBuilder: (context, state) => popupBoxPage(
            context,
            state,
            child: ClassBattleScreen(code: state.uri.queryParameters['code']),
          ),
        ),
        GoRoute(
          path: '/recap',
          pageBuilder: (context, state) => popupBoxPage(
            context,
            state,
            child: const MonthlyRecapScreen(),
          ),
        ),
        GoRoute(
          path: '/avatar',
          pageBuilder: (context, state) => popupBoxPage(
            context,
            state,
            child: const AvatarScreen(),
          ),
        ),
        GoRoute(
          path: '/duo',
          pageBuilder: (context, state) => popupBoxPage(
            context,
            state,
            child: const DuoPetScreen(),
          ),
        ),
        GoRoute(
          path: '/quests',
          pageBuilder: (context, state) => popupBoxPage(
            context,
            state,
            child: QuestScreen(
              startsWithJourney: state.uri.queryParameters['tab'] == 'journey',
            ),
          ),
        ),
        GoRoute(
          path: '/notifications',
          pageBuilder: (context, state) => popupBoxPage(
            context,
            state,
            child: const NotificationCenterScreen(),
          ),
        ),
        GoRoute(
          path: '/pet-shop',
          pageBuilder: (context, state) => _softPage(
            state,
            child: PetShopScreen(
              initialSection: ShopSection.values
                  .asNameMap()[state.uri.queryParameters['tab']],
            ),
          ),
        ),
        GoRoute(
          path: '/friends',
          pageBuilder: (context, state) => _softPage(
            state,
            child: const FriendsLeaderboardScreen(),
          ),
        ),
        GoRoute(
          path: '/groups',
          pageBuilder: (context, state) => popupBoxPage(
            context,
            state,
            child: const GroupsScreen(),
          ),
        ),
        GoRoute(
          path: '/guide',
          pageBuilder: (context, state) => popupBoxPage(
            context,
            state,
            child: GuideScreen(
              initialPage: GuidePage.byName(state.uri.queryParameters['page']),
            ),
          ),
        ),
        GoRoute(
          path: '/settings',
          pageBuilder: (context, state) => popupBoxPage(
            context,
            state,
            child: const SettingsScreen(),
          ),
        ),
      ],
    ),
  ];
}

/// Pages with the chat bubble. On the others it would cover buttons, and these
/// are never more than two taps away.
@visibleForTesting
const chatBubbleRoutes = ['/home', '/friends'];

/// Every open page, the one on top last.
@visibleForTesting
List<String> openRoutes(BuildContext context) {
  Iterable<String> locations(List<RouteMatchBase> matches) sync* {
    for (final match in matches) {
      if (match is ShellRouteMatch) {
        yield* locations(match.matches);
      } else {
        yield match.matchedLocation;
      }
    }
  }

  return locations(
    GoRouter.of(context).routerDelegate.currentConfiguration.matches,
  ).toList();
}

/// The router shell: the side menu knows the page and the box on top of it.
@visibleForTesting
class RouterNavShell extends ConsumerWidget {
  const RouterNavShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = openRoutes(context);
    final location = open.lastWhere(
      (route) => !isOverlayRoute(route),
      orElse: () => '/home',
    );
    final top = open.lastOrNull;
    return AdaptiveNavShell(
      location: location,
      openBox: popupBoxRoutes.contains(top) ? top : null,
      unread: AdaptiveNavShell.hasMenu(context, location)
          ? ref.watch(homeUnreadNotificationsProvider).valueOrNull ?? 0
          : 0,
      child: child,
    );
  }
}

/// A page from [popupBoxRoutes]: a box with room around it, else full screen.
@visibleForTesting
CustomTransitionPage<void> popupBoxPage(
  BuildContext context,
  GoRouterState state, {
  required Widget child,
}) {
  if (!popupBoxFits(context)) return _softPage(state, child: child);
  return _softPage(
    state,
    // A new route when the window grows, as a route keeps its opacity.
    key: ValueKey('${state.pageKey.value}-box'),
    opaque: false,
    barrierColor: const Color(0x66000000),
    barrierDismissible: true,
    child: PopupBox(backdrop: const HomeScreen(), child: child),
  );
}

CustomTransitionPage<void> _softPage(
  GoRouterState state, {
  required Widget child,
  LocalKey? key,
  bool opaque = true,
  Color? barrierColor,
  bool barrierDismissible = false,
}) {
  return CustomTransitionPage<void>(
    key: key ?? state.pageKey,
    name: state.matchedLocation,
    transitionDuration: softPageTransitionDuration,
    reverseTransitionDuration: softPageReverseTransitionDuration,
    opaque: opaque,
    barrierColor: barrierColor,
    barrierDismissible: barrierDismissible,
    transitionsBuilder: buildSoftPageTransition,
    child: child,
  );
}

class _RouterRefreshListenable extends ChangeNotifier {
  _RouterRefreshListenable({
    required String? initialUserId,
    required Stream<String?> authUserIds,
    required OnboardingStatusStore onboardingStatusStore,
    Stream<AuthState>? authStates,
  })  : _userId = initialUserId,
        _onboardingStatusStore = onboardingStatusStore {
    _onboardingStatusStore.addListener(_onStatusChanged);
    _authUserSubscription = authUserIds.distinct().listen(
      (userId) {
        if (_userId == userId) return;
        _userId = userId;
        notifyListeners();
      },
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('Supabase auth state error: $error');
      },
    );
    _authStateSubscription = authStates?.listen(
      (state) {
        final next = nextPasswordRecoveryState(
          current: isPasswordRecovery,
          event: state.event,
        );
        if (next == isPasswordRecovery) return;
        isPasswordRecovery = next;
        notifyListeners();
      },
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('Supabase recovery state error: $error');
      },
    );
  }

  final OnboardingStatusStore _onboardingStatusStore;
  late final StreamSubscription<String?> _authUserSubscription;
  StreamSubscription<AuthState>? _authStateSubscription;
  String? _userId;
  bool isPasswordRecovery = false;

  void _onStatusChanged() => notifyListeners();

  @override
  void dispose() {
    _onboardingStatusStore.removeListener(_onStatusChanged);
    unawaited(_authUserSubscription.cancel());
    final authStateSubscription = _authStateSubscription;
    if (authStateSubscription != null) {
      unawaited(authStateSubscription.cancel());
    }
    super.dispose();
  }
}

@visibleForTesting
bool nextPasswordRecoveryState({
  required bool current,
  required AuthChangeEvent event,
}) {
  if (event == AuthChangeEvent.passwordRecovery) return true;
  if (event == AuthChangeEvent.signedOut ||
      event == AuthChangeEvent.signedIn ||
      event == AuthChangeEvent.initialSession) {
    return false;
  }
  return current;
}
