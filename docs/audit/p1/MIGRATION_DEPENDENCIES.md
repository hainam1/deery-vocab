# Production catch-up migration dependency graph

The graph describes the 36 local versions absent from production history on 2026-12-06. Edges point from each missing migration to earlier source migrations that supply its contracts. Common Supabase schemas and the base users/friends/storage surfaces are inherited where applicable. An edge can describe SQL creation prerequisites or behavior that must already be established at runtime. The right column identifies the distinction where it matters. This is a static review against live metadata. No replay against a database clone was performed.

| Version and SQL | Earlier dependencies | Change and runtime prerequisites |
|---|---|---|
| [20260914120000](../../../supabase/migrations/20260914120000_add_chat_language_profiles.sql) | 20260725204011, 20260730151830, 20260806081825 | Creates owner-scoped language profiles and language-aware 11-argument onboarding overloads. |
| [20260915120000](../../../supabase/migrations/20260915120000_add_operational_chat_security.sql) | 20260914120000, 20260725204011 | Creates chat tables, member/message/translation/correction guards, direct-chat RPCs, friend acceptance trigger, and publication membership. |
| [20260917120000](../../../supabase/migrations/20260917120000_merge_onboarding_language_contracts.sql) | 20260914120000, 20260916120000 | Creates the 13-argument onboarding overload that calls both existing helpers. The 0916 prerequisite is already applied. |
| [20260918120000](../../../supabase/migrations/20260918120000_add_chat_translation_queue_claim.sql) | 20260915120000 | Expands translation records and creates provider state, queue triggers and claim/complete/fail RPCs. |
| [20260918125000](../../../supabase/migrations/20260918125000_enable_chat_translation_wakeup_extensions.sql) | None in the migration chain | Enables managed pg_net in extensions. Production does not have pg_net installed. |
| [20260918130000](../../../supabase/migrations/20260918130000_add_chat_translation_worker_wakeup.sql) | 20260918120000, 20260918125000, 20260828173421 | Adds queue wakeup and cron recovery. Requires pg_net, pg_cron, Vault entries, and a deployed worker at runtime. |
| [20260920120000](../../../supabase/migrations/20260920120000_add_chat_correction_resolution_audit.sql) | 20260915120000 | Extends correction state, creates correction audit events/triggers and resolution RPC. |
| [20260920130000](../../../supabase/migrations/20260920130000_add_chat_manual_span_annotations.sql) | 20260915120000 | Creates manual phrase annotations, validation and publication membership. |
| [20260921120000](../../../supabase/migrations/20260921120000_add_vilao_chat_translation_v2.sql) | 20260918120000, 20260918130000 | Adds ViLao v2 enqueue/claim/wake logic. Operationally requires the wakeup infrastructure and a worker configured for v2. |
| [20260922120000](../../../supabase/migrations/20260922120000_add_friend_management_contract.sql) | 20260725204011, 20260730145012, 20260801072258, 20260915120000 | Backfills friend timestamps, adds discovery tables/RPCs and Realtime. Builds on the existing friend guard for the combined contract and replaces profile and phone RPC behavior. |
| [20260923120000](../../../supabase/migrations/20260923120000_accept_supabase_auth_phone_format.sql) | 20260922120000 | Replaces four phone/discovery RPCs using prior discovery tables/helpers and Auth phone rows. |
| [20260924120000](../../../supabase/migrations/20260924120000_add_verified_account_contacts.sql) | 20260922120000, 20260923120000, 20260914120000, 20260916120000, 20260917120000, 20260827203358 | Creates account contact/history/snapshot/promotion tables and sync, visibility, search, friendship and onboarding hooks. Replaces multiple onboarding overloads and builds on the prior verified contact/discovery behavior. |
| [20260928120000](../../../supabase/migrations/20260928120000_add_daily_mission_contract.sql) | 20260725204011 | Adds timezone settings and immutable daily mission table, policy and guard. |
| [20260928130000](../../../supabase/migrations/20260928130000_ensure_daily_mission.sql) | 20260928120000 | Adds persisted target fields, ensures one mission per user/day, and exposes the RPC. |
| [20260928140000](../../../supabase/migrations/20260928140000_enable_users_realtime.sql) | 20260725204011 | Publishes existing users table if the managed publication exists. |
| [20260929132557](../../../supabase/migrations/20260929132557_add_chat_album_image_shares.sql) | 20260915120000, 20260921120000, 20260903120000 | Adds chat image fields, modifies message and translation guards, inserts the chat image Storage bucket and policies, and adds note-deletion invalidation. |
| [20260929143000](../../../supabase/migrations/20260929143000_add_chat_album_image_labels.sql) | 20260929132557 | Adds label JSON to chat image messages, validator and updated message guard. |
| [20260930130000](../../../supabase/migrations/20260930130000_restore_chat_label_validator_execute.sql) | 20260929143000 | Restores authenticated EXECUTE on the label validator used during client writes. |
| [20260930160000](../../../supabase/migrations/20260930160000_add_lesson_completion_sync.sql) | 20260928120000, 20260928130000 | Creates lesson completion receipts, immutable payload guard and sync RPC, keyed to the daily mission. |
| [20261001014150](../../../supabase/migrations/20261001014150_harden_friend_client_writes.sql) | 20260725204011, 20260910120000 | Changes friend grants and read policy and revokes capture routine execution. SQL stands on its own. As a rollout boundary it needs 20260922120000 RPCs first if existing users need to write friends. |
| [20261001014152](../../../supabase/migrations/20261001014152_validate_chat_image_payloads.sql) | 20260929143000 | Tightens label and image payload validation using the existing image shape. |
| [20261001014515](../../../supabase/migrations/20261001014515_order_library_change_feed.sql) | 20260910120000 | Replaces change capture with serialized owner ordering and revokes public/anon/authenticated EXECUTE. |
| [20261001014725](../../../supabase/migrations/20261001014725_retry_chat_image_cleanup.sql) | 20260929132557 | Replaces album-image invalidation RPC with retry-safe cleanup behavior. |
| [20261004120000](../../../supabase/migrations/20261004120000_settle_lesson_rewards.sql) | 20260930160000, 20260928120000, 20260928130000 | Extends receipts, creates reward ledger and lesson streak days, replaces receipt RPC and two streak helpers. Conflicts with the already-applied later 20261008130000 helper behavior unless reconciled. |
| [20261004130000](../../../supabase/migrations/20261004130000_add_weekly_yuzu_leaderboard.sql) | 20261004120000, 20260928120000, 20260725204011 | Weekly leaderboard reads reward ledger, friend graph, profiles and timezone settings. |
| [20261008120000](../../../supabase/migrations/20261008120000_add_period_yuzu_leaderboard.sql) | 20261004120000, 20260928120000, 20260725204011 | Creates period leaderboard using the reward ledger, timezone settings and friend graph. The weekly RPC is a separate caller contract. |
| [20261008173000](../../../supabase/migrations/20261008173000_rank_wallet_and_earned_coins.sql) | 20261008120000, 20261004120000, 20260928120000 | Replaces period ranking with wallet total and settled earnings for bounded periods. |
| [20261013120000](../../../supabase/migrations/20261013120000_add_teacher_identity_contract.sql) | 20260924120000, 20260914120000, 20260916120000 | Creates teacher role/profile/audit and verification routines; replaces verified onboarding helper for teacher role. |
| [20261013130000](../../../supabase/migrations/20261013130000_harden_teacher_verification_service_auth.sql) | 20261013120000 | Replaces teacher verification authorization using service role claim checks. |
| [20261013140000](../../../supabase/migrations/20261013140000_add_learning_groups.sql) | 20261013120000, 20260725204011 | Creates learning groups, memberships, invites, announcements, moderation and throttling, RPCs and publication membership. Uses extensions.digest from pgcrypto; production already has it in extensions. |
| [20261017120000](../../../supabase/migrations/20261017120000_add_learning_group_chat.sql) | 20261013140000, 20260915120000, 20260918120000, 20260920120000, 20260920130000, 20260921120000 | Links learning groups to conversations, syncs members, adds moderation RPCs, and replaces permission and translation claim logic. |
| [20261020120000](../../../supabase/migrations/20261020120000_add_learning_group_management_reads.sql) | 20261013140000, 20261013120000 | Adds invite status and moderation history RPCs using group membership and teacher checks. |
| [20261020130000](../../../supabase/migrations/20261020130000_add_learning_group_assignments.sql) | 20261013140000, 20261017120000, 20260930160000 | Creates private task, vocabulary sharing and progress tables, receipt projection and revocation triggers, and management RPCs. Preserves group moderation event vocabulary from the preceding group-chat contract. |
| [20261021110000](../../../supabase/migrations/20261021110000_add_gemini_chat_translation_v3.sql) | 20261017120000, 20260921120000, 20260918130000 | Adds Gemini v3 enqueue/claim/wake logic. Requires shared wakeup infrastructure and worker deployed/configured for v3 to process jobs. |
| [20261021120000](../../../supabase/migrations/20261021120000_add_social_group_chat.sql) | 20261017120000, 20261021110000, 20260914120000, 20260922120000 | Adds social conversation shape and RPCs and replaces membership, send, and translation claim routing. |
| [20261022120000](../../../supabase/migrations/20261022120000_complete_social_group_beta.sql) | 20261021120000, 20261013140000, 20260914120000 | Adds social close/lifecycle fields and audit table and replaces or adds member list, rename, close, and leave RPCs. |

