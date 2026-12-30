import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../data/models/appointment_model.dart';
import '../data/models/business_model.dart';
import '../data/models/user_role.dart';
import '../features/admin/admin_placeholder.dart';
import '../features/auth/forgot_password_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/onboarding_screen.dart';
import '../features/auth/signup_screen.dart';
import '../features/auth/splash_screen.dart';
import '../features/auth/verify_email_screen.dart';
import '../features/auth/welcome_animation_screen.dart';
import '../features/auth/welcome_screen.dart';
import '../features/customer/booking_confirmation_screen.dart';
import '../features/customer/booking_detail_screen.dart';
import '../features/customer/booking_flow_screen.dart';
import '../features/customer/bookings_tab.dart';
import '../features/customer/customer_shell.dart';
import '../features/customer/favorites_screen.dart';
import '../features/customer/home_tab.dart';
import '../features/customer/profile_tab.dart';
import '../features/customer/salon_profile_screen.dart';
import '../features/customer/search_tab.dart';
import '../features/customer/write_review_screen.dart';
import '../features/messaging/chat_screen.dart';
import '../features/messaging/conversations_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/owner/appointments_tab.dart';
import '../features/owner/dashboard_tab.dart';
import '../features/owner/live_board_tab.dart';
import '../features/owner/manage_tab.dart';
import '../features/owner/owner_business_edit_screen.dart';
import '../features/owner/owner_onboarding_screen.dart';
import '../features/owner/owner_pending_approval_screen.dart';
import '../features/owner/owner_profile_tab.dart';
import '../features/owner/owner_resources_screen.dart';
import '../features/owner/owner_services_screen.dart';
import '../features/owner/owner_shell.dart';
import '../features/owner/owner_staff_screen.dart';
import '../features/staff/staff_home_tab.dart';
import '../features/staff/staff_profile_tab.dart';
import '../features/staff/staff_schedule_tab.dart';
import '../features/staff/staff_shell.dart';
import '../features/staff/staff_visits_tab.dart';
import 'app_state.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

const _publicRoutes = {
  '/splash',
  '/welcome-anim',
  '/onboarding',
  '/welcome',
  '/login',
  '/signup',
  '/forgot-password',
};

const _authEntryRoutes = {
  '/welcome',
  '/login',
  '/signup',
  '/forgot-password',
};

class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(Ref ref) {
    ref.listen(authStateProvider, (_, _) => notifyListeners());
    ref.listen(currentUserProfileProvider, (_, _) => notifyListeners());
    ref.listen(ownerBusinessProvider, (_, _) => notifyListeners());
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier(ref);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final location = state.matchedLocation;
      final authAsync = ref.read(authStateProvider);

      if (authAsync.isLoading) {
        return null;
      }

      final authUser = authAsync.valueOrNull;
      if (authUser == null) {
        return _publicRoutes.contains(location) ? null : '/welcome';
      }

      final profileAsync = ref.read(currentUserProfileProvider);
      if (profileAsync.isLoading) {
        return null;
      }

      final profile = profileAsync.valueOrNull;
      if (profile == null) {
        if (kDebugMode) {
          debugPrint(
            '[router] authUser=${authUser.uid} signed in, waiting for users/${authUser.uid} doc at $location',
          );
        }
        return null;
      }

      final businessAsync = ref.read(ownerBusinessProvider);
      if (profile.role == UserRole.owner && businessAsync.isLoading) {
        return null;
      }

      final business = businessAsync.valueOrNull;
      final targetHome = switch (profile.role) {
        UserRole.customer => '/customer/home',
        UserRole.staff => '/staff/home',
        UserRole.admin => '/admin',
        UserRole.owner =>
          business == null
              ? '/owner/onboarding'
              : business.status == BusinessStatus.approved
              ? '/owner/dashboard'
              : '/owner/pending-approval',
      };

      if (_authEntryRoutes.contains(location) || location == '/splash') {
        return targetHome;
      }

      if (location == '/notifications' || location == '/verify-email') {
        return null;
      }

