-- SPDX-License-Identifier: GPL-3.0-or-later
-- The party follows a pilot. A ship's captain owns its independent crew.
CREATE TABLE trainer_backend.field_members (
    kind text NOT NULL CHECK (kind IN ('party','crew')),
    pilot uuid NOT NULL REFERENCES trainer_backend.players(id) ON DELETE CASCADE,
    leader uuid NOT NULL REFERENCES trainer_backend.players(id) ON DELETE CASCADE,
    joined timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (kind,pilot)
);
CREATE INDEX field_roster ON trainer_backend.field_members(kind,leader);
CREATE UNLOGGED TABLE trainer_backend.field_invites (
    ticket uuid PRIMARY KEY,
    kind text NOT NULL CHECK (kind IN ('party','crew','world')),
    sender uuid NOT NULL REFERENCES trainer_backend.players(id) ON DELETE CASCADE,
    recipient uuid NOT NULL REFERENCES trainer_backend.players(id) ON DELETE CASCADE,
    world text,
    visibility text,
    instance_id uuid,
    generation uuid,
    issuer_visit uuid,
    expires timestamptz NOT NULL DEFAULT clock_timestamp()+interval '15 minutes',
    CHECK (sender<>recipient),
    UNIQUE (sender,recipient,kind)
);
CREATE INDEX field_inbox ON trainer_backend.field_invites(recipient,expires);
CREATE INDEX field_expiry ON trainer_backend.field_invites(expires);