## Named object changes

Names below index the source DDL for each version, including tables, routines, policies, indexes, triggers, columns and constraints. Repeated routine names can be differently typed overloads. Grants, data changes, and dynamically generated statements also appear in the linked SQL and the dependency table.

### 
20260914120000

- create, alter — table: public.user_language_profiles
- create — function: private.touch_user_language_profile_updated_at
- create — trigger: touch_user_language_profile_updated_at
- create — policy: "users manage their own language profile"
- create — function: private.complete_onboarding_for_current_user
- create — function: public.complete_onboarding

### 
20260915120000

- create — function: private.guard_chat_friend_acceptance
- create — trigger: guard_chat_friend_acceptance
- create, alter — table: public.chat_conversations
- create, alter — table: public.chat_members
- create, alter — table: public.chat_operational_messages
- create, alter — table: public.chat_translations
- create, alter — table: public.chat_corrections
- create — index: chat_members_active_owner
- create — index: chat_messages_conversation_order
- create — index: chat_translations_retry
- create — index: chat_corrections_message_order
- create — function: private.guard_chat_member
- create — trigger: guard_chat_member
- create — function: private.guard_chat_raw_message
- create — trigger: guard_chat_raw_message
- create — function: private.is_active_chat_member
- create — function: private.can_read_chat_message
- create — function: private.can_insert_chat_message
- create — function: private.can_propose_chat_correction
- create — function: private.open_direct_chat
- create — function: public.open_direct_chat
- create — function: private.validate_chat_derived_record
- create — trigger: validate_chat_translation
- create — trigger: validate_chat_correction
- create — function: private.touch_chat_conversation
- create — trigger: touch_chat_conversation
- create — policy: chat_conversation_member_read
- create — policy: chat_members_member_read
- create — policy: chat_message_member_read
- create — policy: chat_message_sender_insert
- create — policy: chat_translation_member_read
- create — policy: chat_correction_member_read
- create — policy: chat_correction_other_member_insert
- alter — publication: supabase_realtime

