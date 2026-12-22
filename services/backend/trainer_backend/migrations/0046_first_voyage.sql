-- SPDX-License-Identifier: GPL-3.0-or-later
-- Guidance only. A checkpoint cannot create cargo, progress a job or award credits.
CREATE TABLE trainer_backend.first_voyage (
    player_id uuid NOT NULL REFERENCES trainer_backend.players(id),
    course smallint NOT NULL CHECK (course > 0),
    version integer NOT NULL CHECK (version > 0),
    decision text NOT NULL CHECK (decision IN ('later','skip','started','complete')),
    chapter varchar(24) NOT NULL,
    step smallint NOT NULL CHECK (step BETWEEN 0 AND 3),
    field_only boolean NOT NULL,
    PRIMARY KEY (player_id, course)
);
