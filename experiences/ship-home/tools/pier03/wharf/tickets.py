# SPDX-License-Identifier: GPL-3.0-or-later
"""Self-service ticket punch under the original Pier 03 arch."""

from math import pi

from forge import ALLOY, ENAMEL, LIGHT, PLAIN, WOOD, O, box, cyl, pitch, place, rounded, tube, turn, yaw
from quay import BRASS, BRONZE, DARK, GOLD, IVORY, JADE, LOG, cap, mark_leaf


def ticket_punch():
    # Keep the arch readable across the water. All service hardware sits below
    # the eye line, with the luminous ferry medallion facing the promenade.
    with place((-1.36, 0.0, -18.95), yaw(-0.032)):
        rounded((0, 0.042, 0), (0.658, 0.079, 0.446), BRONZE, ALLOY, 0.075, 0.017)
        rounded((0, 0.091, 0), (0.602, 0.051, 0.407), BRASS, ALLOY, 0.069, 0.013)
        rounded((0, 0.403, 0), (0.521, 0.632, 0.349), JADE, ENAMEL, 0.053, 0.021)
        for x in (-0.14, 0.14):
            for z in (-0.178, 0.178):
                box((x, 0.406, z), (0.017, 0.593, 0.012), "689887", ENAMEL, 0.004)
        for i in range(3):
            for s in (-1, 1):
                box((s * 0.261, 0.501 + 0.047 * i, 0), (0.004, 0.022, 0.174), DARK, PLAIN, 0.002)
        for s in (-1, 1):
            for z in (-0.123, 0.123):
                cap((s * 0.278, 0.116, z), 0.017, GOLD)
            mark_leaf((0.009 * s, 0.309, 0.177), 0.16, 0.059, -s * 0.75, GOLD)
        mark_leaf((0, 0.322, 0.177), 0.202, 0.063, 0.0, IVORY)
        rounded((0, 0.722, 0.034), (0.772, 0.086, 0.566), LOG, WOOD, 0.081, 0.019)
        rounded((0, 0.766, 0.032), (0.777, 0.026, 0.569), BRASS, ALLOY, 0.08, 0.006)
        rounded((0, 0.805, 0.032), (0.769, 0.062, 0.557), JADE, ENAMEL, 0.081, 0.018)
        # The face plate is tipped back to be legible from above.
        with place((0, 1.015, -0.021), pitch(pi * 0.5 - 0.18)):
            rounded(O, (0.72, 0.381, 0.516), IVORY, ENAMEL, 0.094, 0.033, 5)
            rounded((0, 0.162, 0), (0.695, 0.099, 0.485), BRONZE, ALLOY, 0.076, 0.024)
            rounded((0, 0.205, 0), (0.648, 0.038, 0.443), "276d67", ENAMEL, 0.064, 0.011)
            for x in (-0.294, 0.294):
                for z in (-0.186, 0.186):
                    cap((x, 0.224, z), 0.011, GOLD)
            # Arched brass window and a backlit, two-deck ferry pictogram.
            rounded((-0.079, 0.227, -0.073), (0.399, 0.034, 0.221), GOLD, ALLOY, 0.04, 0.009)
            rounded((-0.079, 0.246, -0.073), (0.363, 0.019, 0.188), "133837", ENAMEL, 0.03, 0.006)
            tube([(-0.209, 0.258, -0.072), (-0.172, 0.258, -0.036), (0.014, 0.258, -0.036),
                  (0.051, 0.258, -0.072), (-0.209, 0.258, -0.072)], 0.009, "74f1d9", LIGHT, 6)
            rounded((-0.079, 0.258, -0.103), (0.16, 0.009, 0.06), "75ead5", LIGHT, 0.013, 0.002)
            for x in (-0.13, -0.079, -0.028):
                box((x, 0.264, -0.103), (0.03, 0.005, 0.025), JADE, PLAIN, 0.0)
            # Coral punch, ivory retaining rim, and two opal indicator pins.
            turn((0.201, 0.221, -0.041), [(0.0, 0.081), (0.025, 0.079), (0.031, 0.07)], GOLD)
            turn((0.201, 0.25, -0.041), [(0.0, 0.061), (0.022, 0.06), (0.032, 0.047)], "da4b26", ENAMEL)
            for x in (0.181, 0.222):
                cyl((x, 0.222, -0.151), (x, 0.239, -0.151), 0.013, "fbd385", LIGHT)
            rounded((-0.026, 0.225, 0.113), (0.441, 0.043, 0.097), BRASS, ALLOY, 0.024, 0.011)
            rounded((-0.026, 0.247, 0.113), (0.393, 0.021, 0.047), DARK, PLAIN, 0.018, 0.005)
            # A perforated stub under the slot lip, picking up the leaf livery.
            with place((-0.037, 0.294, 0.119), pitch(0.33)):
                box(O, (0.246, 0.126, 0.006), "ffe1a0", PLAIN, 0.001)
                box((0.084, 0.0, -0.004), (0.051, 0.126, 0.004), "cb663e", ENAMEL, 0.0)
                for i in range(5):
                    box((0.045, i * 0.016 - 0.014, -0.004), (0.004, 0.009, 0.003), DARK, PLAIN, 0.0)
                for i in range(2):
                    box((-0.032, 0.022 * i, -0.004), (0.102, 0.007, 0.003), JADE, PLAIN, 0.0)
