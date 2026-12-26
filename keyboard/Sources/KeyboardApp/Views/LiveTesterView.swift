import SwiftUI

struct LiveTesterView: View {
    @Bindable var viewModel: KeyboardViewModel

    var body: some View {
        VStack(spacing: 12) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Live Tester")
                        .font(.system(size: 18, weight: .bold))
                    Text("Type below to test AltGr + V (@), Ctrl + A / C / V, and swapped keys in real time.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Clear Log") {
                    viewModel.clearEventLog()
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .liquidGlass(in: Capsule(), interactive: true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .liquidGlass(in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            HStack(spacing: 12) {
                // Scratchpad
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label("Typing Playground", systemImage: "text.cursor")
                            .font(.system(size: 12.5, weight: .semibold))
                        Spacer()
                        Button("Insert Sample") {
                            viewModel.testerText = "Try selecting all with Ctrl+A, copying with Ctrl+C, pasting with Ctrl+V, or typing @ with AltGr+V!"
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.accentColor)
                    }

                    TextEditor(text: $viewModel.testerText)
                        .font(.system(size: 14, design: .monospaced))
                        .scrollContentBackground(.hidden)
                        .padding(10)
                        .background {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color.primary.opacity(0.04))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.75)
                                }
                        }
                }
                .padding(14)
                .liquidGlass(in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                // Live Event Stream
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label("Event Inspector", systemImage: "bolt.horizontal.circle")
                            .font(.system(size: 12.5, weight: .semibold))
                        Spacer()
                        Text("\(viewModel.eventLog.count) events")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }

                    if viewModel.eventLog.isEmpty {
                        VStack(spacing: 8) {
                            Spacer()
                            Image(systemName: "keyboard")
                                .font(.system(size: 28, weight: .light))
                                .foregroundStyle(.tertiary)
                            Text("Press any key or shortcut…")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                            Spacer()
                        }
                        .frame(maxWidth: .infinity)
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 6) {
                                ForEach(viewModel.eventLog) { item in
                                    HStack(spacing: 8) {
                                        Circle()
                                            .fill(item.wasRemapped ? Color.green : Color.secondary.opacity(0.4))
                                            .frame(width: 7, height: 7)

                                        VStack(alignment: .leading, spacing: 2) {
                                            HStack(spacing: 5) {
                                                Text(item.inputDescription)
                                                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                                Image(systemName: "arrow.right")
                                                    .font(.system(size: 9, weight: .bold))
                                                    .foregroundStyle(.secondary)
                                                Text(item.outputDescription)
                                                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                                    .foregroundStyle(item.wasRemapped ? .green : .secondary)
                                            }
                                            if let ruleName = item.ruleName {
                                                Text(ruleName)
                                                    .font(.system(size: 10))
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                        Spacer()
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background {
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .fill(item.wasRemapped ? Color.green.opacity(0.09) : Color.primary.opacity(0.04))
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(14)
                .frame(width: 320)
                .liquidGlass(in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
        .onAppear {
            viewModel.setLiveObservation(true)
        }
        .onDisappear {
            viewModel.setLiveObservation(false)
        }
    }
}
