import 'dart:async';
import 'dart:developer' as developer;
import 'dart:typed_data';

import '../../../core/utils/random_uuid.dart';
import '../data/operational_chat_store.dart';
import '../domain/operational_chat.dart';
import 'operational_chat_relay.dart';

enum ChatSyncOutcome { idle, offline, synchronized, superseded, failed }

/// Session-bound background work. Local reads/enqueue never await this flight.
/// Timers run only while started, foreground, and still the captured session.
final class OperationalChatCoordinator {
  OperationalChatCoordinator({
    required this.store,
    required this.remote,
    required this.isCurrentSession,
    required this.networkAvailable,
    required this.cachedSourceLanguageCode,
    DateTime Function()? clock,
    String Function()? idGenerator,
    this.repairInterval = const Duration(seconds: 30),
    this.fullRepairInterval = const Duration(minutes: 5),
    this.isHidden = _shown,
  })  : _clock = clock ?? DateTime.now,
        _idGenerator = idGenerator ?? createRandomUuidV4 {
    if (repairInterval <= Duration.zero ||
        fullRepairInterval < repairInterval) {
      throw ArgumentError('Invalid chat repair interval.');
    }
    _relay = _newRelay();
  }

  final OperationalChatStore store;
  final OperationalChatGateway remote;
  final bool Function() isCurrentSession;
  final Future<bool> Function() networkAvailable;
  final String? Function() cachedSourceLanguageCode;

  /// How often to look for messages Realtime did not announce.
  final Duration repairInterval;

  /// How often to read everything again, which also finds removed messages.
  final Duration fullRepairInterval;

  /// A web tab nobody looks at still gets announced messages, but looks for the
  /// others only every [fullRepairInterval] and reads everything again when it
  /// is shown.
  final bool Function() isHidden;
  static bool _shown() => false;
  final DateTime Function() _clock;
  final String Function() _idGenerator;
  late OperationalChatRelay _relay;
  StreamSubscription<ChatRemoteSignal>? _subscription;
  Future<ChatSyncOutcome>? _flight;
  Future<void>? _disposal;
  Timer? _timer;
  bool _closed = false;
  bool _foreground = true;
  bool _started = false;
  bool _online = false;
  bool _refreshRequested = true;
  bool _inboxRequested = false;

  /// Conversations a full refresh still has to read. An interrupted refresh goes
  /// on from here instead of starting again.
  Set<String>? _remaining;

  /// The last message time of each conversation when its history was last read.
  /// When that message is removed later, the time stays on the server and the
  /// message never arrives here, so there is nothing to read again.
  final _historyReadAt = <String, DateTime?>{};
  final _arrived = <String>{};
  Future<void>? _arrival;
  bool _repairSocket = false;
  int _epoch = 0;
  int _invalidation = 0;
  int _refreshVersion = 0;
  int _socketRevision = 0;
  int _scheduleGeneration = 0;
  int _failures = 0;
  String _syncStage = 'idle';
  DateTime? _retryAt;
  DateTime? _nextRepairAt;
  DateTime? _nextFullRepairAt;
  DateTime? _nextWakeAt;
  DateTime? get nextWakeAt => _nextWakeAt;
  bool get _active => !_closed && _foreground && isCurrentSession();
  DateTime get _now => _clock().toUtc();
  bool _valid(int epoch) => _active && epoch == _epoch;

  String? get _source {
    final code = cachedSourceLanguageCode();
    return {'vi', 'en'}.contains(code) ? code : null;
  }

  OperationalChatRelay _newRelay() {
    final epoch = _epoch;
    return OperationalChatRelay(
        store: store,
        transport: remote,
        isCurrentOwner: () => _valid(epoch),
        canReachNetwork: () => _online,
        cachedSourceLanguageCode: () => _source,
        clock: _clock);
  }

  void start() {
    if (_closed || _started) return;
    _started = true;
    requestRefresh();
    unawaited(synchronize());
  }

