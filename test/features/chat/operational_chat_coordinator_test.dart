import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:capy_vocab/features/chat/application/operational_chat_coordinator.dart';
import 'package:capy_vocab/features/chat/data/operational_chat_database.dart';
import 'package:capy_vocab/features/chat/data/operational_chat_store.dart';
import 'package:capy_vocab/features/chat/domain/operational_chat.dart';
import 'operational_chat_relay_test.dart' as f;

OperationalChatTranslation translationFor(
  OperationalChatMessage message, {
  int id = 9000,
  ChatTranslationStatus status = ChatTranslationStatus.succeeded,
  DateTime? updatedAt,
}) =>
    OperationalChatTranslation(
      id: f.uuid(id),
      messageId: message.id,
      targetLanguageCode: message.sourceLanguageCode == 'vi' ? 'en' : 'vi',
      translatedText:
          status == ChatTranslationStatus.succeeded ? 'Party tonight?' : null,
      provider: operationalChatTranslationProvider,
      model: operationalChatTranslationModel,
      promptVersion: operationalChatPromptVersion,
      translatorVersion: operationalChatTranslatorVersion,
      status: status,
      attemptCount: status == ChatTranslationStatus.queued ? 0 : 1,
      errorCode:
          status == ChatTranslationStatus.failed ? 'PROVIDER_TIMEOUT' : null,
      createdAt: f.instant,
      completedAt: status == ChatTranslationStatus.succeeded ? f.instant : null,
      updatedAt: updatedAt ?? f.instant,
    );

final class Gateway implements OperationalChatGateway {
  final rows = <String, OperationalChatMessage>{};
  final translations = <String, List<OperationalChatTranslation>>{};
  final corrections = <String, OperationalChatCorrection>{};
  final annotations = <String, OperationalChatAnnotation>{};
  final conversations = <String, ChatConversation>{
    f.conversation: ChatConversation(id: f.conversation, peerId: f.b)
  };
  late final events = StreamController<ChatRemoteSignal>.broadcast(
      onListen: () => attaches++, onCancel: () => detaches++);
  final calls = <String>[];
  int sends = 0, pulls = 0, histories = 0, translationPulls = 0, verifies = 0;
  int attaches = 0,
      detaches = 0,
      restarts = 0,
      disposals = 0,
      opens = 0,
      socialCreates = 0,
      socialRenames = 0,
      socialCloses = 0,
      socialLeaves = 0,
      socialDeletes = 0;
  Set<String> removed = {};
  String? lastSocialTitle;
  List<String>? lastSocialMembers;
  bool denyOpen = false;
  bool failSend = false,
      failHistory = false,
      failTranslations = false,
      failVerification = false;
  Completer<void>? sendBarrier,
      historyBarrier,
      translationBarrier,
      inventoryBarrier;
  Completer<void>? historyStarted,
      translationStarted,
      inventoryStarted,
      sendStarted;
  Completer<void>? allSent;
  int? expectedSends;
  int invalidationFailures = 0;
  int invalidationCalls = 0;

  @override
  Future<Uint8List> downloadAlbumImage(OperationalChatAlbumImage image) async =>
      Uint8List(0);

  @override
  Future<List<String>> invalidateAlbumImages(String sourcePhotoNoteId) async {
    invalidationCalls++;
    if (invalidationFailures > 0) {
      invalidationFailures--;
      throw const ChatRelayException(ChatRelayFailureKind.retryable);
    }
    return const [];
  }

  @override
  Future<OperationalChatMessage> send(OperationalChatMessage message) async {
    sends++;
    sendStarted?.complete();
    if (sendBarrier != null) await sendBarrier!.future;
    if (failSend) {
      throw const ChatRelayException(ChatRelayFailureKind.retryable);
    }
    final ack = rows.putIfAbsent(message.id, () => f.ack(message));
    if (sends == expectedSends && allSent != null && !allSent!.isCompleted) {
      allSent!.complete();
    }
    return ack;
  }

  @override
  Future<List<ChatConversation>> fetchConversations() async {
    pulls++;
    // The server moves the time of a conversation with every message.
    final snapshot = conversations.values.map((c) {
      final times = rows.values
          .where((m) => m.conversationId == c.id)
          .map((m) => m.sentAt!)
          .toList()
        ..sort();
      return c.isDirect && times.isNotEmpty
          ? ChatConversation(
              id: c.id, peerId: c.peerId, lastMessageAt: times.last)
          : c;
    }).toList();
    inventoryStarted?.complete();
    if (inventoryBarrier != null) await inventoryBarrier!.future;
    return snapshot;
  }

  @override
  Future<List<OperationalChatMessage>> fetchHistory(
      String conversationId) async {
    histories++;
    calls.add('history:$conversationId');
    final snapshot =
        rows.values.where((m) => m.conversationId == conversationId).toList();
    historyStarted?.complete();
    if (historyBarrier != null) await historyBarrier!.future;
    if (failHistory) {
      throw const ChatRelayException(ChatRelayFailureKind.retryable);
    }
    return snapshot;
  }

  final readPositions = <String, DateTime>{};
  final arrivals = <(String, DateTime?)>[];
  bool failReadPositions = false;

  @override
  Future<List<OperationalChatMessage>> fetchNewMessages(
      String conversationId, DateTime? after) async {
    arrivals.add((conversationId, after));
    return rows.values
        .where((m) =>
            m.conversationId == conversationId &&
            (after == null || !m.sentAt!.isBefore(after)))
        .toList();
  }

  @override
  Future<Map<String, DateTime>> fetchReadPositions() async {
    if (failReadPositions) {
      throw const ChatRelayException(ChatRelayFailureKind.retryable);
    }
    return {...readPositions};
  }

  @override
  Future<void> markRead(String conversationId, DateTime readAt) async {
    if (failReadPositions) {
      throw const ChatRelayException(ChatRelayFailureKind.retryable);
    }
    await markReadBarrier?.future;
    readPositions[conversationId] = readAt;
  }

  Completer<void>? markReadBarrier;

