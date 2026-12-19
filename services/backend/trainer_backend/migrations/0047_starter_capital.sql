-- SPDX-License-Identifier: GPL-3.0-or-later
-- The rollout is an explicit owner command (deploy/activate-starter.sql).
-- Historic purchases used earnings only, even if they predate this grant.
ALTER TABLE trainer_backend.egregore_payments
    ADD COLUMN starter_amount smallint NOT NULL DEFAULT 0 CHECK (starter_amount BETWEEN 0 AND amount);

CREATE TABLE trainer_backend.egregore_starters (
    player_id uuid PRIMARY KEY REFERENCES trainer_backend.players(id),
    receipt_id uuid NOT NULL UNIQUE,
    credits smallint NOT NULL DEFAULT 1000 CHECK (credits=1000),
    sparks bigint NOT NULL DEFAULT 500 CHECK (sparks=500),
    FOREIGN KEY(receipt_id,player_id,sparks)
        REFERENCES trainer_backend.operator_spark_grants(id,player_id,sparks)
);

-- Only the owner and the existing owner-run Fluxer identity resolver create
-- entitlements. No request field, device, character, campaign or login counter.
CREATE FUNCTION trainer_backend.grant_starter(p uuid) RETURNS boolean
LANGUAGE plpgsql SET search_path='' AS $$
DECLARE
    operator_id CONSTANT uuid := '5852a611-cd6d-567d-9066-abc48fd95c8f';
    receipt uuid;
    ledger uuid := gen_random_uuid();
    rev bigint;
    payload text;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM trainer_backend.external_identities e
        JOIN trainer_backend.principals a ON a.id=e.player_id
        WHERE e.player_id=p AND e.provider='fluxer' AND e.instance='https://fluxer.app'
        AND a.kind='player' AND a.state='active') THEN RETURN false; END IF;
    IF NOT trainer_backend.assert_principal(operator_id,'operator') THEN
        RAISE EXCEPTION 'starter_operator_unavailable';
    END IF;
    payload := format('{"credits":1000,"player_id":"%s","sparks":500}',p);
    INSERT INTO trainer_backend.operation_receipts
        (id,actor_id,operation_kind,operation_id,payload_hash,state,resource_id)
        VALUES(gen_random_uuid(),operator_id,'wallet.egregore_starter',p,
               encode(sha256(convert_to(payload,'UTF8')),'hex'),'completed',ledger)
        ON CONFLICT (actor_id,operation_kind,operation_id) DO NOTHING RETURNING id INTO receipt;
    IF receipt IS NULL THEN RETURN false; END IF;

    INSERT INTO trainer_backend.progression_accounts AS w (player_id,balance,revision) VALUES(p,500,1)
        ON CONFLICT(player_id) DO UPDATE SET balance=w.balance+500, revision=w.revision+1
        WHERE w.balance<=9007199254740991-500 RETURNING revision INTO rev;
    IF rev IS NULL THEN RAISE EXCEPTION 'starter_balance_limit'; END IF;
    INSERT INTO trainer_backend.operator_spark_grants(id,player_id,sparks,reason)
        VALUES(receipt,p,500,'Egregore starting capital');
    INSERT INTO trainer_backend.egregore_starters(player_id,receipt_id) VALUES(p,receipt);
    -- Use the existing operator funding ledger type understood by released clients.
    INSERT INTO trainer_backend.reward_ledger
        (id,player_id,source,event_id,title,xp,sparks,base_sparks,policy,earned_at,operator_grant_id)
        VALUES(ledger,p,'operator.test_grant',p::text,'Egregore · Starting capital',
               0,500,0,'egregore-starter-v1',clock_timestamp(),receipt);
    INSERT INTO trainer_backend.audit_events(id,actor_id,action,resource_id)
        VALUES(gen_random_uuid(),operator_id,'wallet.egregore_starter',receipt);
    INSERT INTO trainer_backend.event_index
        (id,producer,event_type,aggregate_id,aggregate_revision,payload_hash)
        VALUES(ledger,'wallet','wallet.egregore_starter_granted',p,rev,
               encode(sha256(convert_to(payload,'UTF8')),'hex'));
    INSERT INTO trainer_backend.outbox(event_id,payload) VALUES(ledger,payload::jsonb);
    RETURN true;
END;
$$;
REVOKE ALL ON FUNCTION trainer_backend.grant_starter(uuid) FROM PUBLIC;

CREATE FUNCTION trainer_backend.starter_on_signup() RETURNS trigger
LANGUAGE plpgsql SET search_path='' AS $$
BEGIN
    PERFORM trainer_backend.grant_starter(NEW.player_id);
    RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION trainer_backend.starter_on_signup() FROM PUBLIC;
