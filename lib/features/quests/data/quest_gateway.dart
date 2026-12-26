import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/supabase_service.dart';
import '../domain/quest_models.dart';

/// The server measures progress and pays; the client only reads and claims.
abstract interface class QuestGateway {
  Future<QuestBoard> load(String ownerId);
  Future<QuestBoard> claim(String ownerId, Quest quest);
}

class SupabaseQuestGateway implements QuestGateway {
  SupabaseQuestGateway({SupabaseClient? client})
      : _client = client ?? SupabaseService.client;

  final SupabaseClient _client;

  @override
  Future<QuestBoard> load(String ownerId) async => QuestBoard.fromJson(
        await _client.rpc('get_quest_board'),
        ownerId: ownerId,
      );

  /// Safe to repeat: the server pays one claim per quest and period.
  @override
  Future<QuestBoard> claim(String ownerId, Quest quest) async =>
      QuestBoard.fromJson(
        await _client.rpc('claim_quest', params: {
          'p_quest_id': quest.id,
          'p_period': quest.period,
        }),
        ownerId: ownerId,
      );
}
