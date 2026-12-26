import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../pet_shop/presentation/providers/shop_provider.dart';
import '../data/link_challenge_gateway.dart';
import '../data/visitor_attempts.dart';
import '../domain/link_challenge.dart';

final linkChallengeGatewayProvider =
    Provider<LinkChallengeGateway>((_) => SupabaseLinkChallengeGateway());

final visitorAttemptsProvider =
    Provider<VisitorAttempts>((_) => const VisitorAttempts());

/// What the page behind a link shows, for an account or a visitor.
final linkChallengeProvider =
    FutureProvider.autoDispose.family<LinkChallenge, String>((ref, code) async {
  final signedIn = ref.watch(shopOwnerProvider) != null;
  final gateway = ref.watch(linkChallengeGatewayProvider);
  return gateway.open(
    code,
    attemptId:
        signedIn ? null : await ref.watch(visitorAttemptsProvider).of(code),
  );
});

final myLinkChallengesProvider =
    FutureProvider.autoDispose<List<LinkChallenge>>((ref) {
  ref.watch(shopOwnerProvider);
  return ref.watch(linkChallengeGatewayProvider).mine();
});
