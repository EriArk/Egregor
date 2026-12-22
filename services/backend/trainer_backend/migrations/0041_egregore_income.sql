-- SPDX-License-Identifier: GPL-3.0-or-later
-- A credit belongs to the producer, even after consumption or change of owner.
-- The item id is a receipt, not a foreign key to mutable inventory.
CREATE TABLE trainer_backend.egregore_income (
    output_id uuid PRIMARY KEY,
    player_id uuid NOT NULL REFERENCES trainer_backend.players(id),
    activity text NOT NULL CHECK(activity IN
        ('fishing','botany','mining','hunting','cooking','refining','fabrication')),
    credits smallint NOT NULL CHECK(credits BETWEEN 1 AND 100),
    earned_at timestamptz NOT NULL DEFAULT transaction_timestamp()
);
CREATE INDEX egregore_income_by_player ON trainer_backend.egregore_income(player_id,activity)
    INCLUDE (credits);
