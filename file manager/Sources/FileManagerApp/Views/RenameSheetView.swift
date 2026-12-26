import SwiftUI

struct RenameSheetView: View {
    @Bindable var viewModel: ExplorerViewModel
    @FocusState private var fieldFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                if let item = viewModel.renamingItem {
                    Image(nsImage: FileIconCache.shared.icon(for: item.url, size: 28))
                        .resizable()
                        .frame(width: 28, height: 28)
                }
                Text("Rename Item")
                    .font(.system(size: 15, weight: .semibold))
            }

            TextField("New name", text: $viewModel.renameText)
                .textFieldStyle(.roundedBorder)
                .focused($fieldFocused)
                .onSubmit {
                    viewModel.commitRename()
                }

            HStack {
                Spacer()
                Button("Cancel") {
                    viewModel.renamingItem = nil
                }
                .keyboardShortcut(.cancelAction)

                Button("Rename") {
                    viewModel.commitRename()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(viewModel.renameText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 360)
        .onAppear {
            fieldFocused = true
        }
    }
}
