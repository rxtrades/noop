package com.noop.analytics

import java.util.Locale
import kotlin.math.roundToInt

/**
 * HydrationGoal — the pure, testable daily fluid-goal engine for the Hydration tracker (MVP).
 *
 * Kotlin twin of the Swift `HydrationGoal` helper; keep every constant + rounding rule BYTE-IDENTICAL so
 * iOS and Android resolve the same goal from the same inputs. No I/O, no Android types — a closed-form
 * function over the user's biological sex and today's Effort/strain score, unit-tested on the JVM.
 *
 * Daily GOAL (ml) = sexBaseline + effortBump, rounded to the nearest 50.
 *   - sexBaseline: male 3700, female 2700, unspecified/other 3200 (read from the profile sex field;
 *     `UserProfile.sex` carries "male" | "female" | "nonbinary").
 *   - effortBump: when today's Effort/strain (0..100) is available, round(effort / 100 * 700), capped
 *     to 0..700; when there's no Effort yet, 0.
 *
 * The output never depends on how much the user has logged — it's a TARGET, derived only from the body
 * profile and the day's load. Logging totals live in the metric-series store, not here.
 */
object HydrationGoal {

    /** Sex baselines (ml), matching the Swift source exactly. */
    const val BASELINE_MALE: Int = 3700
    const val BASELINE_FEMALE: Int = 2700
    const val BASELINE_OTHER: Int = 3200

    /** The most extra fluid a hard day can add (ml). The effort bump is capped here. */
    const val MAX_EFFORT_BUMP: Int = 700

    /** Goals are rounded to the nearest multiple of this (ml) so the readout is a clean round number. */
    const val ROUND_TO: Int = 50

    /** Quick-log amounts (ml). Each tap adds one of these to the day total. */
    const val SIP_ML: Int = 30
    const val CUP_ML: Int = 237
    const val BOTTLE_ML: Int = 500

    /**
     * The sex baseline (ml) for a profile `sex` tag. Anything that isn't "male" / "female" (i.e.
     * "nonbinary", unspecified, an unknown value) falls to the neutral [BASELINE_OTHER]. Case- and
     * whitespace-insensitive, matching the Swift normalisation.
     */
    fun baselineForSex(sex: String): Int = when (sex.trim().lowercase()) {
        "male", "m" -> BASELINE_MALE
        "female", "f" -> BASELINE_FEMALE
        else -> BASELINE_OTHER
    }

    /**
     * The effort bump (ml) for an Effort/strain score in 0..100, or 0 when [effort] is null (no Effort
     * scored yet). `round(effort / 100 * 700)`, then clamped into 0..[MAX_EFFORT_BUMP] so an out-of-range
     * input can't push the goal past the cap or below the baseline.
     */
    fun effortBump(effort: Double?): Int {
        if (effort == null) return 0
        val raw = (effort / 100.0 * MAX_EFFORT_BUMP).roundToInt()
        return raw.coerceIn(0, MAX_EFFORT_BUMP)
    }

    /**
     * The daily goal (ml): [baselineForSex] + [effortBump], rounded to the nearest [ROUND_TO]. [effort]
     * is today's Effort/strain (0..100) or null when not yet scored. Pure — no store reads.
     */
    fun dailyGoalMl(sex: String, effort: Double?): Int {
        val raw = baselineForSex(sex) + effortBump(effort)
        return roundToNearest(raw, ROUND_TO)
    }

    /** Round [value] to the nearest multiple of [step] (step > 0). Half rounds up, matching Swift's
     *  `(value / step).rounded() * step`. */
    fun roundToNearest(value: Int, step: Int): Int {
        if (step <= 0) return value
        return ((value + step / 2) / step) * step
    }

    /** Display unit for water. Storage is always millilitres. Twin of Swift `HydrationGoal.VolumeSystem`. */
    enum class VolumeSystem { METRIC, IMPERIAL }

    /** 1 US fluid ounce in millilitres. Twin of Swift `millilitresPerUSFluidOunce`. */
    const val MILLILITRES_PER_US_FLUID_OUNCE: Double = 29.5735295625

    /** Imperial quick-add sizes in fl oz. Twin of Swift `imperialQuickAddFlOz`. */
    val IMPERIAL_QUICK_ADD_FL_OZ: List<Int> = listOf(8, 12, 16, 20)

    /** A quick-log chip: the button title and the millilitres written to the store. */
    data class QuickAmount(val title: String, val ml: Int)

    /** Litres (ml / 1000). Twin of Swift `HydrationGoal.litres`. */
    fun litres(fromML: Double): Double = fromML / 1000.0

    /** US fluid ounces from a stored millilitre amount. Twin of Swift `HydrationGoal.fluidOunces`. */
    fun fluidOunces(fromML: Double): Double = fromML / MILLILITRES_PER_US_FLUID_OUNCE

    /** Millilitres from US fluid ounces, rounded to the nearest whole ml. Twin of Swift `HydrationGoal.millilitres(fromFluidOunces:)`. */
    fun millilitres(fromFluidOunces: Double): Int =
        (fromFluidOunces * MILLILITRES_PER_US_FLUID_OUNCE).roundToInt()

