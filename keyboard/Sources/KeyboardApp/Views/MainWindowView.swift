import SwiftUI

struct MainWindowView: View {
    @Bindable var viewModel: KeyboardViewModel

    var body: some View {
        ZStack(alignment: .bottom) {
            WindowVibrancyBackground(material: .underWindowBackground)
                .ignoresSafeArea()

            WindowChromeConfigurator()
                .frame(width: 0, height: 0)

            HStack(spacing: 12) {
                SidebarView(viewModel: viewModel)

                Group {
                    switch viewModel.selection {
                    case .allMappings, .category:
                        MappingsListView(viewModel: viewModel)
                    case .visualKeyboard:
                        VisualKeyboardView(viewModel: viewModel)
                    case .liveTester:
                        LiveTesterView(viewModel: viewModel)
                    case .appExceptions:
                        AppExceptionsView(viewModel: viewModel)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(12)

            // Floating Liquid Glass Toast
            if let toast = viewModel.toastMessage {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text(toast)
                        .font(.system(size: 12.5, weight: .semibold))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .liquidGlass(in: Capsule(), tint: .green)
                .padding(.bottom, 18)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.28, dampingFraction: 0.85), value: viewModel.toastMessage)
        .frame(minWidth: 920, minHeight: 600)
        .sheet(isPresented: $viewModel.isPresentingRuleEditor) {
            RuleEditorSheet(
                viewModel: viewModel,
                existingRule: viewModel.editingRule,
                initialCategory: viewModel.prefilledCategoryForNewRule,
                initialKeyCode: viewModel.prefilledKeyCodeForNewRule
            )
        }
    }
}
