-- SPDX-License-Identifier: GPL-3.0-or-later
-- The ship save owns the particular fitting. Keep the original identifiers
-- for exact retries from older clients without adding a migration per module.
ALTER TABLE trainer_backend.egregore_payments DROP CONSTRAINT egregore_payments_purpose_check;
ALTER TABLE trainer_backend.egregore_payments ADD CONSTRAINT egregore_payments_purpose_check
    CHECK(purpose IN ('ticket','service','scanner','economiser','capacitor','outfitting'));
