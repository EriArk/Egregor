-- SPDX-License-Identifier: GPL-3.0-or-later
-- Run with the owner role in a single transaction, after the API upgrade.
-- Block concurrent signups until both the trigger and the backfill commit.
LOCK TABLE trainer_backend.external_identities IN SHARE ROW EXCLUSIVE MODE;
INSERT INTO trainer_backend.principals(id,kind,state)
    VALUES('5852a611-cd6d-567d-9066-abc48fd95c8f','operator','active')
    ON CONFLICT DO NOTHING;
CREATE OR REPLACE TRIGGER egregore_starter_signup
    AFTER INSERT ON trainer_backend.external_identities
    FOR EACH ROW EXECUTE FUNCTION trainer_backend.starter_on_signup();
SELECT count(*) FILTER (WHERE trainer_backend.grant_starter(id)) AS funded
    FROM trainer_backend.players;
