-- SPDX-License-Identifier: GPL-3.0-or-later
-- One small ledger per public work. A job has at most one crew, a vote at most
-- one per contributing player. Private IDs never go into the public brief.
CREATE TABLE trainer_backend.transit_projects (
    project text PRIMARY KEY,
    ledger jsonb NOT NULL DEFAULT '{}'::jsonb CHECK(jsonb_typeof(ledger)='object')
);
INSERT INTO trainer_backend.transit_projects(project) VALUES ('orchard-v1');
