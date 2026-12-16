-- SPDX-License-Identifier: GPL-3.0-or-later
-- Keep a hull purchase distinct from a fitting when replaying a receipt.
ALTER TABLE trainer_backend.egregore_payments DROP CONSTRAINT egregore_payments_purpose_check;
ALTER TABLE trainer_backend.egregore_payments ADD CONSTRAINT egregore_payments_purpose_check
    CHECK(purpose IN ('ticket','service','scanner','economiser','capacitor','outfitting','vessel'));
