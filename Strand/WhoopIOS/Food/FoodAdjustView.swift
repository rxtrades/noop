#if os(iOS)
import SwiftUI
import FoodLog

/// Edit a draft or logged meal: change grams, remove items, add from the bundled USDA table by search,
/// or add a custom item by hand. Totals update live, carbs/sugar first.
struct FoodAdjustView: View {
    @Binding var items: [MealItem]
    let table: FoodTable
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.whoopleRestyleActive) private var whoopleRestyleActive
    @State private var query = ""
    @State private var showCustom = false

    private var totals: Nutrients { Nutrients.sum(items.map(\.nutrients)) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    FoodMacroLead(n: totals, size: 26)
                        .listRowBackground(whoopleRestyleActive ? WhoopleRestylePalette.sheetBackground(colorScheme) : WhoopIOSDesign.card)
                }
                Section {
                    if items.isEmpty {
                        Text("No items yet. Search below or add one by hand.")
                            .font(WhoopType.body(14)).foregroundStyle(WhoopIOSDesign.inkSecondary(colorScheme, whoople: whoopleRestyleActive))
                            .listRowBackground(whoopleRestyleActive ? WhoopleApexTheme.card(colorScheme) : WhoopIOSDesign.card)
                    }
                    ForEach($items) { $item in
                        FoodItemEditorRow(item: $item)
                            .listRowBackground(whoopleRestyleActive ? WhoopleApexTheme.card(colorScheme) : WhoopIOSDesign.card)
                    }
                    .onDelete { items.remove(atOffsets: $0) }
                } header: { header("In this meal") }

                Section {
                    TextField("Search foods (e.g. rice, apple)", text: $query)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .listRowBackground(whoopleRestyleActive ? WhoopleApexTheme.card(colorScheme) : WhoopIOSDesign.cardRaised)
                    ForEach(table.search(query, limit: query.isEmpty ? 0 : 25)) { entry in
                        Button { add(entry) } label: { searchRow(entry) }
                            .listRowBackground(whoopleRestyleActive ? WhoopleApexTheme.card(colorScheme) : WhoopIOSDesign.card)
                    }
                    Button { showCustom = true } label: {
                        Label("Add a custom item", systemImage: "square.and.pencil")
                            .font(WhoopType.cardTitle(15))
                            .foregroundStyle(WhoopIOSDesign.inkPrimary(colorScheme, whoople: whoopleRestyleActive))
                    }
                    .listRowBackground(whoopleRestyleActive ? WhoopleApexTheme.card(colorScheme) : WhoopIOSDesign.card)
                } header: { header("Add food") } footer: {
                    Text(table.source).font(WhoopType.caption(10)).foregroundStyle(WhoopIOSDesign.textTertiary)
                }
            }
            .scrollContentBackground(.hidden)
            .background(
                (whoopleRestyleActive
                 ? WhoopleRestylePalette.canvasBackground(colorScheme)
                 : WhoopIOSDesign.background)
                .ignoresSafeArea()
            )
            .navigationTitle("Adjust")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.fontWeight(.semibold)
                }
            }
            .sheet(isPresented: $showCustom) {
                FoodCustomItemView { items.append($0) }
                    .presentationDetents([.large])
            }
        }
        .preferredColorScheme(whoopleRestyleActive ? nil : .dark)
        .tint(whoopleRestyleActive ? WhoopleRestylePalette.accentCyan : .white)
    }

    private func header(_ t: String) -> some View {
        Text(t.uppercased()).font(WhoopType.labelCaps()).tracking(WhoopType.labelTracking)
            .foregroundStyle(WhoopIOSDesign.textSecondary)
    }

    private func searchRow(_ e: FoodEntry) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(e.name).font(WhoopType.body(15)).foregroundStyle(WhoopleRestylePalette.ink)
                Text("\(Int(e.defaultPortionG)) g portion").font(WhoopType.caption()).foregroundStyle(WhoopIOSDesign.textTertiary)
            }
            Spacer()
            let n = e.per100g.forGrams(e.defaultPortionG)
            Text("\(FoodStyle.grams(n.carbs)) g carbs").font(WhoopType.rowCaps()).foregroundStyle(FoodStyle.carbs)
            Image(systemName: "plus.circle.fill").foregroundStyle(WhoopIOSDesign.textBody)
        }
    }

    private func add(_ e: FoodEntry) {
        items.append(MealItem(entry: e))
        query = ""
    }
}

/// One item: name, carbs/sugar for the current grams, and a grams field with ±10 g steps.
struct FoodItemEditorRow: View {
    @Binding var item: MealItem

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(item.name).font(WhoopType.cardTitle(16)).foregroundStyle(WhoopleRestylePalette.ink).lineLimit(1)
                Spacer()
                Text("\(FoodStyle.grams(item.nutrients.carbs)) g carbs").font(WhoopType.rowCaps()).foregroundStyle(FoodStyle.carbs)
                Text("\(FoodStyle.grams(item.nutrients.sugar)) g sugar").font(WhoopType.rowCaps()).foregroundStyle(FoodStyle.sugar)
            }
            HStack(spacing: 10) {
                stepButton("minus") { item.grams = max(0, item.grams - 10) }
                TextField("Grams", value: $item.grams, format: .number.precision(.fractionLength(0)))
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.center)
                    .font(WhoopType.metric(20)).monospacedDigit()
                    .frame(width: 80)
                Text("g").foregroundStyle(WhoopIOSDesign.textSecondary)
                stepButton("plus") { item.grams += 10 }
                Spacer()
            }
        }
        .padding(.vertical, 4)
    }

    private func stepButton(_ icon: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 13, weight: .bold)).foregroundStyle(WhoopleRestylePalette.ink)
                .frame(width: 34, height: 34).background(Circle().fill(WhoopIOSDesign.cardRaised))
        }
        .buttonStyle(.plain)
    }
}

/// Hand entry for something not in the table: totals for the portion eaten.
struct FoodCustomItemView: View {
    var onAdd: (MealItem) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var grams: Double = 100
    @State private var carbs: Double = 0
    @State private var sugar: Double = 0
    @State private var fiber: Double = 0
    @State private var protein: Double = 0
    @State private var fat: Double = 0
    @State private var kcal: Double = 0

    var body: some View {
        NavigationStack {
            Form {
                Section("Food") {
                    TextField("Name", text: $name)
                    number("Portion (g)", $grams)
                }
                Section("Carbs and sugar (for this portion)") {
                    number("Carbs (g)", $carbs)
                    number("Sugar (g)", $sugar)
                    number("Fiber (g)", $fiber)
                }
                Section("Other") {
                    number("Protein (g)", $protein)
                    number("Fat (g)", $fat)
                    number("Energy (kcal)", $kcal)
                }
            }
            .scrollContentBackground(.hidden)
            .background(WhoopIOSDesign.background.ignoresSafeArea())
            .navigationTitle("Custom item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        let totals = Nutrients(carbs: carbs, sugar: sugar, fiber: fiber, protein: protein, fat: fat, kcal: kcal)
                        onAdd(.custom(name: name.trimmingCharacters(in: .whitespaces), grams: grams, totals: totals))
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || grams <= 0)
                }
            }
        }
        .tint(.white)
    }

    private func number(_ title: String, _ value: Binding<Double>) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField("0", value: value, format: .number.precision(.fractionLength(0...1)))
                .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 90)
        }
    }
}
#endif