### 
20260917120000

- create/replace — function: public.complete_onboarding

### 
20260918120000

- alter — table: public.chat_translations
- create — index: chat_translations_processing_lease
- create — table: private.chat_translation_provider_state
- create/replace — function: private.validate_chat_derived_record
- create — function: private.guard_chat_translation_mutation
- create — trigger: guard_chat_translation_mutation
- create — function: private.enqueue_chat_translation_v1
- create — trigger: enqueue_chat_translation_v1
- create — function: public.claim_chat_translation
- create — function: public.complete_chat_translation
- create — function: public.fail_chat_translation
- add — column/constraint: claim_token
- add — column/constraint: lease_expires_at
- add — column/constraint: last_attempt_at
- add — column/constraint: updated_at
- add — column/constraint: chat_translations_attempt_count_check
- add — column/constraint: chat_translations_error_code_check
- add — column/constraint: chat_translations_queue_state_check
- add — column/constraint: chat_translations_updated_at_check

### 
20260918125000

- create — extension: pg_net

### 
20260918130000

- create — function: private.request_chat_translation_worker
- create — function: private.wake_chat_translation_worker_v1
- create — trigger: wake_chat_translation_worker_v1

### 
20260920120000

- alter — table: public.chat_corrections
- create — index: chat_corrections_one_proposed_per_author
- create, alter — table: public.chat_correction_events
- create — index: chat_correction_events_order
- create — function: private.stamp_chat_correction_updated_at
- create — trigger: zz_stamp_chat_correction_updated_at
- create — function: private.guard_chat_correction_event_mutation
- create — trigger: guard_chat_correction_event_mutation
- create — function: private.audit_chat_correction
- create — trigger: audit_chat_correction
- create — function: private.can_read_chat_correction_event
- create — policy: chat_correction_event_member_read
- create — function: public.resolve_chat_correction
- add — column/constraint: updated_at

