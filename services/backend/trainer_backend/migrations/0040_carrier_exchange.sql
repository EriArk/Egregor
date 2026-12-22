-- SPDX-License-Identifier: GPL-3.0-or-later
-- The native dispatcher reports lifetime fees. A positive debit records the
-- amount consumed by this entry. event_id is the player's pre-exchange cursor.
ALTER TABLE trainer_backend.reward_ledger ADD COLUMN carrier_debit bigint;
CREATE UNIQUE INDEX carrier_exchange_cursor ON trainer_backend.reward_ledger(player_id,event_id)
 INCLUDE (carrier_debit) WHERE source='egregore.exchange';
DO $$
DECLARE previous_rule text;
BEGIN
 SELECT pg_get_expr(conbin,conrelid) INTO STRICT previous_rule FROM pg_constraint
 WHERE conrelid='trainer_backend.reward_ledger'::regclass AND conname='ledger_source_amounts';
 ALTER TABLE trainer_backend.reward_ledger DROP CONSTRAINT ledger_source_amounts;
 EXECUTE format('ALTER TABLE trainer_backend.reward_ledger ADD CONSTRAINT ledger_source_amounts CHECK
   ((carrier_debit IS NULL AND (%s)) OR
    (carrier_debit IS NOT NULL AND source=''egregore.exchange'' AND policy=''carrier-v1''
     AND carrier_debit BETWEEN 100 AND 1000 AND carrier_debit %% 100=0 AND sparks=carrier_debit/10
     AND xp=0 AND base_sparks=0 AND ra_id IS NULL AND game_id IS NULL AND purchase_id IS NULL
     AND operator_grant_id IS NULL AND base_reward_id IS NULL AND support_receipt_id IS NULL
     AND support_multiplier IS NULL AND rental_id IS NULL AND trade_id IS NULL
     AND festival_id IS NULL AND supply_item IS NULL))', previous_rule);
END;
$$;
