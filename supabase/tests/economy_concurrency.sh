#!/usr/bin/env bash
# Real parallel sessions against a DISPOSABLE local database container.
# Usage: bash supabase/tests/economy_concurrency.sh <db-container>
set -u
db="${1:?container name required}"
case "$db" in supabase_db_*) ;; *) echo 'Refusing a non-local container'; exit 2;; esac
u=eeeeeeee-2222-4000-8000-000000000001; v=eeeeeeee-2222-4000-8000-000000000002
sql(){ docker exec -i "$db" psql -U postgres -d postgres -X -At -v ON_ERROR_STOP=1 -c "$1" 2>&1; }
as(){ sql "SET request.jwt.claims='{\"sub\":\"$1\",\"role\":\"authenticated\"}'; SET request.jwt.claim.sub='$1'; SET ROLE authenticated; $2"; }
cleanup(){ sql "DELETE FROM auth.users WHERE id IN ('$u','$v')" >/dev/null; }
trap cleanup EXIT; cleanup; fail=0
check(){ if [ "$2" = "$3" ]; then echo "ok - $1"; else echo "FAILED: $1 (expected $3, got $2)"; fail=1; fi; }
sql "INSERT INTO auth.users(id,instance_id,aud,role,email,email_confirmed_at) VALUES ('$u','00000000-0000-0000-0000-000000000000','authenticated','authenticated','cu@c.test',now()),('$v','00000000-0000-0000-0000-000000000000','authenticated','authenticated','cv@c.test',now());
UPDATE public.users SET age=20 WHERE id IN ('$u','$v');
SELECT private.apply_coin_event(id,500,'lesson_reward','seed','seed') FROM public.users WHERE id IN ('$u','$v');
INSERT INTO public.friends(user_id,friend_id,status) VALUES ('$u','$v','accepted'),('$v','$u','accepted');" >/dev/null
for _ in 1 2 3 4 5 6 7 8; do as $u "SELECT 1 FROM public.purchase_shop_item('eeeeeeee-3333-4000-8000-000000000001','pet_miu',500)" >/dev/null & done; wait
check 'eight copies of one purchase charge once' "$(sql "SELECT total_coins||'/'||(SELECT count(*) FROM public.shop_purchases WHERE user_id='$u') FROM public.users WHERE id='$u'")" '100/1'
as $u "SELECT 1 FROM public.purchase_shop_item(gen_random_uuid(),'acc_bow_tie',140)" >/dev/null &
as $u "SELECT 1 FROM public.purchase_shop_item(gen_random_uuid(),'skill_double',80)" >/dev/null &
as $u "SELECT 1 FROM public.purchase_shop_item(gen_random_uuid(),'skill_shield',60)" >/dev/null &
wait
check 'parallel purchases cannot overspend' "$(sql "SELECT total_coins >= 0 AND (SELECT count(*) FROM public.shop_purchases WHERE user_id='$u')=2 FROM public.users WHERE id='$u'")" t
m=$(as $v "SELECT public.create_arena_match(gen_random_uuid(),'$u',10)->>'id'" | tail -1)
for _ in 1 2 3 4 5 6; do as $u "SELECT public.respond_arena_match('$m',true)->>'status'" >/dev/null & done; wait
check 'six parallel accepts stake once' "$(sql "SELECT count(*) FROM public.coin_ledger WHERE source_key='arena:$m:stake'")" 2
sql "INSERT INTO private.arena_turns(match_id,user_id,position,deadline_at,answered_at,is_correct,points) SELECT '$m',p,n,now(),now(),true,CASE WHEN p='$u' THEN 100 ELSE 50 END FROM unnest(ARRAY['$u','$v']::uuid[]) p, generate_series(1,9) n" >/dev/null
as $u "SELECT 1 FROM public.next_arena_question('$m')" >/dev/null & as $v "SELECT 1 FROM public.next_arena_question('$m')" >/dev/null & wait
for p in $u $v $u $v $u $v; do as $p "SELECT public.answer_arena_question('$m',10,NULL)" >/dev/null & done; wait
check 'simultaneous last answers settle once' "$(sql "SELECT status||'/'||(winner_id='$u')||'/'||(SELECT count(*) FROM public.coin_ledger WHERE source_key='arena:$m:payout') FROM public.solo_arena_matches WHERE id='$m'")" completed/true/1
check 'no wallet drift' "$(sql 'SELECT count(*) FROM private.coin_balance_drift')" 0
exit $fail