### 
20260920130000

- create, alter — table: public.chat_slang_annotations
- create — index: chat_slang_annotations_message_order
- create — function: private.can_create_chat_slang_annotation
- create — function: private.guard_chat_slang_annotation
- create — trigger: guard_chat_slang_annotation
- create — policy: chat_slang_annotation_member_read
- create — policy: chat_slang_annotation_source_insert
- alter — publication: supabase_realtime

### 
20260921120000

- alter — table: public.chat_translations
- drop — trigger: enqueue_chat_translation_v1
- drop — trigger: wake_chat_translation_worker_v1
- create — function: private.enqueue_chat_translation_v2
- create — trigger: enqueue_chat_translation_v2
- create/replace — function: public.claim_chat_translation
- create/replace — function: private.wake_chat_translation_worker_v2
- create — trigger: wake_chat_translation_worker_v2
- add — column/constraint: chat_translations_provider_check

### 
20260922120000

- alter — table: public.friends
- create — index: friends_owner_status_page_idx
- create — index: friends_recipient_status_page_idx
- create — index: users_friend_email_lookup_idx
- create/replace — function: private.set_friend_server_timestamps
- drop, create — trigger: set_friend_server_timestamps
- create, alter — table: private.friend_discovery_settings
- create, alter — table: private.friend_discovery_events
- create — index: friend_discovery_events_owner_time_idx
- create, alter — table: private.friend_search_rate_limits
- create/replace — function: private.normalize_friend_username
- create/replace — function: private.normalize_friend_email
- create/replace — function: private.normalize_friend_phone
- create/replace — function: private.consume_friend_search_budget
- create/replace — function: private.reset_friend_contact_discovery
- drop, create — trigger: reset_friend_contact_discovery
- create/replace — function: public.get_my_friend_discovery_settings
- create/replace — function: public.sync_my_verified_friend_phone
- create/replace — function: public.update_my_friend_discovery_settings
- create/replace — function: public.search_friend
- create/replace — function: public.send_friend_request
- create/replace — function: public.respond_friend_request
- create/replace — function: public.list_friend_requests
- create/replace — function: public.list_accepted_friends
- create/replace — function: public.check_phone_available
- create/replace — function: public.get_public_profiles
- alter — publication: supabase_realtime
- add — column/constraint: updated_at
- add — column/constraint: responded_at
- add — column/constraint: friends_response_timestamps_check

### 
20260923120000

- create/replace — function: public.get_my_friend_discovery_settings
- create/replace — function: public.sync_my_verified_friend_phone
- create/replace — function: public.update_my_friend_discovery_settings
- create/replace — function: public.search_friend

### 
20260924120000

