package com.noop.analytics

import org.junit.Assert.assertEquals
import org.junit.Test

/**
 * Goal-formula tests for the Hydration tracker (MVP). Mirrors the Swift HydrationGoalTests so the daily
 * goal stays byte-parity across iOS and Android: baseline + effort bump + nearest-50 rounding + caps.
 *
 * Goldens are computed by hand from the closed-form rule:
 *   goal = round50(sexBaseline + clamp(round(effort/100 * 700), 0, 700))
 */
class HydrationGoalTest {

    // ── Sex baseline ────────────────────────────────────────────────────────────

    @Test fun baseline_male() = assertEquals(3700, HydrationGoal.baselineForSex("male"))
    @Test fun baseline_female() = assertEquals(2700, HydrationGoal.baselineForSex("female"))
    @Test fun baseline_nonbinary_is_other() = assertEquals(3200, HydrationGoal.baselineForSex("nonbinary"))
    @Test fun baseline_unknown_is_other() = assertEquals(3200, HydrationGoal.baselineForSex("unspecified"))
    @Test fun baseline_empty_is_other() = assertEquals(3200, HydrationGoal.baselineForSex(""))

    @Test fun baseline_is_case_and_space_insensitive() {
        assertEquals(3700, HydrationGoal.baselineForSex("  MALE "))
        assertEquals(2700, HydrationGoal.baselineForSex("Female"))
        assertEquals(3700, HydrationGoal.baselineForSex("M"))
        assertEquals(2700, HydrationGoal.baselineForSex("f"))
    }

    // ── Effort bump (round + cap) ────────────────────────────────────────────────

    @Test fun bump_null_effort_is_zero() = assertEquals(0, HydrationGoal.effortBump(null))
    @Test fun bump_zero_effort_is_zero() = assertEquals(0, HydrationGoal.effortBump(0.0))
    @Test fun bump_full_effort_is_max() = assertEquals(700, HydrationGoal.effortBump(100.0))

    @Test fun bump_mid_effort_rounds() {
        // 50/100 * 700 = 350
        assertEquals(350, HydrationGoal.effortBump(50.0))
        // 37/100 * 700 = 259
        assertEquals(259, HydrationGoal.effortBump(37.0))
        // 1/100 * 700 = 7
        assertEquals(7, HydrationGoal.effortBump(1.0))
    }

    @Test fun bump_clamps_out_of_range() {
        assertEquals(0, HydrationGoal.effortBump(-20.0))
        assertEquals(700, HydrationGoal.effortBump(150.0))
    }

    // ── Daily goal (baseline + bump, rounded to nearest 50) ───────────────────────

    @Test fun goal_no_effort_is_rounded_baseline() {
        // Baselines are already multiples of 50 → unchanged.
        assertEquals(3700, HydrationGoal.dailyGoalMl("male", null))
        assertEquals(2700, HydrationGoal.dailyGoalMl("female", null))
        assertEquals(3200, HydrationGoal.dailyGoalMl("nonbinary", null))
    }

    @Test fun goal_full_effort_caps_at_baseline_plus_700() {
        // 3700 + 700 = 4400 (already on the grid)
        assertEquals(4400, HydrationGoal.dailyGoalMl("male", 100.0))
        // 2700 + 700 = 3400
        assertEquals(3400, HydrationGoal.dailyGoalMl("female", 100.0))
    }

    @Test fun goal_rounds_to_nearest_50() {
        // male: 3700 + round(37/100*700=259) = 3959 → nearest 50 = 3950
        assertEquals(3950, HydrationGoal.dailyGoalMl("male", 37.0))
        // female: 2700 + round(63/100*700=441) = 3141 → nearest 50 = 3150
        assertEquals(3150, HydrationGoal.dailyGoalMl("female", 63.0))
        // other: 3200 + round(13/100*700=91) = 3291 → nearest 50 = 3300
        assertEquals(3300, HydrationGoal.dailyGoalMl("nonbinary", 13.0))
    }

    @Test fun goal_round_half_up() {
        // 3225 is exactly between 3200 and 3250 → rounds up to 3250.
        assertEquals(3250, HydrationGoal.roundToNearest(3225, 50))
        // 3224 → 3200, 3226 → 3250
        assertEquals(3200, HydrationGoal.roundToNearest(3224, 50))
        assertEquals(3250, HydrationGoal.roundToNearest(3226, 50))
    }

    // ── Quick-log amounts (the three tap sizes) ──────────────────────────────────

    @Test fun quick_log_amounts() {
        assertEquals(30, HydrationGoal.SIP_ML)
        assertEquals(237, HydrationGoal.CUP_ML)
        assertEquals(500, HydrationGoal.BOTTLE_ML)
    }

    // ── Imperial volume display (goldens from HydrationGoalTests.swift) ─────────

