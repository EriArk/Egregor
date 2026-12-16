-- SPDX-License-Identifier: GPL-3.0-or-later
-- Append-only receipts. A retry never authorizes a different debit.
CREATE TABLE trainer_backend.egregore_payments (
    player_id uuid NOT NULL REFERENCES trainer_backend.players(id),
    operation_id text NOT NULL CHECK(operation_id ~ '^[0-9a-f]{32}$'),
    debit_cursor bigint NOT NULL CHECK(debit_cursor >= 0),
    purpose text NOT NULL CHECK(purpose IN ('ticket','service','scanner','economiser','capacitor')),
    amount smallint NOT NULL CHECK(amount BETWEEN 1 AND 500),
    paid_at timestamptz NOT NULL DEFAULT transaction_timestamp(),
    PRIMARY KEY(player_id,operation_id),
    UNIQUE(player_id,debit_cursor)
);