- alter — table: public.users
- create/replace — function: private.normalize_account_phone
- create, alter — table: private.account_contact_settings
- create, alter — table: private.account_contact_history
- create — index: account_contact_history_value_idx
- create, alter — table: private.subscription_contact_snapshots
- create, alter — table: private.promotion_redemptions
- create/replace — function: private.record_account_contact_change
- drop, create — trigger: record_account_contact_change
- create/replace — function: public.sync_my_verified_email
- create/replace — function: public.sync_my_verified_phone
- create/replace — function: public.get_my_account_contact_settings
- create/replace — function: public.update_my_account_contact_visibility
- create/replace — function: public.get_accepted_friend_contact
- create/replace — function: private.capture_subscription_contacts
- drop, create — trigger: capture_subscription_contacts
- create/replace — function: public.search_friend
- create/replace — function: private.complete_verified_onboarding
- create/replace — function: public.complete_onboarding
- create/replace — function: public.check_phone_available
- add — column/constraint: users_phone_e164_check

### 
20260928120000

- create/replace — function: private.is_supported_iana_time_zone
- alter — table: public.user_settings
- create, alter — table: public.daily_missions
- create/replace — function: private.reject_daily_mission_update
- create — trigger: trg_daily_missions_immutable
- create — policy: "users read their own daily missions"
- add — column/constraint: time_zone
- add — column/constraint: user_settings_time_zone_iana_check

### 
20260928130000

- alter — table: public.daily_missions
- create/replace — function: private.ensure_daily_mission_for_current_user
- create/replace — function: public.ensure_daily_mission
- add — column/constraint: starts_at
- add — column/constraint: ends_at
- add — column/constraint: next_day_ends_at
- add — column/constraint: daily_missions_boundary_order_check

### 
20260928140000

- alter — publication: supabase_realtime

### 
20260929132557

- alter — table: public.chat_operational_messages
- create — index: chat_album_image_source
- create/replace — function: private.guard_chat_raw_message
- create/replace — function: private.enqueue_chat_translation_v2
- create/replace — function: public.invalidate_my_chat_album_images
- create/replace — function: private.invalidate_chat_album_images_from_photo_note
- create — trigger: invalidate_chat_album_images_after_photo_note_delete
- drop, create — policy: "chat senders upload album images"
- drop, create — policy: "chat members read album images"
- drop, create — policy: "chat senders update album images"
- drop, create — policy: "chat senders delete album images"
- add — column/constraint: attachment_kind
- add — column/constraint: attachment_source_photo_note_id
- add — column/constraint: attachment_object_path
- add — column/constraint: attachment_mime_type
- add — column/constraint: attachment_byte_size
- add — column/constraint: attachment_available
- add — column/constraint: chat_operational_messages_attachment_kind_check
- add — column/constraint: chat_operational_messages_attachment_shape_check

### 
20260929143000

- alter — table: public.chat_operational_messages
- create/replace — function: private.valid_chat_album_image_labels
- create/replace — function: private.guard_chat_raw_message
- add — column/constraint: attachment_labels
- add — column/constraint: chat_operational_messages_attachment_shape_check

### 
20260930130000

- ACL — function: private.valid_chat_album_image_labels

### 
20260930160000

- create, alter — table: public.lesson_completion_receipts
- create — index: idx_lesson_completion_receipts_owner_accepted
- create/replace — function: private.reject_lesson_receipt_payload_update
- create — trigger: trg_lesson_completion_receipt_payload_immutable
- create — policy: "users read their own lesson completion receipts"
- create/replace — function: public.sync_lesson_completion

### 
20261001014150

- drop — policy: "users manage friend requests"
- drop, create — policy: "users view their friend connections"
- ACL — function: public.capture_library_change_event

### 
20261001014152

- create/replace — function: private.valid_chat_album_image_labels
- alter — table: public.chat_operational_messages
- add — column/constraint: chat_operational_messages_attachment_shape_check

### 
20261001014515

- create/replace — function: public.capture_library_change_event

### 
20261001014725

- create/replace — function: public.invalidate_my_chat_album_images

### 
20261004120000