  @override
  Future<List<OperationalChatTranslation>> fetchTranslations(
      String conversationId) async {
    translationPulls++;
    calls.add('translations:$conversationId');
    final snapshot = List<OperationalChatTranslation>.of(
        translations[conversationId] ?? const []);
    translationStarted?.complete();
    if (translationBarrier != null) await translationBarrier!.future;
    if (failTranslations) {
      throw const ChatRelayException(ChatRelayFailureKind.retryable);
    }
    return snapshot;
  }

  @override
  Future<List<OperationalChatCorrection>> fetchCorrections(
          String conversationId) async =>
      corrections.values
          .where((row) => rows[row.messageId]?.conversationId == conversationId)
          .toList();

  @override
  Future<OperationalChatCorrection> proposeCorrection(
      OperationalChatCorrection correction) async {
    final ack = OperationalChatCorrection(
      id: correction.id,
      messageId: correction.messageId,
      authorId: correction.authorId,
      targetLanguageCode: correction.targetLanguageCode,
      proposedText: correction.proposedText,
      status: ChatCorrectionStatus.proposed,
      createdAt: correction.createdAt,
      updatedAt: correction.createdAt,
    );
    corrections[ack.id] = ack;
    return ack;
  }

  @override
  Future<OperationalChatCorrection> resolveCorrection(
      String correctionId, ChatCorrectionDecision decision) async {
    final old = corrections[correctionId]!;
    final decidedAt = old.updatedAt.add(const Duration(seconds: 1));
    final result = OperationalChatCorrection(
      id: old.id,
      messageId: old.messageId,
      authorId: old.authorId,
      targetLanguageCode: old.targetLanguageCode,
      proposedText: old.proposedText,
      status: ChatCorrectionStatus.values.byName(decision.name),
      acceptedBy: decision == ChatCorrectionDecision.accepted ? f.a : null,
      acceptedAt:
          decision == ChatCorrectionDecision.accepted ? decidedAt : null,
      rejectedBy: decision == ChatCorrectionDecision.rejected ? f.a : null,
      rejectedAt:
          decision == ChatCorrectionDecision.rejected ? decidedAt : null,
      createdAt: old.createdAt,
      updatedAt: decidedAt,
    );
    corrections[result.id] = result;
    return result;
  }

  @override
  Future<OperationalChatAnnotation> proposeAnnotation(
      OperationalChatAnnotation annotation) async {
    final ack = OperationalChatAnnotation(
      id: annotation.id,
      messageId: annotation.messageId,
      correctionId: annotation.correctionId,
      createdBy: annotation.createdBy,
      spanText: annotation.spanText,
      spanStart: annotation.spanStart,
      spanEnd: annotation.spanEnd,
      tagType: annotation.tagType,
      normalizedSource: annotation.normalizedSource,
      createdAt: annotation.createdAt,
    );
    annotations[ack.id] = ack;
    return ack;
  }

  @override
  Future<List<OperationalChatAnnotation>> fetchAnnotations(
          String conversationId) async =>
      annotations.values
          .where((row) => rows[row.messageId]?.conversationId == conversationId)
          .toList();

  @override
  Future<Set<String>> visibleConversationIds(Set<String> ids) async =>
      ids.intersection(conversations.keys.toSet());
  @override
  Future<Set<String>> visibleCachedIds(
      String conversationId, Set<String> ids) async {
    verifies++;
    if (failVerification) {
      throw const ChatRelayException(ChatRelayFailureKind.retryable);
    }
    return ids
        .where((id) => rows[id]?.conversationId == conversationId)
        .toSet();
  }

  @override
  Stream<ChatRemoteSignal> get signals => events.stream;
  @override
  Future<void> restartRealtime() async {
    restarts++;
  }

  final pins = <String, ChatPin>{};
  bool canPin = true;

  @override
  Future<ChatPins> listPins(String conversationId) async => (
        canPin: canPin,
        pins: pins.values
            .where((pin) => pin.message.conversationId == conversationId)
            .toList(),
      );

  @override
  Future<void> setPin(
      String conversationId, String messageId, bool pinned) async {
    if (!canPin) throw StateError('denied');
    if (pinned) {
      pins[messageId] = (pinnedAt: DateTime.now(), message: rows[messageId]!);
    } else {
      pins.remove(messageId);
    }
  }

  @override
  Future<ChatConversation> openDirectChat(String peerId) async {
    opens++;
    if (denyOpen) {
      throw const ChatRelayException(ChatRelayFailureKind.denied);
    }
    return ChatConversation(id: f.uuid(500), peerId: peerId);
  }

  @override
  Future<ChatConversation> createSocialChatGroup({
    required String title,
    required List<String> memberIds,
    required String requestId,
  }) async {
    socialCreates++;
    lastSocialTitle = title;
    lastSocialMembers = List.of(memberIds);
    final conversation = ChatConversation.group(
      id: f.uuid(501),
      groupId: f.uuid(501),
      title: title,
      socialOwnerId: f.a,
      memberCount: memberIds.length + 1,
    );
    conversations[conversation.id] = conversation;
    return conversation;
  }

  @override
  Future<ChatConversation> renameSocialChatGroup(
      String conversationId, String title) async {
    socialRenames++;
    final previous = conversations[conversationId]!;
    final conversation = ChatConversation.group(
      id: previous.id,
      groupId: previous.groupId!,
      title: title,
      socialOwnerId: previous.socialOwnerId,
      memberCount: previous.memberCount,
      groupArchived: previous.groupArchived,
    );
    conversations[conversationId] = conversation;
    return conversation;
  }

  @override
  Future<ChatConversation> closeSocialChatGroup(String conversationId) async {
    socialCloses++;
    final previous = conversations[conversationId]!;
    final conversation = ChatConversation.group(
      id: previous.id,
      groupId: previous.groupId!,
      title: previous.title!,
      socialOwnerId: previous.socialOwnerId,
      memberCount: previous.memberCount,
      groupArchived: true,
    );
    conversations[conversationId] = conversation;
    return conversation;
  }

  ChatConversation _resized(String conversationId, int change) {
    final previous = conversations[conversationId]!;
    return conversations[conversationId] = ChatConversation.group(
      id: previous.id,
      groupId: previous.groupId!,
      title: previous.title!,
      socialOwnerId: previous.socialOwnerId,
      memberCount: previous.memberCount + change,
      groupArchived: previous.groupArchived,
    );
  }

