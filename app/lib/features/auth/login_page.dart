import 'dart:async';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:dwino_ai/features/auth/auth_session.dart';
import 'package:dwino_ai/features/auth/auth_snapshot.dart';
import 'package:dwino_ai/core/utils/app_error.dart' show AuthErrorCategory;
import 'package:dwino_ai/core/utils/context_extensions.dart';
import 'package:dwino_ai/core/widgets/loading.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/core/widgets/toast.dart';
import 'package:dwino_ai/core/widgets/dwino_network_image.dart';
import 'package:dwino_ai/features/auth/widgets/auth_theme_provider.dart';
import 'package:dwino_ai/core/constants.dart' show dwinoTermsOfServiceUrl, dwinoPrivacyPolicyUrl;
import 'package:firebase_ui_auth/firebase_ui_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:dwino_ai/core/widgets/dwino_ai_logo.dart';
import 'package:url_launcher/url_launcher.dart';

part 'email_verification_page.dart';


/// If [redirectTo] is provided, the user will be redirected to that path after login is successfully
/// otherwise the page will be popped with the user as the result.
class LoginPage extends StatefulWidget {
  final bool showHeader;
  final bool showSideWidget;
  final String? redirectTo;
  final double? maxWidth;
  final FirebaseAuth? auth;

  const LoginPage({
    super.key,
    this.showHeader = true,
    this.showSideWidget = true,
    this.redirectTo,
    this.maxWidth,
    this.auth,
  });

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool _waitingForFullAuth = false;
  FirebaseAuth get _auth => widget.auth ?? FirebaseAuth.instance;


  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AuthThemProvider(
      child: LoadingOverlay(
        isLoading: _waitingForFullAuth,
        child: Consumer(
          builder: (context, ref, _) {
            // An automatic sign-out (disabled, deleted or revoked account) is explained once (Requirement 1.11).
            if (ref.watch(signOutReasonProvider) == AuthErrorCategory.accountDisabled) {
              Toast.show(context, context.tr.auth.signedOutAccountDisabled, kind: StatusKind.warning, afterFrame: true);
              WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(signOutReasonProvider.notifier).set(null));
            }
            return SignInScreen(
              auth: _auth,
              maxWidth: widget.maxWidth,
              showPasswordVisibilityToggle: true,
              oauthButtonVariant: OAuthButtonVariant.icon_and_text,
              styles: {EmailFormStyle(signInButtonVariant: ButtonVariant.filled)},
              headerBuilder: widget.showHeader
                  ? (context, constraints, _) => _AuthHeaderWidget(constraints: constraints)
                  : null,
              sideBuilder: widget.showSideWidget ? (context, constraints) => _AuthSideWidget() : null,
              footerBuilder: (context, action) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: DefaultTextStyle(
                    style: TextStyle(fontSize: 14, color: theme.colorScheme.onSurface),
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        action == AuthAction.signIn
                            ? Text(context.tr.auth.disclaimerPrefixPreceding2)
                            : Text(context.tr.auth.disclaimerPrefixPreceding),
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () {
                            launchUrl(Uri.parse(dwinoTermsOfServiceUrl));
                          },
                          child: Text(
                            ' ${context.tr.auth.termsOfService}',
                            style: TextStyle(color: theme.colorScheme.primary),
                          ),
                        ),
                        Text(' ${context.tr.common.and} '),
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () {
                            launchUrl(Uri.parse(dwinoPrivacyPolicyUrl));
                          },
                          child: Text(
                            context.tr.auth.privacyPolicy,
                            style: TextStyle(color: theme.colorScheme.primary),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
              actions: [
                AuthStateChangeAction<SignedIn>((context, state) async {
                  setState(() => _waitingForFullAuth = true);
                  await _waitForFullAuth(ref);
                  setState(() => _waitingForFullAuth = false);

                  if (context.mounted) {
                    context.replace(widget.redirectTo?.isNotEmpty == true ? widget.redirectTo! : "/");
                  }
                }),
                AuthStateChangeAction<UserCreated>((_, state) async {
                  // We are hiding the context parameter (_ above) because it shadows this page's context
                  // And using the context we receive is not working when trying to pop the page for some reason.
                 
                 // TODO: finalize user registration and create db records

                  if (context.mounted) {
                    context.replace(widget.redirectTo?.isNotEmpty == true ? widget.redirectTo! : "/");
                  }
                }),
              ],
            );
          },
        ),
      ),
    );
  }


  Future<void> _waitForFullAuth(WidgetRef ref) async {
    int attempts = 0;
    while (attempts++ < 60 && !(await ref.read(authSnapshotProvider.future)).isSignedIn) {
      await Future.delayed(Duration(milliseconds: 500 * (attempts / 10).ceil()));
    }
  }

}

class _AuthBackgroundWidget extends StatelessWidget {
  final Widget child;

  const _AuthBackgroundWidget({required this.child});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: context.isSmallScreen ? BorderRadius.zero : .horizontal(end: Radius.circular(32)),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          DwinoNetworkImage(
            imageUrl: "https://beta1.dwinoai.com/welcome.jpeg",
            fit: .cover,
            height: double.infinity,
            width: double.infinity,
            loadingWidget: SkeletonBox(width: double.infinity, height: double.infinity, radius: 0),
          ),
          Container(
            color: Colors.black.withValues(alpha: 0.52),
            padding: const EdgeInsets.all(8),
            child: Center(child: child),
          ),
        ],
      ),
    );
  }
}

class _AuthHeaderWidget extends StatelessWidget {
  final BoxConstraints constraints;

  const _AuthHeaderWidget({required this.constraints});

  @override
  Widget build(BuildContext context) {
    // The header has a fixed height; at a large text scale its content shrinks to fit instead of overflowing.
    return _AuthBackgroundWidget(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DwinoLogo(scale: 1.2, textColor: Colors.white),
            if (constraints.maxHeight > 90) ...[
              const SizedBox(height: 8),
              Text(
                textAlign: TextAlign.center,
                context.tr.auth.welcome.tagline,
                style: TextStyle(fontSize: 18, color: Colors.white),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AuthSideWidget extends StatelessWidget {
  const _AuthSideWidget();

  @override
  Widget build(BuildContext context) {
    return _AuthBackgroundWidget(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            textAlign: TextAlign.center,
            context.tr.auth.welcome.title,
            style: TextStyle(fontSize: 50, color: Colors.white, fontWeight: .w500),
          ),
          const SizedBox(height: 32),
          Text(
            textAlign: TextAlign.center,
            context.tr.auth.welcome.tagline,
            style: TextStyle(fontSize: 24, color: Colors.white),
          ),
          const SizedBox(height: 8),
          Text(
            textAlign: TextAlign.center,
            context.tr.auth.welcome.invitation,
            style: TextStyle(fontSize: 18.5, color: Colors.white.withValues(alpha: 0.85), fontStyle: FontStyle.italic),
          ),
        ],
      ),
    );
  }
}