- alter — table: public.lesson_completion_receipts
- create, alter — table: public.yuzu_reward_ledger
- create — index: idx_yuzu_reward_ledger_week_rank
- create, alter — table: public.lesson_streak_days
- create/replace — function: private.reject_reward_ledger_mutation
- create — trigger: trg_yuzu_reward_ledger_immutable
- create — trigger: trg_lesson_streak_days_immutable
- create — policy: "users read their own yuzu reward ledger"
- create — policy: "users read their own lesson streak days"
- create/replace — function: private.daily_lesson_reward_yuzu
- create/replace — function: private.recompute_lesson_streak
- create/replace — function: private.refresh_lesson_streak_on_new_mission
- create — trigger: trg_refresh_lesson_streak_on_new_mission
- create/replace — function: private.settle_lesson_completion
- create/replace — function: public.sync_lesson_completion
- add — column/constraint: completion_ordinal
- add — column/constraint: reward_timing
- add — column/constraint: weekly_yuzu
- add — column/constraint: lesson_completion_receipts_ordinal_check
- add — column/constraint: lesson_completion_receipts_owner_day_ordinal_key

### 
20261004130000

- create/replace — function: public.list_weekly_yuzu_leaderboard

### 
20261008120000

- create/replace — function: public.list_period_yuzu_leaderboard

### 
20261008173000

- create/replace — function: public.list_period_yuzu_leaderboard

### 
20261013120000

- alter — table: public.users
- create, alter — table: public.teacher_profiles
- create — index: teacher_profiles_verification_status_idx
- create — policy: teacher_profiles_owner_read
- create, alter — table: private.teacher_verification_events
- create/replace — function: private.record_teacher_verification_event
- create — trigger: record_teacher_verification_event
- create/replace — function: private.sync_teacher_profile_from_role
- create — trigger: sync_teacher_profile_from_role
- create/replace — function: private.is_verified_teacher
- create/replace — function: public.is_current_user_verified_teacher
- create/replace — function: public.set_teacher_verification
- create/replace — function: private.complete_verified_onboarding
- add — column/constraint: users_account_role_check

### 
20261013130000

- create/replace — function: public.set_teacher_verification

### 
20261013140000

- create — schema: extensions
- create — extension: pgcrypto
- create, alter — table: public.learning_groups
- create, alter — table: public.learning_group_members
- create — index: learning_group_single_owner
- create — index: learning_group_members_user_list
- create — index: learning_group_members_group_queue
- create, alter — table: public.learning_group_invites
- create — index: learning_group_one_live_invite
- create, alter — table: public.learning_group_announcements
- create — index: learning_group_announcements_list
- create, alter — table: private.learning_group_moderation_events
- create — index: learning_group_event_request_once
- create — index: learning_group_events_group_time
- create, alter — table: private.learning_group_join_rate_limits
- create/replace — function: private.is_learning_group_active_member
- create/replace — function: private.is_learning_group_visible_to_user
- create/replace — function: private.is_learning_group_owner_member
- create/replace — function: private.current_user_can_see_learning_group
- create/replace — function: private.current_user_is_active_learning_group_member
- create/replace — function: private.current_user_can_read_learning_group_member
- create — policy: learning_groups_member_read
- create — policy: learning_group_members_member_read
- create — policy: learning_group_announcements_member_read
- create/replace — function: public.get_my_learning_group_capabilities
- create/replace — function: public.list_my_learning_groups
- create/replace — function: public.create_learning_group
- create/replace — function: public.update_learning_group
- create/replace — function: public.archive_learning_group
- create/replace — function: public.rotate_learning_group_invite
- create/replace — function: public.revoke_learning_group_invite
- create/replace — function: public.request_learning_group_join
- create/replace — function: public.respond_learning_group_join
- create/replace — function: public.set_learning_group_member_mute
- create/replace — function: public.remove_learning_group_member
- create/replace — function: public.leave_learning_group
- create/replace — function: public.list_learning_group_members
- create/replace — function: public.create_learning_group_announcement
- create/replace — function: public.set_learning_group_announcement_pinned
- create/replace — function: public.list_learning_group_announcements
- alter — publication: supabase_realtime

### 
20261017120000

