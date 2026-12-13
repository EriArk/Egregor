-- SPDX-License-Identifier: GPL-3.0-or-later
-- Ephemeral signalling only. A DB restart may discard leases, never game progress.
CREATE UNLOGGED TABLE trainer_backend.world_visits (
    world varchar(48) NOT NULL,
    player_id uuid NOT NULL REFERENCES trainer_backend.players(id),
    device uuid NOT NULL,
    visit uuid NOT NULL UNIQUE,
    instance_id uuid NOT NULL,
    generation uuid NOT NULL,
    host_visit uuid NOT NULL,
    visibility text NOT NULL CHECK(visibility IN ('public','friends')),
    allowed uuid[] NOT NULL DEFAULT '{}',
    priority smallint NOT NULL,
    checkpoint integer NOT NULL DEFAULT 0,
    code varchar(160),
    arrived timestamptz NOT NULL DEFAULT clock_timestamp(),
    seen timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY(world,player_id)
);
CREATE INDEX world_visit_room ON trainer_backend.world_visits(instance_id);
CREATE INDEX world_visit_match ON trainer_backend.world_visits(world,visibility,seen);
