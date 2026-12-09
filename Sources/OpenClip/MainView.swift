import SwiftUI

struct MainView: View {
    @ObservedObject var state: AppState

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            preview
        }
        .overlay(alignment: .bottom) {
            if let status = state.status {
                Text(status)
                    .font(.callout)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.regularMaterial, in: Capsule())
                    .shadow(radius: 4, y: 1)
                    .padding(.bottom, 16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: state.status)
    }

    private var toolbar: some View {
        HStack(spacing: 10) {
            Button(action: state.newSnip) {
                Label("New", systemImage: "plus.viewfinder")
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .help("Take a new snip (⌘N)")

            Picker("Mode", selection: $state.mode) {
                ForEach(CaptureMode.allCases) { mode in
                    Label(mode.title, systemImage: mode.symbol).tag(mode)
                }
            }
            .labelsHidden()
            .fixedSize()
            .help("Snip mode")

            Picker("Delay", selection: $state.delay) {
                ForEach(CaptureDelay.allCases) { delay in
                    Text(delay.title).tag(delay)
                }
            }
            .labelsHidden()
            .fixedSize()
            .help("Timer: wait before capturing")

            Spacer()

            if let snip = state.snip {
                Text("\(snip.image.width) × \(snip.image.height)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            Button(action: state.copy) {
                Label("Copy", systemImage: "doc.on.doc")
            }
            .disabled(state.snip == nil)
            .help("Copy to clipboard (⌘C)")

            Button(action: state.save) {
                Label("Save", systemImage: "square.and.arrow.down")
            }
            .disabled(state.snip == nil)
            .help("Save as… (⌘S)")
        }
        .padding(12)
    }

    @ViewBuilder
    private var preview: some View {
        if let snip = state.snip {
            Image(nsImage: snip.nsImage)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(maxWidth: snip.pointSize.width, maxHeight: snip.pointSize.height)
                .shadow(color: .black.opacity(0.25), radius: 6, y: 2)
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(nsColor: .underPageBackgroundColor))
        } else {
            VStack(spacing: 10) {
                Image(systemName: "plus.viewfinder")
                    .font(.system(size: 44, weight: .light))
                    .foregroundStyle(.secondary)
                Text("Take a snip")
                    .font(.title3.weight(.medium))
                Text("Press New or ⌘N")
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
