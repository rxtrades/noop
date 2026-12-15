#if os(iOS)
import SwiftUI

/// Food log settings: daily carb target (optional), per-meal carb flag, and Apple Health write-back
/// (off by default; permission is requested only when switched on).
struct FoodSettingsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.whoopleRestyleActive) private var whoopleRestyleActive
    @AppStorage(FoodSettingsKeys.dailyCarbTarget) private var dailyCarbTarget: Double = 0
    @AppStorage(FoodSettingsKeys.mealCarbThreshold) private var carbThreshold = FoodSettingsKeys.mealCarbThresholdDefault
    @AppStorage(FoodSettingsKeys.healthWriteback) private var healthWriteback = false
    @State private var healthDenied = false

    var body: some View {
        Group {
            if whoopleRestyleActive {
                WhoopleListPage(contextLine: "FOOD LOG") {
                    carbsCard
                    healthCard
                    aboutCard
                }
            } else {
                Form {
                    Section {
                        Stepper(value: $dailyCarbTarget, in: 0...500, step: 5) {
                            row("Daily carb target", dailyCarbTarget > 0 ? "\(Int(dailyCarbTarget)) g" : "Off")
                        }
                        Stepper(value: $carbThreshold, in: 0...200, step: 5) {
                            row("Flag meals over", carbThreshold > 0 ? "\(Int(carbThreshold)) g carbs" : "Off")
                        }
                    } header: { Text("Carbs") } footer: {
                        Text("Meals over the limit get an amber flag. Set either to Off with the minus button.")
                    }
                    Section {
                        Toggle("Save meals to Apple Health", isOn: Binding(
                            get: { healthWriteback },
                            set: { on in
                                if on {
                                    Task {
                                        let ok = await FoodLogController.shared.requestHealthWriteAccess()
                                        healthWriteback = ok
                                        healthDenied = !ok
                                    }
                                } else { healthWriteback = false }
                            }))
                    } header: { Text("Apple Health") } footer: {
                        Text(healthDenied
                             ? "Apple Health isn't available or access wasn't granted."
                             : "Off by default. When on, each logged meal's carbs, sugar, fiber, protein, fat and energy are written to Apple Health.")
                    }
                    Section {
                        Text("Foods are recognized on this iPhone with Apple Vision. Nutrition comes from USDA FoodData Central (SR Legacy). Photos and meals stay on your device.")
                            .font(WhoopType.caption(12)).foregroundStyle(WhoopIOSDesign.textSecondary)
                    }
                }
                .scrollContentBackground(.hidden)
                .background(WhoopIOSDesign.pageBackground.ignoresSafeArea())
                .navigationTitle("Food log")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar(.visible, for: .navigationBar)
                .toolbarColorScheme(.dark, for: .navigationBar)
                .tint(WhoopIOSDesign.strainBlue)
            }
        }
    }

    private var carbsCard: some View {
        WhoopleCreamCard {
            VStack(alignment: .leading, spacing: 14) {
                Text("Carbs")
                    .font(WhoopType.rowCaps(12))
                    .foregroundStyle(WhoopleRestyleCopy.caps(colorScheme))
                Stepper(value: $dailyCarbTarget, in: 0...500, step: 5) {
                    restyleRow("Daily carb target", dailyCarbTarget > 0 ? "\(Int(dailyCarbTarget)) g" : "Off")
                }
                Stepper(value: $carbThreshold, in: 0...200, step: 5) {
                    restyleRow("Flag meals over", carbThreshold > 0 ? "\(Int(carbThreshold)) g carbs" : "Off")
                }
                Text("Meals over the limit get an amber flag. Set either to Off with the minus button.")
                    .font(WhoopType.caption(11))
                    .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
            }
        }
    }

    private var healthCard: some View {
        WhoopleCreamCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Apple Health")
                    .font(WhoopType.rowCaps(12))
                    .foregroundStyle(WhoopleRestyleCopy.caps(colorScheme))
                Toggle("Save meals to Apple Health", isOn: Binding(
                    get: { healthWriteback },
                    set: { on in
                        if on {
                            Task {
                                let ok = await FoodLogController.shared.requestHealthWriteAccess()
                                healthWriteback = ok
                                healthDenied = !ok
                            }
                        } else { healthWriteback = false }
                    }))
                .tint(WhoopleRestylePalette.accentCyan)
                Text(healthDenied
                     ? "Apple Health isn't available or access wasn't granted."
                     : "Off by default. When on, each logged meal's carbs, sugar, fiber, protein, fat and energy are written to Apple Health.")
                    .font(WhoopType.caption(11))
                    .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
            }
        }
    }

    private var aboutCard: some View {
        WhoopleCreamCard {
            Text("Foods are recognized on this iPhone with Apple Vision. Nutrition comes from USDA FoodData Central (SR Legacy). Photos and meals stay on your device.")
                .font(WhoopType.caption(12))
                .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack { Text(title); Spacer(); Text(value).foregroundStyle(WhoopIOSDesign.textSecondary).monospacedDigit() }
    }

    private func restyleRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(WhoopType.body(14))
                .foregroundStyle(WhoopleRestyleCopy.title(colorScheme))
            Spacer()
            Text(value)
                .font(WhoopType.body(14))
                .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
                .monospacedDigit()
        }
    }
}
#endif