  void requestRefresh({bool supersede = true}) {
    if (_closed) return;
    _refreshVersion++;
    if (supersede) _invalidation++;
    _refreshRequested = true;
    _remaining = null;
    _scheduleSafely();
  }

  void setForeground(bool foreground) {
    if (_closed || _foreground == foreground) return;
    _foreground = foreground;
    _epoch++;
    _relay.dispose();
    _relay = _newRelay();
    _online = false;
    _timer?.cancel();
    _nextWakeAt = null;
    _scheduleGeneration++;
    unawaited(_detachRealtime());
    if (foreground) {
      _retryAt = null;
      requestRefresh();
    }
  }

  Future<OperationalChatMessage> enqueue(
      {required String conversationId, required String rawText}) async {
    final code = _source;
    if (!_active || code == null) {
      throw StateError('Chat language profile required.');
    }
    final message = await _relay.enqueue(
        conversationId: conversationId,
        rawText: rawText,
        sourceLanguageCode: code);
    _retryNow();
    return message;
  }

  Future<OperationalChatMessage> enqueueAlbumImage({
    required String conversationId,
    required String sourcePhotoNoteId,
    required String localRelativePath,
    required String mimeType,
    required int byteSize,
    required List<OperationalChatImageLabel> labels,
  }) async {
    final code = _source;
    if (!_active || code == null) {
      throw StateError('Chat language profile required.');
    }
    final message = await _relay.enqueue(
      conversationId: conversationId,
      rawText: operationalChatAlbumImagePlaceholder,
      sourceLanguageCode: code,
      sourcePhotoNoteId: sourcePhotoNoteId,
      localImageRelativePath: localRelativePath,
      imageMimeType: mimeType,
      imageByteSize: byteSize,
      imageLabels: labels,
    );
    _retryNow();
    return message;
  }

  Future<bool> retryBlockedMessage(String messageId) async {
    final code = _source;
    if (!_active || code == null) {
      throw StateError('Chat language profile required.');
    }
    final requeued = await store.retryBlockedMessage(
      messageId,
      sourceLanguageCode: code,
      retryAt: _now,
      isCurrent: () => _active,
    );
    if (requeued) _retryNow();
    return requeued;
  }

  /// The user is waiting on this message, so an old backoff must not delay it.
  void _retryNow() {
    _retryAt = null;
    _failures = 0;
    _scheduleSafely();
    // A refresh in progress may still take seconds.
    if (_flight != null && _online && _active) unawaited(_sendDuringRefresh());
  }

  Future<void> _sendDuringRefresh() async {
    try {
      // The first call may join a round that had already chosen its messages.
      await _relay.synchronize();
      await _relay.synchronize();
    } catch (error) {
      _debug('failed_outbox (${error.runtimeType})');
    }
  }

  /// Clears the unread count here and on the owner's other devices.
  Future<void> markRead(String conversationId) async {
    await store.markConversationRead(conversationId);
    final readAt = (await store.readPositions())[conversationId];
    if (readAt == null || !_online || !_active) return;
    // The screen does not wait: a message that comes in meanwhile is read too.
    unawaited(_sendReadPosition(conversationId, readAt));
  }

  Future<void> _sendReadPosition(String conversationId, DateTime readAt) async {
    try {
      await remote.markRead(conversationId, readAt);
    } catch (error) {
      // The next look at the conversation list sends it again.
      _debug('failed_mark_read (${error.runtimeType})');
    }
  }

  Future<void> invalidateAlbumImageShares(String sourcePhotoNoteId) async {
    if (!_active) throw StateError('No active chat owner.');
    await store.enqueueAlbumImageInvalidation(sourcePhotoNoteId,
        createdAt: _now);
    _scheduleSafely();
  }

  Future<Uint8List> downloadAlbumImage(OperationalChatAlbumImage image) async {
    if (!_active || !image.available) {
      throw StateError('Album image is unavailable.');
    }
    return remote.downloadAlbumImage(image);
  }