      switch (profile.role) {
        case UserRole.customer:
          if (!location.startsWith('/customer')) return targetHome;
        case UserRole.staff:
          if (!location.startsWith('/staff')) return targetHome;
        case UserRole.admin:
          if (!location.startsWith('/admin')) return targetHome;
        case UserRole.owner:
          if (!location.startsWith('/owner')) return targetHome;
          if (business == null && location != '/owner/onboarding') {
            return '/owner/onboarding';
          }
          if (business != null &&
              business.status != BusinessStatus.approved &&
              location != '/owner/pending-approval' &&
              location != '/owner/onboarding') {
            return '/owner/pending-approval';
          }
          if (business != null &&
              business.status == BusinessStatus.approved &&
              (location == '/owner/onboarding' ||
                  location == '/owner/pending-approval')) {
            return '/owner/dashboard';
          }
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (_, _) => const SplashScreen(),
      ),
      GoRoute(
        path: '/welcome-anim',
        builder: (_, _) => const WelcomeAnimationScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (_, _) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/welcome',
        builder: (_, _) => const WelcomeScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (_, _) => const LoginScreen(),
      ),
      GoRoute(
        path: '/signup',
        builder: (_, _) => const SignupScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/verify-email',
        builder: (_, _) => const VerifyEmailScreen(),
      ),
      GoRoute(
        path: '/admin',
        builder: (_, _) => const AdminPlaceholderScreen(),
      ),
      GoRoute(
        path: '/notifications',
        builder: (_, _) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/owner/onboarding',
        builder: (_, _) => const OwnerOnboardingScreen(),
      ),
      GoRoute(
        path: '/owner/pending-approval',
        builder: (_, _) => const OwnerPendingApprovalScreen(),
      ),
      GoRoute(
        path: '/owner/manage/services',
        builder: (_, _) => const OwnerServicesScreen(),
      ),
      GoRoute(
        path: '/owner/manage/staff',
        builder: (_, _) => const OwnerStaffScreen(),
      ),
      GoRoute(
        path: '/owner/manage/resources',
        builder: (_, _) => const OwnerResourcesScreen(),
      ),
      GoRoute(
        path: '/owner/profile/edit',
        builder: (_, _) => const OwnerBusinessEditScreen(),
      ),
      GoRoute(
        path: '/customer/favorites',
        builder: (_, _) => const FavoritesScreen(),
      ),
      GoRoute(
        path: '/customer/messages',
        builder: (_, _) => const ConversationsScreen(isBusinessMode: false),
      ),
      GoRoute(
        path: '/customer/messages/:conversationId',
        builder: (_, state) => ChatScreen(
          conversationId: state.pathParameters['conversationId']!,
          isBusinessMode: false,
        ),
      ),
      GoRoute(
        path: '/owner/messages',
        builder: (_, _) => const ConversationsScreen(isBusinessMode: true),
      ),
      GoRoute(
        path: '/owner/messages/:conversationId',
        builder: (_, state) => ChatScreen(
          conversationId: state.pathParameters['conversationId']!,
          isBusinessMode: true,
        ),
      ),
      GoRoute(
        path: '/staff/messages',
        builder: (_, _) => const ConversationsScreen(isBusinessMode: true),
      ),
      GoRoute(
        path: '/staff/messages/:conversationId',
        builder: (_, state) => ChatScreen(
          conversationId: state.pathParameters['conversationId']!,
          isBusinessMode: true,
        ),
      ),
      GoRoute(
        path: '/customer/salon/:bizId',
        builder: (_, state) =>
            SalonProfileScreen(bizId: state.pathParameters['bizId']!),
      ),
      GoRoute(
        path: '/customer/salon/:bizId/book',
        builder: (_, state) => BookingFlowScreen(
          bizId: state.pathParameters['bizId']!,
          rescheduleAppointment: state.extra as AppointmentModel?,
        ),
      ),
      GoRoute(
        path: '/customer/booking/confirm/:appointmentId',
        builder: (_, state) => BookingConfirmationScreen(
          appointmentId: state.pathParameters['appointmentId']!,
        ),
      ),
      GoRoute(
        path: '/customer/booking/:appointmentId',
        builder: (_, state) => BookingDetailScreen(
          appointmentId: state.pathParameters['appointmentId']!,
        ),
      ),
      GoRoute(
        path: '/customer/booking/:appointmentId/review',
        builder: (_, state) => WriteReviewScreen(
          appointmentId: state.pathParameters['appointmentId']!,
        ),
      ),
      // Customer Module Shell
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            CustomerShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/customer/home',
                builder: (_, _) => const CustomerHomeTab(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/customer/search',
                builder: (_, _) => const CustomerSearchTab(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/customer/bookings',
                builder: (_, _) => const CustomerBookingsTab(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/customer/profile',
                builder: (_, _) => const CustomerProfileTab(),
              ),
            ],
          ),
        ],
      ),
      // Salon Owner Module Shell
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            OwnerShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/owner/dashboard',
                builder: (_, _) => const OwnerDashboardTab(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/owner/live-board',
                builder: (_, _) => const OwnerLiveBoardTab(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/owner/appointments',
                builder: (_, _) => const OwnerAppointmentsTab(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/owner/manage',
                builder: (_, _) => const OwnerManageTab(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/owner/profile',
                builder: (_, _) => const OwnerProfileTab(),
              ),
            ],
          ),
        ],
      ),
      // Staff Module Shell
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            StaffShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/staff/home',
                builder: (_, _) => const StaffHomeTab(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/staff/schedule',
                builder: (_, _) => const StaffScheduleTab(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/staff/visits',
                builder: (_, _) => const StaffVisitsTab(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/staff/profile',
                builder: (_, _) => const StaffProfileTab(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
