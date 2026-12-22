-- SPDX-License-Identifier: GPL-3.0-or-later
-- Clan halls have no market world, stall lease, currency or regional berth.
CREATE TABLE trainer_backend.clans (
    id uuid PRIMARY KEY,
    name text NOT NULL CHECK (length(name) BETWEEN 1 AND 32),
    terrain text NOT NULL CHECK (terrain IN ('island','station')),
    layout jsonb NOT NULL DEFAULT '[]' CHECK (jsonb_array_length(layout)<=128),
    revision bigint NOT NULL DEFAULT 1 CHECK (revision>0),
    invite_digest bytea UNIQUE,
    expires_at timestamptz
);
CREATE TABLE trainer_backend.clan_members (
    player_id uuid PRIMARY KEY REFERENCES trainer_backend.players(id),
    clan_id uuid NOT NULL REFERENCES trainer_backend.clans(id) ON DELETE CASCADE,
    role text NOT NULL CHECK (role IN ('owner','builder','member')),
    joined_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX clan_roster ON trainer_backend.clan_members(clan_id,joined_at);
CREATE UNIQUE INDEX clan_owner ON trainer_backend.clan_members(clan_id) WHERE role='owner';
CREATE TABLE trainer_backend.clan_invite_limits (
    player_id uuid PRIMARY KEY REFERENCES trainer_backend.players(id),
    window_start timestamptz NOT NULL,
    attempts int NOT NULL
);
