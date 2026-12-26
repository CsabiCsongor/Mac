import SwiftUI

struct MainWindowView: View {
    @Bindable var viewModel: SnipViewModel

    var body: some View {
        ZStack {
            WindowVibrancyBackground(material: .underWindowBackground)
                .ignoresSafeArea()

            WindowChromeConfigurator(
                onWindowReady: { window in
                    viewModel.mainWindow = window
                },
                onWindowClose: {
                    viewModel.handleWindowClosedWithoutSaving()
                }
            )
            .frame(width: 0, height: 0)

            VStack(spacing: 4) {
                ToolbarView(viewModel: viewModel)
                SnipCanvasView(viewModel: viewModel)
                StatusBarView(viewModel: viewModel)
            }
        }
        .frame(minWidth: 960, minHeight: 560)
        .alert("Snipping Tool", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {
                viewModel.errorMessage = nil
            }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }
}
