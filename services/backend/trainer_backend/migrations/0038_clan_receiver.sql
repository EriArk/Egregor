-- SPDX-License-Identifier: GPL-3.0-or-later
-- Cargo changes should not invalidate a builder's open floor plan.
ALTER TABLE trainer_backend.clans
    ADD COLUMN supplies jsonb NOT NULL DEFAULT '{}' CHECK (jsonb_typeof(supplies)='object'),
    ADD COLUMN cargo_version bigint NOT NULL DEFAULT 1 CHECK (cargo_version>0),
    DROP CONSTRAINT clans_projects_check,
    ADD CONSTRAINT clans_projects_check CHECK (projects BETWEEN 0 AND 15);