  Future<ChatConversation> openDirectChat(String peerId) async {
    if (!_active || _source == null) {
      throw StateError('Chat language profile required.');
    }
    final epoch = _epoch;
    if (!await networkAvailable().timeout(const Duration(seconds: 3)) ||
        !_valid(epoch)) {
      throw const ChatRelayException(ChatRelayFailureKind.retryable);
    }
    final conversation = await remote.openDirectChat(peerId);
    if (!_valid(epoch)) throw const ChatRefreshSuperseded();
    final revision = store.revision;
    await store.applyConversationRefresh(
        conversations: [conversation],
        capturedIds: {},
        visibleIds: {conversation.id},
        expectedRevision: revision,
        isCurrent: () => _valid(epoch));
    requestRefresh();
    return conversation;
  }

  Future<ChatConversation> createSocialChatGroup({
    required String title,
    required List<String> memberIds,
  }) async {
    if (!_active || _source == null) {
      throw StateError('Chat language profile required.');
    }
    final epoch = _epoch;
    if (!await networkAvailable().timeout(const Duration(seconds: 3)) ||
        !_valid(epoch)) {
      throw const ChatRelayException(ChatRelayFailureKind.retryable);
    }
    final conversation = await remote.createSocialChatGroup(
      title: title,
      memberIds: memberIds,
      requestId: _idGenerator(),
    );
    if (!_valid(epoch)) throw const ChatRefreshSuperseded();
    final revision = store.revision;
    await store.applyConversationRefresh(
      conversations: [conversation],
      capturedIds: const {},
      visibleIds: {conversation.id},
      expectedRevision: revision,
      isCurrent: () => _valid(epoch),
    );
    requestRefresh();
    return conversation;
  }

  Future<List<SocialChatMember>> socialChatGroupMembers(
      Set<String> conversationIds) async {
    if (!_active || _source == null) {
      throw StateError('Chat language profile required.');
    }
    final epoch = _epoch;
    if (!await networkAvailable().timeout(const Duration(seconds: 3)) ||
        !_valid(epoch)) {
      throw const ChatRelayException(ChatRelayFailureKind.retryable);
    }
    final members = await remote.fetchSocialChatGroupMembers(conversationIds);
    if (!_valid(epoch)) throw const ChatRefreshSuperseded();
    return members;
  }

  Future<ChatConversation> renameSocialChatGroup(
      String conversationId, String title) async {
    if (!_active || _source == null) {
      throw StateError('Chat language profile required.');
    }
    final epoch = _epoch;
    if (!await networkAvailable().timeout(const Duration(seconds: 3)) ||
        !_valid(epoch)) {
      throw const ChatRelayException(ChatRelayFailureKind.retryable);
    }
    final conversation =
        await remote.renameSocialChatGroup(conversationId, title);
    if (!_valid(epoch)) throw const ChatRefreshSuperseded();
    final revision = store.revision;
    await store.applyConversationRefresh(
      conversations: [conversation],
      capturedIds: const {},
      visibleIds: {conversation.id},
      expectedRevision: revision,
      isCurrent: () => _valid(epoch),
    );
    requestRefresh();
    return conversation;
  }

  Future<ChatConversation> closeSocialChatGroup(String conversationId) async {
    if (!_active || _source == null) {
      throw StateError('Chat language profile required.');
    }
    final epoch = _epoch;
    if (!await networkAvailable().timeout(const Duration(seconds: 3)) ||
        !_valid(epoch)) {
      throw const ChatRelayException(ChatRelayFailureKind.retryable);
    }
    final conversation = await remote.closeSocialChatGroup(conversationId);
    if (!_valid(epoch)) throw const ChatRefreshSuperseded();
    final revision = store.revision;
    await store.applyConversationRefresh(
      conversations: [conversation],
      capturedIds: const {},
      visibleIds: {conversation.id},
      expectedRevision: revision,
      isCurrent: () => _valid(epoch),
    );
    requestRefresh();
    return conversation;
  }

