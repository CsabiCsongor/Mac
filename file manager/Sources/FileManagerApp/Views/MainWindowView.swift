import SwiftUI

struct MainWindowView: View {
    @Bindable var viewModel: ExplorerViewModel

    var body: some View {
        ZStack {
            WindowVibrancyBackground(material: .underWindowBackground)
                .ignoresSafeArea()

            WindowChromeConfigurator()
                .frame(width: 0, height: 0)

            VStack(spacing: 4) {
                // 1. Floating Liquid Glass Tab Strip (Windows 11 Explorer placement)
                TabBarView(viewModel: viewModel)

                // 2. Navigation Buttons + Breadcrumb/Editable Address Bar + Inline Search
                NavigationBarView(viewModel: viewModel)

                // 3. Windows-Style Command Bar in Liquid Glass Pills
                CommandBarView(viewModel: viewModel)

                // 4. Three-Column Explorer Workspace: Navigation Pane + File View + Details Pane
                HStack(spacing: 10) {
                    if viewModel.showSidebar {
                        SidebarView(viewModel: viewModel)
                            .transition(.move(edge: .leading).combined(with: .opacity))
                    }

                    FileContentView(viewModel: viewModel)

                    if viewModel.showDetailsPane {
                        DetailsPaneView(viewModel: viewModel)
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)

                // 5. Windows-Style Bottom Status Bar
                StatusBarView(viewModel: viewModel)
            }
        }
        .frame(minWidth: 940, minHeight: 600)
        .sheet(isPresented: Binding(
            get: { viewModel.renamingItem != nil },
            set: { if !$0 { viewModel.renamingItem = nil } }
        )) {
            RenameSheetView(viewModel: viewModel)
        }
        .alert("File Operation Error", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {
                viewModel.errorMessage = nil
            }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
        .confirmationDialog(
            "Permanently delete \(viewModel.pendingPermanentDelete.count) \(viewModel.pendingPermanentDelete.count == 1 ? "item" : "items")?",
            isPresented: Binding(
                get: { !viewModel.pendingPermanentDelete.isEmpty },
                set: { if !$0 { viewModel.pendingPermanentDelete = [] } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete Permanently", role: .destructive) {
                viewModel.confirmPermanentDelete()
            }
            Button("Cancel", role: .cancel) {
                viewModel.pendingPermanentDelete = []
            }
        } message: {
            Text("This action cannot be undone. Items will bypass the Trash.")
        }
    }
}