    /** Display-unit amount back to stored ml. Twin of Swift `HydrationGoal.millilitres(fromDisplay:system:)`. */
    fun millilitres(fromDisplay: Double, system: VolumeSystem): Int = when (system) {
        VolumeSystem.METRIC -> fromDisplay.roundToInt()
        VolumeSystem.IMPERIAL -> millilitres(fromFluidOunces = fromDisplay)
    }

    /** Display-unit magnitude of a stored ml amount. Twin of Swift `HydrationGoal.displayValue`. */
    fun displayValue(fromML: Double, system: VolumeSystem): Double = when (system) {
        VolumeSystem.METRIC -> fromML
        VolumeSystem.IMPERIAL -> fluidOunces(fromML)
    }

    /** "250 ml" or "8 fl oz". Twin of Swift `HydrationGoal.formatAmount`. */
    fun formatAmount(ml: Double, system: VolumeSystem): String = when (system) {
        VolumeSystem.METRIC -> "${ml.roundToInt()} ml"
        VolumeSystem.IMPERIAL -> "${formatFluidOunces(fluidOunces(ml))} fl oz"
    }

    /** "1.2 L" or "108 fl oz". Twin of Swift `HydrationGoal.formatTotal`. */
    fun formatTotal(ml: Double, system: VolumeSystem): String = when (system) {
        VolumeSystem.METRIC -> String.format(Locale.US, "%.1f L", litres(ml))
        VolumeSystem.IMPERIAL -> "${formatFluidOunces(fluidOunces(ml))} fl oz"
    }

    /** VoiceOver form. Twin of Swift `HydrationGoal.spokenAmount`. */
    fun spokenAmount(ml: Double, system: VolumeSystem): String = when (system) {
        VolumeSystem.METRIC -> "${ml.roundToInt()} millilitres"
        VolumeSystem.IMPERIAL -> "${formatFluidOunces(fluidOunces(ml))} fluid ounces"
    }

    /** Spoken total. Twin of Swift `HydrationGoal.spokenTotal`. */
    fun spokenTotal(ml: Double, system: VolumeSystem): String = when (system) {
        VolumeSystem.METRIC -> String.format(Locale.US, "%.1f litres", litres(ml))
        VolumeSystem.IMPERIAL -> spokenAmount(ml, VolumeSystem.IMPERIAL)
    }

    /**
     * "<total> / <goal> L" or "<total> / <goal> fl oz".
     * Twin of Swift `HydrationGoal.cardValueString`.
     */
    fun cardValueString(totalML: Double, goalML: Int, system: VolumeSystem = VolumeSystem.METRIC): String =
        when (system) {
            VolumeSystem.METRIC -> String.format(
                Locale.US, "%.1f / %.1f L", litres(totalML), litres(goalML.toDouble()),
            )
            VolumeSystem.IMPERIAL -> {
                val t = formatFluidOunces(fluidOunces(totalML))
                val g = formatFluidOunces(fluidOunces(goalML.toDouble()))
                "$t / $g fl oz"
            }
        }

    /** Metric chips or imperial chips. Twin of Swift `HydrationGoal.quickAmounts`. */
    fun quickAmounts(system: VolumeSystem): List<QuickAmount> = when (system) {
        VolumeSystem.METRIC -> listOf(
            QuickAmount("Sip", SIP_ML),
            QuickAmount("Cup", CUP_ML),
            QuickAmount("Bottle", BOTTLE_ML),
        )
        VolumeSystem.IMPERIAL -> IMPERIAL_QUICK_ADD_FL_OZ.map {
            QuickAmount("$it fl oz", millilitres(fromFluidOunces = it.toDouble()))
        }
    }

    /** Caption under the quick-add row. Twin of Swift `HydrationGoal.quickAmountsCaption`. */
    fun quickAmountsCaption(system: VolumeSystem): String = when (system) {
        VolumeSystem.METRIC -> quickAmounts(VolumeSystem.METRIC)
            .joinToString(" · ") { "${it.title} ${formatAmount(it.ml.toDouble(), VolumeSystem.METRIC)}" }
        VolumeSystem.IMPERIAL -> quickAmounts(VolumeSystem.IMPERIAL).joinToString(" · ") { it.title }
    }

    /** Amount-sheet step. Twin of Swift `HydrationGoal.amountStep`. */
    fun amountStep(system: VolumeSystem): Double =
        if (system == VolumeSystem.IMPERIAL) 1.0 else 10.0

    /** Amount-sheet bounds. Twin of Swift `HydrationGoal.amountRange`. */
    fun amountRange(system: VolumeSystem): Pair<Double, Double> = when (system) {
        VolumeSystem.METRIC -> 10.0 to 3000.0
        VolumeSystem.IMPERIAL -> 1.0 to 100.0
    }

    /** Whole fl oz. Twin of Swift `HydrationGoal.formatFluidOunces`. */
    fun formatFluidOunces(oz: Double): String {
        if (!oz.isFinite()) return "0"
        return oz.roundToInt().toString()
    }

    /** Fraction of the goal met, clamped to 0…1. Twin of Swift `HydrationGoal.fraction`. */
    fun fraction(totalML: Double, goalML: Int): Double {
        if (goalML <= 0) return 0.0
        return (totalML / goalML.toDouble()).coerceIn(0.0, 1.0)
    }
}