  Future<void> leaveSocialChatGroup(String conversationId) async {
    if (!_active || _source == null) {
      throw StateError('Chat language profile required.');
    }
    final epoch = _epoch;
    if (!await networkAvailable().timeout(const Duration(seconds: 3)) ||
        !_valid(epoch)) {
      throw const ChatRelayException(ChatRelayFailureKind.retryable);
    }
    await remote.leaveSocialChatGroup(conversationId);
    if (!_valid(epoch)) throw const ChatRefreshSuperseded();
    final revision = store.revision;
    await store.applyConversationRefresh(
      conversations: const [],
      capturedIds: {conversationId},
      visibleIds: const {},
      expectedRevision: revision,
      isCurrent: () => _valid(epoch),
    );
    requestRefresh();
  }

  Future<OperationalChatCorrection> proposeCorrection({
    required String messageId,
    required String proposedText,
    required String targetLanguageCode,
  }) async {
    if (!_active || _source == null) {
      throw StateError('Chat language profile required.');
    }
    final now = _now;
    final correction = OperationalChatCorrection(
      id: _idGenerator(),
      messageId: messageId,
      authorId: store.owner.userId,
      targetLanguageCode: targetLanguageCode,
      proposedText: proposedText,
      status: ChatCorrectionStatus.proposed,
      createdAt: now,
      updatedAt: now,
      syncStatus: ChatCorrectionSyncStatus.proposalPending,
      nextAttemptAt: now,
    );
    await store.enqueueCorrection(correction, isCurrent: () => _active);
    _scheduleSafely();
    return correction;
  }

  Future<void> decideCorrection(
      String correctionId, ChatCorrectionDecision decision) async {
    if (!_active || _source == null) {
      throw StateError('Chat language profile required.');
    }
    await store.queueCorrectionDecision(correctionId, decision, _now,
        isCurrent: () => _active);
    _scheduleSafely();
  }

  Future<OperationalChatAnnotation> proposeAnnotation({
    required String messageId,
    required String correctionId,
    required String spanText,
    required int spanStart,
    required int spanEnd,
    required ChatAnnotationType tagType,
    required String normalizedSource,
  }) async {
    if (!_active || _source == null) {
      throw StateError('Chat language profile required.');
    }
    final now = _now;
    final annotation = OperationalChatAnnotation(
      id: _idGenerator(),
      messageId: messageId,
      correctionId: correctionId,
      createdBy: store.owner.userId,
      spanText: spanText,
      spanStart: spanStart,
      spanEnd: spanEnd,
      tagType: tagType,
      normalizedSource: normalizedSource,
      createdAt: now,
      syncStatus: ChatAnnotationSyncStatus.pending,
      nextAttemptAt: now,
    );
    await store.enqueueAnnotation(annotation, isCurrent: () => _active);
    _scheduleSafely();
    return annotation;
  }

  Future<ChatSyncOutcome> synchronize() {
    if (!_active || (_retryAt != null && _now.isBefore(_retryAt!))) {
      return Future.value(ChatSyncOutcome.idle);
    }
    return _flight ??= _run(_epoch).whenComplete(() {
      _flight = null;
      _scheduleSafely();
    });
  }