  @override
  Future<ChatConversation> addSocialChatGroupMembers(
      String conversationId, List<String> memberIds) async {
    lastSocialMembers = List.of(memberIds);
    return _resized(conversationId, memberIds.length);
  }

  @override
  Future<ChatConversation> removeSocialChatGroupMember(
      String conversationId, String memberId) async {
    removed.add(memberId);
    return _resized(conversationId, -1);
  }

  @override
  Future<void> deleteSocialChatGroup(String conversationId) async {
    socialDeletes++;
    conversations.remove(conversationId);
  }

  @override
  Future<void> leaveSocialChatGroup(String conversationId) async {
    socialLeaves++;
    conversations.remove(conversationId);
  }

  @override
  Future<List<SocialChatMember>> fetchSocialChatGroupMembers(
      Set<String> conversationIds) async {
    return conversationIds
        .where(conversations.containsKey)
        .expand((conversationId) => [
              SocialChatMember(
                conversationId: conversationId,
                profile: ChatPeerProfile(
                  id: f.a,
                  displayName: 'Owner',
                  username: 'owner',
                  avatarUrl: '',
                ),
                isOwner: true,
              ),
              SocialChatMember(
                conversationId: conversationId,
                profile: ChatPeerProfile(
                  id: f.b,
                  displayName: 'Friend',
                  username: 'friend',
                  avatarUrl: '',
                ),
                isOwner: false,
              ),
            ])
        .toList();
  }

  @override
  Future<void> dispose() async {
    disposals++;
    await events.close();
  }
}

