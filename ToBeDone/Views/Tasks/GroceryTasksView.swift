//
//  GroceryTasksView.swift
//  ToBeDone
//

import SwiftUI
import SwiftData

struct GroceryTasksView: View {
    @Query private var groceryItems: [GroceryItemModel]
    @Environment(\.modelContext) private var modelContext

    @State private var newItemName: String = ""
    /// The name you gave Grocery in Settings
    @AppStorage(GroceryName.key) private var groceryName: String = GroceryName.defaultName
    private var name: String { GroceryName.display(groceryName) }
    @State private var editingItem: GroceryItemModel?

    var body: some View {
        Group {
            VStack(alignment: .leading, spacing: 16) {
                            // ✅ Custom large title — not next to the back button
                            Text(name)
                                .font(.largeTitle)
                                .fontWeight(.bold)
                                .foregroundColor(.yellow)
                                .padding(.horizontal)
                                .padding(.top)
            // Plain Form (no KeyboardDismissWrapper), so Edit windows and the list update normally
                Form {
                    // 🔹 Add New Grocery Item
                    Section(header: Text("Add Item to \(name)")) {
                        TextField("Item Name", text: $newItemName)
                            .submitLabel(.done)
                            .onSubmit {
                                dismissKeyboard()
                            }

                        Button("Add Item") {
                            let name = newItemName.trimmingCharacters(in: .whitespaces)
                            guard !name.isEmpty else { return }
                            let item = GroceryItemModel(name: name)
                            modelContext.insert(item)
                            try? modelContext.save()   // save now, don't wait for autosave
                            newItemName = ""
                            Toast.show("Item added")
                        }
                        .buttonStyle(.borderedProminent)   // blue, like Export
                        .frame(maxWidth: .infinity, alignment: .trailing)   // right side of the screen
                    }

                    // 🔸 Grocery Items Not Bought Yet
                    Section(header: Text("\(name) – tap when bought, hold to edit")) {
                        ForEach(sortedItems().filter { !$0.isBought }, id: \.id) { item in
                            groceryRow(item)
                        }
                    }

                    // ✅ Bought Items Section
                    Section(header: Text("Bought Items")) {
                        ForEach(sortedItems().filter { $0.isBought }, id: \.id) { item in
                            groceryRow(item)
                        }.onDelete(perform: deleteCompletedTasks)
                    }
                }
                .scrollDismissesKeyboard(.interactively)
                .toolbar {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("Done") {
                            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                        }
                    }
                }
            .navigationBarTitleDisplayMode(.inline) // optional
            .navigationTitle("")
            .sheet(item: $editingItem) { EditGroceryItemSheet(item: $0) }

            }
        }
        .firstTimeTip("grocery", title: "💡 Tip", message: "Never go grocery shopping when you're hungry – you'll buy more than you need.",
                      // Only for the grocery list: not once it has been renamed in Settings
                      enabled: name == GroceryName.defaultName)
    }

    @ViewBuilder
    private func groceryRow(_ item: GroceryItemModel) -> some View {
        HStack {
            Text(item.name)
                .strikethrough(item.isBought)
            Spacer()
        }
        .contentShape(Rectangle())
        .onTapGesture {
            toggleItem(item)
        }
        .editAction { editingItem = item }   // swipe right or touch and hold
    }

    private func toggleItem(_ item: GroceryItemModel) {
        item.isBought.toggle()
        try? modelContext.save()
    }

    private func sortedItems() -> [GroceryItemModel] {
        groceryItems.sorted {
            if $0.isBought == $1.isBought {
                return $0.name < $1.name
            }
            return !$0.isBought && $1.isBought
        }
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder),
                                        to: nil, from: nil, for: nil)
    }
    private func deleteCompletedTasks(at offsets: IndexSet) {
        // Only the "Bought Items" list can be swiped, so map offsets to that list
        let completedTasks = sortedItems().filter { $0.isBought }
        for index in offsets {
            let taskToDelete = completedTasks[index]
            modelContext.delete(taskToDelete)
        }
        try? modelContext.save()
    }

}