  Future<ChatSyncOutcome> _run(int epoch) async {
    var full = false;
    void refreshAgain() {
      if (full || _refreshRequested) {
        _refreshRequested = true;
      } else {
        _inboxRequested = true;
      }
    }

    try {
      _syncStage = 'network';
      final available =
          await networkAvailable().timeout(const Duration(seconds: 3));
      if (!_valid(epoch)) return ChatSyncOutcome.idle;
      _online = available;
      if (!available) {
        await _detachRealtime();
        // The probe is local and free, and nothing announces a reconnect.
        _backoff(maxSeconds: 15);
        return ChatSyncOutcome.offline;
      }
      if (_subscription == null) {
        _syncStage = 'realtime_attach';
        _subscription = remote.signals.listen(_onSignal,
            onError: (Object _) => _onSignal(ChatRemoteSignal.disconnected),
            onDone: () => _onSignal(ChatRemoteSignal.disconnected));
      } else if (_repairSocket) {
        _syncStage = 'realtime_restart';
        final socketRevision = _socketRevision;
        await remote.restartRealtime();
        if (!_valid(epoch)) return ChatSyncOutcome.idle;
        _repairSocket = socketRevision != _socketRevision;
      }

      _syncStage = 'image_invalidation_outbox';
      await _drainAlbumImageInvalidations(epoch);
      if (!_valid(epoch)) return ChatSyncOutcome.idle;
      _syncStage = 'outbox';
      await _relay.synchronize(); // raw outbox before potentially slow history
      if (!_valid(epoch)) return ChatSyncOutcome.idle;
      _syncStage = 'correction_outbox';
      await _drainCorrections(epoch);
      if (!_valid(epoch)) return ChatSyncOutcome.idle;
      _syncStage = 'annotation_outbox';
      await _drainAnnotations(epoch);
      if (!_valid(epoch)) return ChatSyncOutcome.idle;
      full = _refreshRequested || (!isHidden() && _due(_nextFullRepairAt));
      if (full || _inboxRequested || _due(_nextRepairAt)) {
        final refreshVersion = _refreshVersion;
        _inboxRequested = false;
        await _refresh(epoch, full: full);
        if (!_valid(epoch)) return ChatSyncOutcome.idle;
        _refreshRequested = refreshVersion != _refreshVersion;
        _nextRepairAt =
            _now.add(isHidden() ? fullRepairInterval : repairInterval);
        if (full) _nextFullRepairAt = _now.add(fullRepairInterval);
      }
      if (!_repairSocket) {
        _retryAt = null;
        _failures = 0;
      }
      _syncStage = 'idle';
      return ChatSyncOutcome.synchronized;
    } on ChatRefreshSuperseded {
      refreshAgain();
      return ChatSyncOutcome.superseded;
    } catch (error) {
      _debug('failed_$_syncStage (${error.runtimeType})');
      if (_valid(epoch)) {
        refreshAgain();
        _backoff();
      }
      return ChatSyncOutcome.failed;
    }
  }

  bool _due(DateTime? at) => at == null || !_now.isBefore(at);

  void _debug(String event) {
    assert(() {
      developer.log('Operational chat sync: $event', name: 'capy.chat.sync');
      return true;
    }());
  }

  /// Fetches the new messages of the conversations Realtime named, without waiting
  /// for a refresh and without reading the rest of the history again.
  Future<void> _receive() =>
      _arrival ??= _receiveArrived(_epoch).whenComplete(() {
        _arrival = null;
        if (_arrived.isNotEmpty && _online && _active) unawaited(_receive());
      });

  Future<void> _receiveArrived(int epoch) async {
    try {
      while (_arrived.isNotEmpty) {
        if (!_valid(epoch) || !_online) return;
        final id = _arrived.first;
        _arrived.remove(id);
        if (!(await store.conversations()).any((c) => c.id == id)) {
          _inboxRequested = true;
          _scheduleSafely();
          continue;
        }
        // Messages can become visible slightly out of order.
        final after = (await store.newestSentAt())[id]
            ?.subtract(const Duration(minutes: 1));
        if (!_valid(epoch)) return;
        final messages = await remote.fetchNewMessages(id, after);
        if (!_valid(epoch)) return;
        await store.mergeNewMessages(messages, isCurrent: () => _valid(epoch));
      }
    } catch (error) {
      _debug('failed_new_messages (${error.runtimeType})');
      if (!_valid(epoch)) return;
      _arrived.clear();
      requestRefresh(supersede: false);
    }
  }