    @Test fun fluid_ounce_factor_and_round_trip() {
        assertEquals(29.5735295625, HydrationGoal.MILLILITRES_PER_US_FLUID_OUNCE, 0.0)
        assertEquals(237, HydrationGoal.millilitres(fromFluidOunces = 8.0))
        assertEquals(HydrationGoal.CUP_ML, HydrationGoal.millilitres(fromFluidOunces = 8.0))
        assertEquals("8 fl oz", HydrationGoal.formatAmount(237.0, HydrationGoal.VolumeSystem.IMPERIAL))
        for (oz in listOf(1, 4, 8, 12, 16, 20, 32, 64)) {
            val ml = HydrationGoal.millilitres(fromFluidOunces = oz.toDouble())
            assertEquals("$oz fl oz", HydrationGoal.formatAmount(ml.toDouble(), HydrationGoal.VolumeSystem.IMPERIAL))
            assertEquals(ml, HydrationGoal.millilitres(oz.toDouble(), HydrationGoal.VolumeSystem.IMPERIAL))
        }
    }

    @Test fun metric_format_unchanged() {
        assertEquals("250 ml", HydrationGoal.formatAmount(250.0, HydrationGoal.VolumeSystem.METRIC))
        assertEquals("1.2 L", HydrationGoal.formatTotal(1200.0, HydrationGoal.VolumeSystem.METRIC))
        assertEquals("1.2 / 3.2 L", HydrationGoal.cardValueString(1200.0, 3200))
        assertEquals("1.2 / 3.2 L", HydrationGoal.cardValueString(1200.0, 3200, HydrationGoal.VolumeSystem.METRIC))
        assertEquals("250 millilitres", HydrationGoal.spokenAmount(250.0, HydrationGoal.VolumeSystem.METRIC))
        assertEquals("1.2 litres", HydrationGoal.spokenTotal(1200.0, HydrationGoal.VolumeSystem.METRIC))
    }

    @Test fun imperial_card_and_totals() {
        assertEquals("41 / 108 fl oz", HydrationGoal.cardValueString(1200.0, 3200, HydrationGoal.VolumeSystem.IMPERIAL))
        assertEquals("8 / 125 fl oz", HydrationGoal.cardValueString(237.0, 3700, HydrationGoal.VolumeSystem.IMPERIAL))
        assertEquals("8 fl oz", HydrationGoal.formatTotal(237.0, HydrationGoal.VolumeSystem.IMPERIAL))
        assertEquals("8 fluid ounces", HydrationGoal.spokenAmount(237.0, HydrationGoal.VolumeSystem.IMPERIAL))
        assertEquals("8 fl oz", HydrationGoal.formatAmount(250.0, HydrationGoal.VolumeSystem.IMPERIAL))
        assertEquals("130 fl oz", HydrationGoal.formatTotal(3850.0, HydrationGoal.VolumeSystem.IMPERIAL))
    }

    @Test fun imperial_quick_add_presets() {
        assertEquals(listOf(8, 12, 16, 20), HydrationGoal.IMPERIAL_QUICK_ADD_FL_OZ)
        val chips = HydrationGoal.quickAmounts(HydrationGoal.VolumeSystem.IMPERIAL)
        assertEquals(listOf("8 fl oz", "12 fl oz", "16 fl oz", "20 fl oz"), chips.map { it.title })
        assertEquals(listOf(237, 355, 473, 591), chips.map { it.ml })
        assertEquals("8 fl oz · 12 fl oz · 16 fl oz · 20 fl oz", HydrationGoal.quickAmountsCaption(HydrationGoal.VolumeSystem.IMPERIAL))
        val metric = HydrationGoal.quickAmounts(HydrationGoal.VolumeSystem.METRIC)
        assertEquals(listOf("Sip", "Cup", "Bottle"), metric.map { it.title })
        assertEquals(listOf(30, 237, 500), metric.map { it.ml })
        assertEquals("Sip 30 ml · Cup 237 ml · Bottle 500 ml", HydrationGoal.quickAmountsCaption(HydrationGoal.VolumeSystem.METRIC))
    }

    @Test fun amount_sheet_step_and_range() {
        assertEquals(10.0, HydrationGoal.amountStep(HydrationGoal.VolumeSystem.METRIC), 0.0)
        assertEquals(1.0, HydrationGoal.amountStep(HydrationGoal.VolumeSystem.IMPERIAL), 0.0)
        assertEquals(10.0 to 3000.0, HydrationGoal.amountRange(HydrationGoal.VolumeSystem.METRIC))
        assertEquals(1.0 to 100.0, HydrationGoal.amountRange(HydrationGoal.VolumeSystem.IMPERIAL))
        val goal = HydrationGoal.dailyGoalMl("male", null)
        assertEquals("125 fl oz", HydrationGoal.formatTotal(goal.toDouble(), HydrationGoal.VolumeSystem.IMPERIAL))
        assertEquals("3.7 L", HydrationGoal.formatTotal(goal.toDouble(), HydrationGoal.VolumeSystem.METRIC))
    }
}
