-- SPDX-License-Identifier: GPL-3.0-or-later
-- Four sockets around the original plaza. Labor is accounted in worker seconds.
ALTER TABLE trainer_backend.clans
    ADD COLUMN sites smallint[] NOT NULL DEFAULT '{0,0,0,0}' CHECK (cardinality(sites)=4),
    ADD COLUMN vista smallint NOT NULL DEFAULT 0 CHECK (vista BETWEEN 0 AND 2),
    ADD COLUMN shop_seconds integer NOT NULL DEFAULT 0 CHECK (shop_seconds BETWEEN 0 AND 86400),
    ADD COLUMN lab_seconds integer NOT NULL DEFAULT 0 CHECK (lab_seconds BETWEEN 0 AND 86400),
    ADD COLUMN counted_at bigint NOT NULL DEFAULT floor(extract(epoch FROM now()))::bigint,
    ADD COLUMN projects smallint NOT NULL DEFAULT 0 CHECK (projects BETWEEN 0 AND 3);