  /// Reads the conversation list, then the history of every conversation, or of
  /// those with a message this device does not have when not [full].
  Future<void> _refresh(int epoch, {required bool full}) async {
    final invalidation = _invalidation;
    bool current() => _valid(epoch) && invalidation == _invalidation;
    var revision = store.revision;
    _syncStage = 'conversation_cache_read';
    final captured = (await store.conversations()).map((c) => c.id).toSet();
    _syncStage = 'conversation_fetch';
    final inventory = await remote.fetchConversations();
    if (!current()) throw const ChatRefreshSuperseded();
    _syncStage = 'conversation_visibility';
    final listed = inventory.map((c) => c.id).toSet();
    final visible = await _stillVisible(
        listed, captured, (ids) => remote.visibleConversationIds(ids));
    _syncStage = 'conversation_commit';
    await store.applyConversationRefresh(
        conversations: inventory,
        capturedIds: captured,
        visibleIds: visible,
        expectedRevision: revision,
        isCurrent: current);
    await _syncReadPositions(epoch);
    if (!current()) throw const ChatRefreshSuperseded();
    final Set<String> pending;
    if (full) {
      pending = _remaining ??= {...visible};
    } else {
      final newest = await store.newestSentAt();
      pending = {
        for (final conversation in inventory)
          if (!captured.contains(conversation.id) ||
              conversation.lastMessageAt != null &&
                  _historyReadAt[conversation.id] !=
                      conversation.lastMessageAt &&
                  (newest[conversation.id]
                          ?.isBefore(conversation.lastMessageAt!) ??
                      true))
            conversation.id
      };
    }
    final lastMessageAt = {for (final c in inventory) c.id: c.lastMessageAt};
    for (final conversation in await store.conversations()) {
      if (!pending.contains(conversation.id)) continue;
      if (!current()) throw const ChatRefreshSuperseded();
      revision = store.revision;
      _syncStage = 'history_cache_read';
      final cachedIds = (await store.messages(conversation.id))
          .where((m) => m.sendStatus == ChatSendStatus.sent)
          .map((m) => m.id)
          .toSet();
      _syncStage = 'history_fetch';
      final history = await remote.fetchHistory(conversation.id);
      if (!current()) throw const ChatRefreshSuperseded();
      _syncStage = 'history_visibility';
      final visibleIds = await _stillVisible(history.map((m) => m.id).toSet(),
          cachedIds, (ids) => remote.visibleCachedIds(conversation.id, ids));
      _syncStage = 'history_commit';
      await store.applyHistoryRefresh(
          conversationId: conversation.id,
          messages: history,
          capturedSentIds: cachedIds,
          visibleIds: visibleIds,
          expectedRevision: revision,
          isCurrent: current);
      _syncStage = 'translation_fetch';
      final translations = await remote.fetchTranslations(conversation.id);
      if (!current()) throw const ChatRefreshSuperseded();
      if (translations.isNotEmpty) {
        _syncStage = 'translation_commit';
        await store.mergeTranslations(
            conversationId: conversation.id,
            translations: translations,
            isCurrent: current);
      }
      if (conversation.isDirect) {
        _syncStage = 'correction_fetch';
        final corrections = await remote.fetchCorrections(conversation.id);
        if (!current()) throw const ChatRefreshSuperseded();
        if (corrections.isNotEmpty) {
          _syncStage = 'correction_commit';
          await store.mergeCorrections(
              conversationId: conversation.id,
              corrections: corrections,
              isCurrent: current);
        }
        _syncStage = 'annotation_fetch';
        final annotations = await remote.fetchAnnotations(conversation.id);
        if (!current()) throw const ChatRefreshSuperseded();
        if (annotations.isNotEmpty) {
          _syncStage = 'annotation_commit';
          await store.mergeAnnotations(
              conversationId: conversation.id,
              annotations: annotations,
              isCurrent: current);
        }
      }
      _historyReadAt[conversation.id] = lastMessageAt[conversation.id];
      pending.remove(conversation.id);
    }
    if (!current()) throw const ChatRefreshSuperseded();
    if (full) _remaining = null;
  }