- alter — table: public.chat_conversations
- create/replace — function: private.guard_chat_member
- create — function: private.create_learning_group_chat
- create — trigger: create_learning_group_chat
- create — function: private.sync_learning_group_chat_member
- create — trigger: sync_learning_group_chat_member
- create/replace — function: private.is_active_chat_member
- create/replace — function: private.can_insert_chat_message
- create/replace — function: private.can_propose_chat_correction
- create/replace — function: public.claim_chat_translation
- create/replace — function: private.can_create_chat_slang_annotation
- create — function: private.guard_direct_chat_learning_feature
- create — trigger: aa_guard_direct_chat_correction
- create — trigger: aa_guard_direct_chat_annotation
- create/replace — function: public.resolve_chat_correction
- alter — table: private.learning_group_moderation_events
- create — function: public.moderate_learning_group_message
- add — column/constraint: learning_group_id
- add — column/constraint: chat_conversations_kind_check
- add — column/constraint: chat_conversations_shape_check
- add — column/constraint: chat_conversations_learning_group_key
- add — column/constraint: learning_group_moderation_events_action_check
- add — column/constraint: target_message_id
- add — column/constraint: learning_group_moderation_target_message_check

### 
20261020120000

- create — function: public.get_learning_group_invite_status
- create — function: public.list_learning_group_moderation_events

### 
20261020130000

- create, alter — table: private.learning_group_system_tasks
- create — index: learning_group_system_tasks_list
- create, alter — table: private.learning_group_vocabulary_shares
- create, alter — table: private.learning_group_vocabulary_progress
- create — index: learning_group_vocabulary_progress_overview
- alter — table: private.learning_group_moderation_events
- create — function: private.project_learning_group_vocabulary_receipt
- create — function: private.project_new_lesson_receipt_to_learning_groups
- create — trigger: project_lesson_receipt_to_learning_groups
- create — function: private.revoke_learning_group_vocabulary_on_membership_end
- create — trigger: revoke_learning_group_vocabulary_on_membership_end
- create — function: public.set_learning_group_vocabulary_sharing
- create — function: public.create_learning_group_system_task
- create — function: public.get_my_learning_group_vocabulary_sharing
- create — function: public.close_learning_group_system_task
- create — function: public.list_learning_group_system_tasks
- create — function: public.list_learning_group_learning_overview
- create — function: public.list_learning_group_student_vocabulary
- add — column/constraint: learning_group_moderation_events_action_check

### 
20261021110000

- drop — trigger: enqueue_chat_translation_v2
- drop — trigger: wake_chat_translation_worker_v2
- create — function: private.enqueue_chat_translation_v3
- create — trigger: enqueue_chat_translation_v3
- create/replace — function: public.claim_chat_translation
- create — function: private.wake_chat_translation_worker_v3
- create — trigger: wake_chat_translation_worker_v3

### 
20261021120000

- alter — table: public.chat_conversations
- create — index: chat_conversations_social_request_key
- create/replace — function: private.guard_chat_member
- create/replace — function: private.is_active_chat_member
- create/replace — function: private.can_insert_chat_message
- create — function: public.create_social_chat_group
- create — function: public.list_my_social_chat_groups
- create/replace — function: public.claim_chat_translation
- add — column/constraint: social_owner_id
- add — column/constraint: social_title
- add — column/constraint: social_creation_request_id
- add — column/constraint: chat_conversations_kind_check
- add — column/constraint: chat_conversations_social_title_check
- add — column/constraint: chat_conversations_shape_check

### 
20261022120000

- alter — table: public.chat_conversations
- create — table: private.social_chat_group_audit
- create — index: social_chat_group_audit_conversation_created
- create/replace — function: private.can_insert_chat_message
- create/replace — function: public.create_social_chat_group
- drop, create — function: public.list_my_social_chat_groups
- create — function: public.list_social_chat_group_members
- create — function: public.rename_social_chat_group
- create — function: public.close_social_chat_group
- create — function: public.leave_social_chat_group
- add — column/constraint: social_status
- add — column/constraint: chat_conversations_social_status_check
- add — column/constraint: chat_conversations_shape_check