Future<void> eventually(bool Function() predicate) async {
  final until = DateTime.now().add(const Duration(seconds: 5));
  while (!predicate()) {
    if (DateTime.now().isAfter(until)) fail('Background condition timed out.');
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

void main() {
  late Directory directory;
  late OperationalChatDatabase local;
  late OperationalChatStore store;
  late Gateway remote;
  var hidden = false;
  late OperationalChatCoordinator coordinator;
  late bool online, active;
  late String? source;
  late DateTime now;
  setUpAll(sqfliteFfiInit);
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('capy_chat_runtime_');
    local = OperationalChatDatabase(
        factory: databaseFactoryFfi, path: '${directory.path}/chat.db');
    store = OperationalChatStore(
        database: await local.open(),
        owner: ChatOwner(projectRef: f.project, userId: f.a));
    await store
        .cacheConversation(ChatConversation(id: f.conversation, peerId: f.b));
    remote = Gateway();
    online = true;
    active = true;
    source = 'vi';
    now = f.instant;
    hidden = false;
    coordinator = OperationalChatCoordinator(
        store: store,
        remote: remote,
        isCurrentSession: () => active,
        networkAvailable: () async => online,
        cachedSourceLanguageCode: () => source,
        clock: () => now,
        isHidden: () => hidden);
  });
  tearDown(() async {
    await coordinator.dispose();
    await store.dispose();
    await local.close();
    await directory.delete(recursive: true);
  });

  test('privacy invalidation survives more than eight transient failures',
      () async {
    final sourceId = f.uuid(991);
    await store.enqueueAlbumImageInvalidation(sourceId, createdAt: now);
    remote.invalidationFailures = 10;
    for (var attempt = 0; attempt < 10; attempt++) {
      await coordinator.synchronize();
      now = now.add(const Duration(minutes: 6));
      expect(await store.dueAlbumImageInvalidations(now), hasLength(1));
    }
    await coordinator.synchronize();
    expect(remote.invalidationCalls, 11);
    expect(await store.dueAlbumImageInvalidations(now), isEmpty);
  });

  test(
      'offline enqueue/inbox/detail are local; spam cannot bypass network backoff',
      () async {
    online = false;
    final queued = await coordinator.enqueue(
        conversationId: f.conversation, rawText: 'k bro?');
    expect((await store.watchConversations().first).single.id, f.conversation);
    expect(
        (await store.watchMessages(f.conversation).first).single.id, queued.id);
    expect(await coordinator.synchronize(), ChatSyncOutcome.offline);
    for (var n = 0; n < 20; n++) {
      coordinator.requestRefresh();
      expect(await coordinator.synchronize(), ChatSyncOutcome.idle);
    }
    expect(remote.sends + remote.pulls + remote.attaches, 0);
    expect((await store.due(now)).single.attemptCount, 0);
    online = true;
    now = now.add(const Duration(seconds: 2));
    expect(await coordinator.synchronize(), ChatSyncOutcome.synchronized);
    expect(remote.sends, 1);
  });
  test('single-flight sends once and raw is sent before failed history request',
      () async {
    await store.enqueue(f.message(1));
    remote.failHistory = true;
    final first = coordinator.synchronize();
    final second = coordinator.synchronize();
    expect(identical(first, second), isTrue);
    expect(await first, ChatSyncOutcome.failed);
    expect(remote.sends, 1);
    expect((await store.messages(f.conversation)).single.sendStatus,
        ChatSendStatus.sent);
  });
  test(
      'unknown/invalid cached profile rejects enqueue and does not consume pending attempts',
      () async {
    await store.enqueue(f.message(1));
    for (final invalid in [null, 'xx']) {
      source = invalid;
      await expectLater(
          coordinator.enqueue(conversationId: f.conversation, rawText: 'test'),
          throwsStateError);
      await coordinator.synchronize();
      expect(remote.sends, 0);
      expect((await store.due(now)).single.attemptCount, 0);
    }
  });
  test('only matching native language pending rows are sent and scheduled',
      () async {
    await store.enqueue(f.message(1));
    source = 'en';
    await store.enqueue(OperationalChatMessage(
        id: f.uuid(2),
        conversationId: f.conversation,
        senderId: f.a,
        rawText: 'Tonight!',
        sourceLanguageCode: 'en',
        clientGeneratedId: f.uuid(1002),
        clientCreatedAt: now));
    await coordinator.synchronize();
    expect(remote.rows.keys, [f.uuid(2)]);
    expect((await store.due(now)).single.id, f.uuid(1));
    expect(await store.nextPendingAt(now, sourceLanguageCode: 'en'), isNull);
  });
  test('snapshot revision rejects a newer local ACK without deleting it',
      () async {
    await store.mergeRemote(f.ack(f.message(1)));
    remote.rows[f.uuid(1)] = f.ack(f.message(1));
    remote.historyBarrier = Completer();
    remote.historyStarted = Completer();
    final flight = coordinator.synchronize();
    await remote.historyStarted!.future;
    final ack = f.ack(f.message(2));
    remote.rows[ack.id] = ack;
    await store.mergeRemote(ack);
    remote.historyBarrier!.complete();
    expect(await flight, ChatSyncOutcome.superseded);
    expect((await store.messages(f.conversation)).map((m) => m.id),
        [f.uuid(1), f.uuid(2)]);
    remote.historyBarrier = null;
    remote.historyStarted = null;
    await coordinator.synchronize();
    expect((await store.messages(f.conversation)).length, 2);
  });
  test(
      'Realtime invalidation fences history; next refresh prunes confirmed hidden sent only',
      () async {
    await store.mergeRemote(f.ack(f.message(1)));
    remote.rows[f.uuid(1)] = f.ack(f.message(1));
    remote.historyBarrier = Completer();
    remote.historyStarted = Completer();
    final flight = coordinator.synchronize();
    await remote.historyStarted!.future;
    remote.rows.clear();
    remote.events.add(ChatRemoteSignal.changed);
    await Future<void>.delayed(Duration.zero);
    remote.historyBarrier!.complete();
    expect(await flight, ChatSyncOutcome.superseded);
    expect((await store.messages(f.conversation)).length, 1);
    remote.historyBarrier = null;
    remote.historyStarted = null;
    source = null;
    await store.enqueue(f.message(2));
    await coordinator.synchronize();
    expect((await store.messages(f.conversation)).single.id, f.uuid(2));
    expect((await store.due(now)).single.attemptCount, 0);
  });
  test('Realtime connect during inventory does not starve initial history pull',
      () async {
    remote.rows[f.uuid(1)] = f.ack(f.message(1));
    remote.inventoryBarrier = Completer<void>();
    remote.inventoryStarted = Completer<void>();
    final flight = coordinator.synchronize();
    await remote.inventoryStarted!.future;
    remote.events.add(ChatRemoteSignal.connected);
    await Future<void>.delayed(Duration.zero);
    remote.inventoryBarrier!.complete();
    expect(await flight, ChatSyncOutcome.synchronized);
    expect(remote.histories, 1);
    expect((await store.messages(f.conversation)).single.id, f.uuid(1));
  });
  test('raw history commits before its translation cache', () async {
    final raw = f.ack(f.message(1));
    remote.rows[raw.id] = raw;
    remote.translations[f.conversation] = [translationFor(raw)];

    expect(await coordinator.synchronize(), ChatSyncOutcome.synchronized);

    expect(remote.calls, [
      'history:${f.conversation}',
      'translations:${f.conversation}',
    ]);
    expect((await store.messages(f.conversation)).single.id, raw.id);
    final cached = (await store.translations(f.conversation)).single;
    expect(cached.messageId, raw.id);
    expect(cached.translatedText, 'Party tonight?');
  });
  test('translation fetch failure preserves sent raw and drained outbox',
      () async {
    await store.enqueue(f.message(1));
    remote.failTranslations = true;

    expect(await coordinator.synchronize(), ChatSyncOutcome.failed);

    expect(remote.sends, 1);
    expect((await store.messages(f.conversation)).single.sendStatus,
        ChatSendStatus.sent);
    expect(await store.due(now), isEmpty);
    expect(await store.translations(f.conversation), isEmpty);
  });
  test('provider failure state is cached without blocking raw history',
      () async {
    final raw = f.ack(f.message(1));
    remote.rows[raw.id] = raw;
    remote.translations[f.conversation] = [
      translationFor(raw, status: ChatTranslationStatus.failed),
    ];

    expect(await coordinator.synchronize(), ChatSyncOutcome.synchronized);

    expect((await store.messages(f.conversation)).single.rawText, raw.rawText);
    final cached = (await store.translations(f.conversation)).single;
    expect(cached.status, ChatTranslationStatus.failed);
    expect(cached.errorCode, 'PROVIDER_TIMEOUT');
    expect(cached.translatedText, isNull);
  });
  test('duplicate invalidations and reconnect keep one translation entity',
      () async {
    final raw = f.ack(f.message(1));
    final translated = translationFor(raw);
    remote.rows[raw.id] = raw;
    remote.translations[f.conversation] = [translated];
    await coordinator.synchronize();

    remote.events
      ..add(ChatRemoteSignal.changed)
      ..add(ChatRemoteSignal.changed);
    await Future<void>.delayed(Duration.zero);
    await coordinator.synchronize();
    expect(remote.translationPulls, 2);
    expect((await store.translations(f.conversation)), hasLength(1));

    remote.events.add(ChatRemoteSignal.disconnected);
    await Future<void>.delayed(Duration.zero);
    now = now.add(const Duration(seconds: 2));
    await coordinator.synchronize();
    expect(remote.restarts, 1);
    expect(remote.translationPulls, 3);
    expect((await store.translations(f.conversation)).single.id, translated.id);
  });
  test('logout during translation fetch rejects the stale result', () async {
    final raw = f.ack(f.message(1));
    remote.rows[raw.id] = raw;
    remote.translations[f.conversation] = [translationFor(raw)];
    remote.translationBarrier = Completer<void>();
    remote.translationStarted = Completer<void>();

    final flight = coordinator.synchronize();
    await remote.translationStarted!.future;
    active = false;
    remote.translationBarrier!.complete();

    expect(await flight, ChatSyncOutcome.superseded);
    expect((await store.messages(f.conversation)).single.id, raw.id);
    expect(await store.translations(f.conversation), isEmpty);
  });
  test('offline keeps cached translation while membership revoke hides it',
      () async {
    final raw = f.ack(f.message(1));
    remote.rows[raw.id] = raw;
    remote.translations[f.conversation] = [translationFor(raw)];
    await coordinator.synchronize();

    online = false;
    coordinator.requestRefresh();
    expect(await coordinator.synchronize(), ChatSyncOutcome.offline);
    expect((await store.translations(f.conversation)).single.id, f.uuid(9000));

    online = true;
    remote.conversations.clear();
    now = now.add(const Duration(seconds: 2));
    expect(await coordinator.synchronize(), ChatSyncOutcome.synchronized);
    expect(await store.conversations(), isEmpty);
    expect(await store.translations(f.conversation), isEmpty);
  });
  test(
      'visibility failure cannot delete old sent messages or merge partial history',
      () async {
    await store.mergeRemote(f.ack(f.message(1)));
    remote.failVerification = true;
    expect(await coordinator.synchronize(), ChatSyncOutcome.failed);
    expect((await store.messages(f.conversation)).single.id, f.uuid(1));
  });
  test(
      'membership snapshot cannot hide a conversation locally opened during pull',
      () async {
    remote.inventoryBarrier = Completer();
    remote.inventoryStarted = Completer();
    final flight = coordinator.synchronize();
    await remote.inventoryStarted!.future;
    final newChat = ChatConversation(id: f.uuid(500), peerId: f.outsider);
    remote.conversations[newChat.id] = newChat;
    await store.cacheConversation(newChat);
    remote.inventoryBarrier!.complete();
    expect(await flight, ChatSyncOutcome.superseded);
    expect((await store.conversations()).length, 2);
  });
  test(
      'membership verification hides inactive owner history and blocks raw pending',
      () async {
    source = null;
    await store.enqueue(f.message(1));
    remote.conversations.clear();
    await coordinator.synchronize();
    expect(await store.conversations(), isEmpty);
    expect(await store.messages(f.conversation), isEmpty);
    expect(await store.due(now), isEmpty);
    await store
        .cacheConversation(ChatConversation(id: f.conversation, peerId: f.b));
    expect((await store.messages(f.conversation)).single.sendStatus,
        ChatSendStatus.blocked);
  });
  test(
      'transaction current-session guard rolls back merges when owner changes mid-transaction',
      () async {
    await store.enqueue(f.message(1));
    var checks = 0;
    await expectLater(
        store.applyHistoryRefresh(
            conversationId: f.conversation,
            messages: [f.ack(f.message(1)), f.ack(f.message(2))],
            capturedSentIds: {},
            visibleIds: {f.uuid(1), f.uuid(2)},
            expectedRevision: store.revision,
            isCurrent: () => ++checks == 1),
        throwsA(isA<ChatRefreshSuperseded>()));
    expect((await store.messages(f.conversation)).single.sendStatus,
        ChatSendStatus.pending);
    expect((await store.due(now)).single.attemptCount, 0);
  });
  test(
      'foreground pause detaches and suppresses late ACK, resume retries same server identity',
      () async {
    await store.enqueue(f.message(1));
    remote.sendBarrier = Completer();
    remote.sendStarted = Completer();
    final flight = coordinator.synchronize();
    await remote.sendStarted!.future;
    coordinator.setForeground(false);
    await eventually(() => remote.detaches == 1);
    remote.sendBarrier!.complete();
    await flight;
    expect((await store.due(now)).single.id, f.uuid(1));
    expect(await coordinator.synchronize(), ChatSyncOutcome.idle);
    remote.sendBarrier = null;
    remote.sendStarted = null;
    coordinator.setForeground(true);
    await coordinator.synchronize();
    expect(remote.rows.length, 1);
    expect(await store.due(now), isEmpty);
  });
  test('logout during history verification never applies old owner response',
      () async {
    remote.rows[f.uuid(1)] = f.ack(f.message(1));
    remote.historyBarrier = Completer();
    remote.historyStarted = Completer();
    final flight = coordinator.synchronize();
    await remote.historyStarted!.future;
    active = false;
    remote.historyBarrier!.complete();
    await flight;
    expect(await store.messages(f.conversation), isEmpty);
  });
  test('disposal waits for flight but late ACK cannot commit; disposal is once',
      () async {
    await store.enqueue(f.message(1));
    remote.sendBarrier = Completer();
    remote.sendStarted = Completer();
    final flight = coordinator.synchronize();
    await remote.sendStarted!.future;
    final closing = coordinator.dispose();
    remote.sendBarrier!.complete();
    await flight;
    await closing;
    await coordinator.dispose();
    expect(remote.disposals, 1);
    expect((await store.due(now)).single.id, f.uuid(1));
  });
  test(
      'disconnect backoff schedules fresh channel and refresh without request storm',
      () async {
    await coordinator.synchronize();
    remote.events.add(ChatRemoteSignal.disconnected);
    await Future<void>.delayed(Duration.zero);
    expect(await coordinator.synchronize(), ChatSyncOutcome.idle);
    now = now.add(const Duration(seconds: 2));
    await coordinator.synchronize();
    expect(remote.restarts, 1);
    expect(remote.pulls, 2);
  });
  test(
      'durable retry deadline is respected and raw pending survives failed send',
      () async {
    remote.failSend = true;
    await store.enqueue(f.message(1));
    await coordinator.synchronize();
    expect((await store.messages(f.conversation)).single.attemptCount, 1);
    expect(await store.nextPendingAt(now, sourceLanguageCode: 'vi'),
        now.add(const Duration(seconds: 2)));
    await coordinator.synchronize();
    expect(remote.sends, 1);
    now = now.add(const Duration(seconds: 2));
    remote.failSend = false;
    await coordinator.synchronize();
    expect(await store.due(now), isEmpty);
  });
  test('a failed message holds later ones so the chat keeps its order',
      () async {
    remote.failSend = true;
    await store.enqueue(f.message(1));
    await store.enqueue(f.message(2));
    await coordinator.synchronize();
    expect(remote.sends, 1);
    // The held message must not wake the scheduler before the first one.
    expect(await store.nextPendingAt(now, sourceLanguageCode: 'vi'),
        now.add(const Duration(seconds: 2)));
    expect(await store.due(now), isEmpty);

    remote.failSend = false;
    now = now.add(const Duration(seconds: 2));
    await coordinator.synchronize();
    expect(remote.rows.keys, [f.uuid(1), f.uuid(2)]);
  });
  test('a blocked message does not hold later ones', () async {
    await store.enqueue(f.message(1));
    await store.enqueue(f.message(2));
    await store.fail(f.message(1), blocked: true, retryAt: now);
    await coordinator.synchronize();
    expect(remote.rows.keys, [f.uuid(2)]);
  });
  test('sending again retries at once instead of waiting for the backoff',
      () async {
    remote.failSend = true;
    remote.failHistory = true;
    await coordinator.enqueue(
        conversationId: f.conversation, rawText: 'Tin một');
    for (var n = 0; n < 5; n++) {
      await coordinator.synchronize();
      now = now.add(const Duration(minutes: 5));
    }
    await coordinator.synchronize();
    remote.failSend = false;
    remote.failHistory = false;
    now = now.add(const Duration(seconds: 1));
    expect(await coordinator.synchronize(), ChatSyncOutcome.idle);

    await coordinator.enqueue(
        conversationId: f.conversation, rawText: 'Tin hai');
    expect(await coordinator.synchronize(), ChatSyncOutcome.synchronized);
    expect(remote.rows.values.map((m) => m.rawText), ['Tin một', 'Tin hai']);
  });
  test('a long offline spell still recovers within seconds', () async {
    await store.enqueue(f.message(1));
    online = false;
    for (var n = 0; n < 12; n++) {
      expect(await coordinator.synchronize(), ChatSyncOutcome.offline);
      now = now.add(const Duration(seconds: 15));
    }
    expect(await coordinator.synchronize(), ChatSyncOutcome.offline);
    online = true;
    now = now.add(const Duration(seconds: 15));
    expect(await coordinator.synchronize(), ChatSyncOutcome.synchronized);
    expect(remote.sends, 1);
  });
  test('user retry requeues one blocked message with the same identity',
      () async {
    final original = f.message(1);
    await store.enqueue(original);
    await store.fail(
      original,
      blocked: true,
      retryAt: now.add(const Duration(seconds: 2)),
    );

    expect(await coordinator.retryBlockedMessage(original.id), isTrue);
    final requeued = (await store.messages(f.conversation)).single;
    expect(requeued.id, original.id);
    expect(requeued.clientGeneratedId, original.clientGeneratedId);
    expect(requeued.sendStatus, ChatSendStatus.pending);
    expect(requeued.attemptCount, 0);

    expect(await coordinator.synchronize(), ChatSyncOutcome.synchronized);
    expect((await store.messages(f.conversation)).single.sendStatus,
        ChatSendStatus.sent);
  });
  test('automatic scheduler drains beyond 100 rows without duplicates',
      () async {
    for (var n = 1; n <= 101; n++) {
      await store.enqueue(f.message(n));
    }
    remote.expectedSends = 101;
    remote.allSent = Completer<void>();
    coordinator.start();
    await remote.allSent!.future.timeout(const Duration(seconds: 30));
    expect(remote.rows.length, 101);
    // send result reaches SQLite before relying on durable due() assertions.
    await coordinator.synchronize();
    expect(await store.due(now), isEmpty);
    expect(remote.sends, 101);
  });
  test(
      'scheduler pauses all timers; resume repairs missing Realtime events periodically',
      () async {
    coordinator.start();
    await coordinator.synchronize();
    await eventually(() => coordinator.nextWakeAt != null);
    coordinator.setForeground(false);
    expect(coordinator.nextWakeAt, isNull);
    remote.rows[f.uuid(1)] = f.ack(f.message(1));
    coordinator.setForeground(true);
    await coordinator.synchronize();
    expect((await store.messages(f.conversation)).single.id, f.uuid(1));
    // A message Realtime did not announce.
    remote.rows[f.uuid(2)] = f.message(2,
        sender: f.b, sentAt: f.instant.add(const Duration(seconds: 1)));
    now = now.add(const Duration(seconds: 31));
    await coordinator.synchronize();
    expect((await store.messages(f.conversation)), hasLength(2));
    // Removed messages are only found by reading everything again.
    remote.rows.clear();
    now = now.add(const Duration(minutes: 5));
    await coordinator.synchronize();
    expect(await store.messages(f.conversation), isEmpty);
  });
  test('a hidden web tab looks for messages every 5 minutes, not every 30 s',
      () async {
    coordinator.start();
    await coordinator.synchronize();
    hidden = true;
    now = now.add(const Duration(seconds: 31));
    await coordinator.synchronize();
    final pulls = remote.pulls;
    final histories = remote.histories;
    now = now.add(const Duration(minutes: 4));
    await coordinator.synchronize();
    expect(remote.pulls, pulls);
    now = now.add(const Duration(minutes: 1));
    await coordinator.synchronize();
    expect(remote.pulls, greaterThan(pulls));
    expect(remote.histories, histories);
    // Shown again: everything is read, as the runtime asks for.
    hidden = false;
    coordinator.requestRefresh();
    await coordinator.synchronize();
    expect(remote.histories, greaterThan(histories));
  });
  test('an announced message arrives while a long refresh is still running',
      () async {
    await store.mergeRemote(f.ack(f.message(1)));
    remote.rows[f.uuid(1)] = f.ack(f.message(1));
    remote.historyBarrier = Completer();
    remote.historyStarted = Completer();
    final flight = coordinator.synchronize();
    await remote.historyStarted!.future;

    for (var n = 2; n <= 4; n++) {
      remote.rows[f.uuid(n)] = f.ack(f.message(n, sender: f.b));
      remote.events.add(ChatRemoteSignal.newMessage(f.conversation));
      await eventually(() => remote.arrivals.length == n - 1);
    }
    final until = DateTime.now().add(const Duration(seconds: 5));
    while ((await store.messages(f.conversation)).length < 4) {
      expect(DateTime.now().isBefore(until), isTrue);
    }
    // Only what is newer than the last known message is fetched.
    expect(remote.arrivals.first.$2, isNotNull);
    remote.historyBarrier!.complete();
    // And the refresh does not have to start again.
    expect(await flight, ChatSyncOutcome.synchronized);
    expect(remote.histories, 1);
    expect(await store.messages(f.conversation), hasLength(4));
  });
  test('a message is sent while a long refresh is still running', () async {
    coordinator.start();
    remote.historyBarrier = Completer();
    remote.historyStarted = Completer();
    final started = remote.historyStarted!;
    await started.future;
    remote.historyStarted = null;
    await coordinator.enqueue(
        conversationId: f.conversation, rawText: 'Đang tải vẫn gửi được');
    await eventually(() => remote.sends == 1);
    remote.historyBarrier!.complete();
    remote.historyBarrier = null;
    await eventually(() => remote.rows.length == 1);
  });
  test('an announced message of an unknown conversation brings it in',
      () async {
    await coordinator.synchronize();
    final id = f.uuid(77);
    remote.conversations[id] = ChatConversation(id: id, peerId: f.uuid(78));
    remote.events.add(ChatRemoteSignal.newMessage(id));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await coordinator.synchronize();
    expect((await store.conversations()).map((c) => c.id), contains(id));
  });
  test('reading on another device clears the unread count here', () async {
    final incoming = f.ack(f.message(1, sender: f.b));
    remote.rows[incoming.id] = incoming;
    remote.failReadPositions = true; // Must not keep messages from arriving.
    await coordinator.synchronize();
    expect((await store.conversations()).single.unreadCount, 1);

    remote.failReadPositions = false;
    remote.events.add(ChatRemoteSignal.read(f.conversation, incoming.sentAt!));
    final until = DateTime.now().add(const Duration(seconds: 5));
    while ((await store.conversations()).single.unreadCount != 0) {
      expect(DateTime.now().isBefore(until), isTrue);
    }
  });
  test('a ready translation and a read mark do not restart a running refresh',
      () async {
    final incoming = f.ack(f.message(1, sender: f.b));
    await store.mergeRemote(incoming);
    remote.rows[incoming.id] = incoming;
    remote.historyBarrier = Completer();
    remote.historyStarted = Completer();
    final flight = coordinator.synchronize();
    await remote.historyStarted!.future;
    remote.events.add(ChatRemoteSignal.translated);
    await coordinator.markRead(f.conversation);
    remote.historyBarrier!.complete();
    expect(await flight, ChatSyncOutcome.synchronized);
    expect(remote.histories, 1);
    expect((await store.conversations()).single.unreadCount, 0);
  });
  test('the screen does not wait for the server when it marks a chat read',
      () async {
    final first = f.ack(f.message(1, sender: f.b));
    remote.rows[first.id] = first;
    await coordinator.synchronize();
    remote.markReadBarrier = Completer();
    await coordinator.markRead(f.conversation);
    // The second message arrives before the server answered.
    final second = f.message(2,
        sender: f.b, sentAt: f.instant.add(const Duration(seconds: 5)));
    await store.mergeRemote(second);
    expect((await store.conversations()).single.unreadCount, 1);
    await coordinator.markRead(f.conversation);
    expect((await store.conversations()).single.unreadCount, 0);
    remote.markReadBarrier!.complete();
    await eventually(
        () => remote.readPositions[f.conversation] == second.sentAt);
  });
  test('a removed last message does not make every repair read the history',
      () async {
    remote.conversations[f.conversation] = ChatConversation(
        id: f.conversation,
        peerId: f.b,
        lastMessageAt: f.instant.add(const Duration(minutes: 1)));
    remote.rows[f.uuid(1)] = f.ack(f.message(1));
    await coordinator.synchronize();
    expect(remote.histories, 1);
    for (var n = 0; n < 3; n++) {
      now = now.add(const Duration(seconds: 31));
      await coordinator.synchronize();
    }
    expect(remote.histories, 1);
  });
  test('a new device takes over what was read before', () async {
    final incoming = f.ack(f.message(1, sender: f.b));
    remote.rows[incoming.id] = incoming;
    remote.readPositions[f.conversation] = incoming.sentAt!;
    await coordinator.synchronize();
    expect((await store.conversations()).single.unreadCount, 0);
  });
  test('a position read offline reaches the server later and never goes back',
      () async {
    final incoming = f.ack(f.message(1, sender: f.b));
    remote.rows[incoming.id] = incoming;
    await coordinator.synchronize();
    remote.failReadPositions = true;
    await coordinator.markRead(f.conversation);
    expect((await store.conversations()).single.unreadCount, 0);
    expect(remote.readPositions, isEmpty);

    remote.failReadPositions = false;
    now = now.add(const Duration(seconds: 31));
    await coordinator.synchronize();
    expect(remote.readPositions[f.conversation], incoming.sentAt);
    await store.applyReadPositions(
        {f.conversation: incoming.sentAt!.subtract(const Duration(days: 1))});
    expect((await store.conversations()).single.unreadCount, 0);
  });
  test('queued SQLite enqueue checks session again before commit', () async {
    final entered = Completer<void>();
    final release = Completer<void>();
    final lock = store.database.transaction((tx) async {
      entered.complete();
      await release.future;
    });
    await entered.future;
    final queued = coordinator.enqueue(
        conversationId: f.conversation, rawText: 'stale enqueue');
    final assertion =
        expectLater(queued, throwsA(isA<ChatRefreshSuperseded>()));
    active = false;
    release.complete();
    await lock;
    await assertion;
    expect(await store.messages(f.conversation), isEmpty);
  });
  test(
      'open chat requires online/profile and uses guarded canonical cache commit',
      () async {
    online = false;
    await expectLater(coordinator.openDirectChat(f.outsider),
        throwsA(isA<ChatRelayException>()));
    expect(remote.opens, 0);
    online = true;
    final chat = await coordinator.openDirectChat(f.outsider);
    expect(chat.peerId, f.outsider);
    expect((await store.conversations()).length, 2);
  });

  test('social group requires online and commits canonical group to cache',
      () async {
    online = false;
    await expectLater(
      coordinator.createSocialChatGroup(
        title: 'Nhóm cuối tuần',
        memberIds: [f.b, f.outsider],
      ),
      throwsA(isA<ChatRelayException>()),
    );
    expect(remote.socialCreates, 0);

    online = true;
    final group = await coordinator.createSocialChatGroup(
      title: 'Nhóm cuối tuần',
      memberIds: [f.b, f.outsider],
    );

    expect(remote.socialCreates, 1);
    expect(remote.lastSocialTitle, 'Nhóm cuối tuần');
    expect(remote.lastSocialMembers, [f.b, f.outsider]);
    expect(group.isGroup, isTrue);
    expect(group.memberCount, 3);
    expect(
      (await store.conversations()).map((row) => row.id),
      contains(group.id),
    );
  });

  test('social group rename close members and leave update guarded cache',
      () async {
    final owned = await coordinator.createSocialChatGroup(
      title: 'Nhóm cũ',
      memberIds: [f.b],
    );
    final members = await coordinator.socialChatGroupMembers({owned.id});
    expect(members.map((row) => row.profile.label), ['Owner', 'Friend']);

    final renamed =
        await coordinator.renameSocialChatGroup(owned.id, 'Nhóm mới');
    expect(renamed.title, 'Nhóm mới');
    expect(
        (await store.conversations())
            .singleWhere((row) => row.id == owned.id)
            .title,
        'Nhóm mới');

    final closed = await coordinator.closeSocialChatGroup(owned.id);
    expect(closed.canSend, isFalse);
    expect(
        (await store.conversations())
            .singleWhere((row) => row.id == owned.id)
            .groupArchived,
        isTrue);

    final memberConversation = ChatConversation.group(
      id: f.uuid(502),
      groupId: f.uuid(502),
      title: 'Nhóm thành viên',
      socialOwnerId: f.b,
      memberCount: 2,
    );
    remote.conversations[memberConversation.id] = memberConversation;
    await store.cacheConversation(memberConversation);
    await coordinator.leaveSocialChatGroup(memberConversation.id);
    expect(remote.socialLeaves, 1);
    expect((await store.conversations()).map((row) => row.id),
        isNot(contains(memberConversation.id)));
  });

  test('social group add, remove and delete update the cache', () async {
    final owned = await coordinator.createSocialChatGroup(
      title: 'Nhóm',
      memberIds: [f.b],
    );
    Future<ChatConversation?> cached() async => (await store.conversations())
        .where((row) => row.id == owned.id)
        .firstOrNull;

    await coordinator.addSocialChatGroupMembers(owned.id, [f.outsider]);
    expect(remote.lastSocialMembers, [f.outsider]);
    expect((await cached())!.memberCount, 3);

    // The owner can be left alone.
    await coordinator.removeSocialChatGroupMember(owned.id, f.outsider);
    await coordinator.removeSocialChatGroupMember(owned.id, f.b);
    expect(remote.removed, {f.outsider, f.b});
    expect((await cached())!.memberCount, 1);

    online = false;
    await expectLater(coordinator.deleteSocialChatGroup(owned.id),
        throwsA(isA<ChatRelayException>()));
    expect(remote.socialDeletes, 0);
    expect(await cached(), isNotNull);
    online = true;
    await coordinator.deleteSocialChatGroup(owned.id);
    expect(remote.socialDeletes, 1);
    expect(await cached(), isNull);
  });

  test('correction proposal stays offline then drains with the same identity',
      () async {
    final incoming = f.ack(f.message(1, sender: f.b));
    remote.rows[incoming.id] = incoming;
    await coordinator.synchronize();

    online = false;
    final pending = await coordinator.proposeCorrection(
      messageId: incoming.id,
      proposedText: 'Tối nay bạn có đi không?',
      targetLanguageCode: 'vi',
    );
    expect((await store.dueCorrections(now)).single.id, pending.id);
    expect(await coordinator.synchronize(), ChatSyncOutcome.offline);
    expect(remote.corrections, isEmpty);

    online = true;
    now = now.add(const Duration(seconds: 2));
    expect(await coordinator.synchronize(), ChatSyncOutcome.synchronized);
    expect(remote.corrections.values.single.id, pending.id);
    expect((await store.corrections(f.conversation)).single.syncStatus,
        ChatCorrectionSyncStatus.synced);
  });

  test('raw sender accepts peer correction through the resolver outbox',
      () async {
    final own = f.ack(f.message(1));
    remote.rows[own.id] = own;
    final proposed = OperationalChatCorrection(
      id: f.uuid(7001),
      messageId: own.id,
      authorId: f.b,
      targetLanguageCode: 'en',
      proposedText: 'Are you going tonight?',
      status: ChatCorrectionStatus.proposed,
      createdAt: f.instant,
      updatedAt: f.instant,
    );
    remote.corrections[proposed.id] = proposed;
    await coordinator.synchronize();

    await coordinator.decideCorrection(
        proposed.id, ChatCorrectionDecision.accepted);
    await coordinator.synchronize();

    final cached = (await store.corrections(f.conversation)).single;
    expect(cached.status, ChatCorrectionStatus.accepted);
    expect(cached.acceptedBy, f.a);
    expect((await store.messages(f.conversation)).single.rawText, own.rawText);
  });

  test('accepted correction annotation stays offline then drains unchanged',
      () async {
    final own = f.ack(f.message(1));
    remote.rows[own.id] = own;
    final accepted = OperationalChatCorrection(
      id: f.uuid(7001),
      messageId: own.id,
      authorId: f.b,
      targetLanguageCode: 'en',
      proposedText: 'Want to hit the club tonight?',
      status: ChatCorrectionStatus.accepted,
      acceptedBy: f.a,
      acceptedAt: f.instant,
      createdAt: f.instant,
      updatedAt: f.instant,
    );
    remote.corrections[accepted.id] = accepted;
    await coordinator.synchronize();

    online = false;
    final pending = await coordinator.proposeAnnotation(
      messageId: own.id,
      correctionId: accepted.id,
      spanText: 'quẩy',
      spanStart: 11,
      spanEnd: 15,
      tagType: ChatAnnotationType.slang,
      normalizedSource: 'đi chơi hoặc đi bar',
    );
    expect((await store.dueAnnotations(now)).single.id, pending.id);
    expect(await coordinator.synchronize(), ChatSyncOutcome.offline);
    expect(remote.annotations, isEmpty);

    online = true;
    now = now.add(const Duration(seconds: 2));
    expect(await coordinator.synchronize(), ChatSyncOutcome.synchronized);
    expect(remote.annotations.values.single.id, pending.id);
    final cached = (await store.annotations(f.conversation)).single;
    expect(cached.syncStatus, ChatAnnotationSyncStatus.synced);
    expect(cached.spanText, 'quẩy');
    expect((await store.messages(f.conversation)).single.rawText, own.rawText);
  });
}