  /// What was just fetched is visible. Only what is cached and did not come along
  /// needs a second look before it is removed here.
  Future<Set<String>> _stillVisible(Set<String> fetched, Set<String> cached,
      Future<Set<String>> Function(Set<String>) verify) async {
    final missing = cached.difference(fetched);
    return missing.isEmpty ? fetched : fetched.union(await verify(missing));
  }

  /// Unread counts are a convenience: without them messages still arrive.
  Future<void> _syncReadPositions(int epoch) async {
    _syncStage = 'read_positions';
    try {
      final known = await remote.fetchReadPositions();
      if (!_valid(epoch)) return;
      await store.applyReadPositions(known, isCurrent: () => _valid(epoch));
      for (final MapEntry(key: id, value: at)
          in (await store.readPositions()).entries) {
        if (!_valid(epoch)) return;
        if (known[id]?.isBefore(at) ?? true) await remote.markRead(id, at);
      }
    } on ChatRelayException catch (error) {
      _debug('failed_read_positions (${error.kind.name})');
    }
  }

  Future<void> _drainCorrections(int epoch) async {
    final pending = await store.dueCorrections(_now);
    for (final correction in pending) {
      if (!_valid(epoch) || !_online) return;
      try {
        final OperationalChatCorrection ack;
        if (correction.syncStatus == ChatCorrectionSyncStatus.proposalPending) {
          ack = await remote.proposeCorrection(correction);
        } else {
          ack = await remote.resolveCorrection(
              correction.id, correction.pendingDecision!);
        }
        if (!_valid(epoch)) return;
        await store.mergeCorrectionAck(ack, isCurrent: () => _valid(epoch));
      } catch (error) {
        if (!_valid(epoch)) return;
        final blocked = error is FormatException ||
            (error is ChatRelayException &&
                error.kind == ChatRelayFailureKind.denied) ||
            correction.attemptCount >= 3;
        final seconds = (5 << correction.attemptCount).clamp(5, 120);
        await store.failCorrection(correction,
            blocked: blocked,
            retryAt: _now.add(Duration(seconds: seconds)),
            isCurrent: () => _valid(epoch));
      }
    }
  }

  Future<void> _drainAlbumImageInvalidations(int epoch) async {
    final pending = await store.dueAlbumImageInvalidations(_now);
    for (final item in pending) {
      if (!_valid(epoch) || !_online) return;
      try {
        await remote.invalidateAlbumImages(item.photoNoteId);
        if (!_valid(epoch)) return;
        await store.completeAlbumImageInvalidation(item.photoNoteId);
      } catch (error) {
        if (!_valid(epoch)) return;
        final permanent = error is FormatException ||
            (error is ChatRelayException &&
                error.kind == ChatRelayFailureKind.denied);
        // Revoking access is a durable obligation, not a best-effort send.
        // Keep retrying transient failures with a capped delay, across restarts.
        final seconds = (2 << item.attemptCount.clamp(0, 8)).clamp(2, 300);
        await store.failAlbumImageInvalidation(
          item.photoNoteId,
          attemptCount: item.attemptCount,
          retryAt: _now.add(Duration(seconds: seconds)),
          blocked: permanent,
        );
      }
    }
  }

  Future<void> _drainAnnotations(int epoch) async {
    final pending = await store.dueAnnotations(_now);
    for (final annotation in pending) {
      if (!_valid(epoch) || !_online) return;
      try {
        final ack = await remote.proposeAnnotation(annotation);
        if (!_valid(epoch)) return;
        await store.mergeAnnotationAck(ack, isCurrent: () => _valid(epoch));
      } catch (error) {
        if (!_valid(epoch)) return;
        final blocked = error is FormatException ||
            (error is ChatRelayException &&
                error.kind == ChatRelayFailureKind.denied) ||
            annotation.attemptCount >= 3;
        final seconds = (5 << annotation.attemptCount).clamp(5, 120);
        await store.failAnnotation(annotation,
            blocked: blocked,
            retryAt: _now.add(Duration(seconds: seconds)),
            isCurrent: () => _valid(epoch));
      }
    }
  }

  void _onSignal(ChatRemoteSignal signal) {
    if (!_active || !_online) return;
    switch (signal.kind) {
      case ChatRemoteSignalKind.newMessage:
        _arrived.add(signal.conversationId!);
        unawaited(_receive());
      case ChatRemoteSignalKind.read:
        final epoch = _epoch;
        store.applyReadPositions({signal.conversationId!: signal.readAt!},
            isCurrent: () => _valid(epoch)).ignore();
      case ChatRemoteSignalKind.inbox:
        _inboxRequested = true;
        _scheduleSafely();
      case ChatRemoteSignalKind.disconnected:
        _socketRevision++;
        _repairSocket = true;
        _backoff();
        requestRefresh(supersede: false);
      case ChatRemoteSignalKind.connected:
        _repairSocket = false;
        _retryAt = null;
        _failures = 0;
        requestRefresh(supersede: false);
      case ChatRemoteSignalKind.translated:
        requestRefresh(supersede: false);
      case ChatRemoteSignalKind.changed:
        requestRefresh();
    }
  }

  void _backoff({int maxSeconds = 300}) {
    _retryAt = _now.add(
        Duration(seconds: (2 << _failures.clamp(0, 7)).clamp(2, maxSeconds)));
    _failures = (_failures + 1).clamp(0, 8);
  }

  Future<void> _detachRealtime() async {
    final subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
  }

  void _scheduleSafely() {
    unawaited(_schedule().catchError((Object _) {
      if (!_active || !_started) return;
      _backoff();
      _timer?.cancel();
      _nextWakeAt = _retryAt;
      _timer =
          Timer(_retryAt!.difference(_now), () => unawaited(synchronize()));
    }));
  }

  Future<void> _schedule() async {
    final generation = ++_scheduleGeneration;
    _timer?.cancel();
    _nextWakeAt = null;
    if (!_started || !_active || _flight != null) return;
    final now = _now;
    var deadline = _refreshRequested || _inboxRequested
        ? now.add(const Duration(milliseconds: 150))
        : (_nextRepairAt ?? now);
    final source = _source;
    if (source != null) {
      final pending =
          await store.nextPendingAt(now, sourceLanguageCode: source);
      if (pending != null && pending.isBefore(deadline)) deadline = pending;
      final correctionPending = await store.nextCorrectionPendingAt(now);
      if (correctionPending != null && correctionPending.isBefore(deadline)) {
        deadline = correctionPending;
      }
      final annotationPending = await store.nextAnnotationPendingAt(now);
      if (annotationPending != null && annotationPending.isBefore(deadline)) {
        deadline = annotationPending;
      }
    }
    if (generation != _scheduleGeneration ||
        !_started ||
        !_active ||
        _flight != null) {
      return;
    }
    if (_retryAt != null && deadline.isBefore(_retryAt!)) deadline = _retryAt!;
    final minimum = _now.add(const Duration(milliseconds: 10));
    if (deadline.isBefore(minimum)) deadline = minimum;
    _nextWakeAt = deadline;
    _timer = Timer(deadline.difference(_now), () => unawaited(synchronize()));
  }

  Future<void> dispose() => _disposal ??= _dispose();
  Future<void> _dispose() async {
    _closed = true;
    _epoch++;
    _scheduleGeneration++;
    _relay.dispose();
    _timer?.cancel();
    _nextWakeAt = null;
    await _detachRealtime();
    await _flight;
    await _arrival;
    await remote.dispose();
  }
}
