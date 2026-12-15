import StoreKit
import SwiftUI

/// Optional tips of a few sizes, for anyone who wants to support Lectern. They unlock nothing.
struct TipJarView: View {
    @Environment(ExtrasStore.self) private var extras

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Support Lectern")
                .font(.headline)
                .foregroundStyle(Theme.ink)
            Text("No ads, no accounts, no servers. If Lectern helps you study, you can leave a tip.")
                .font(.subheadline)
                .foregroundStyle(Theme.inkSubtle)
            HStack(spacing: 10) {
                ForEach(extras.tips, id: \.id) { product in
                    Button {
                        Task { await extras.tip(product) }
                    } label: {
                        VStack(spacing: 2) {
                            Text(product.displayName).font(.footnote)
                            Text(product.displayPrice).font(.subheadline.weight(.semibold))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(Theme.accent)
                    .disabled(extras.isWorking)
                }
            }
            if extras.tips.isEmpty {
                ProgressView().frame(maxWidth: .infinity)
            }
        }
        .task { await extras.loadTips() }
        .alert("Thank you!", isPresented: Bindable(extras).justTipped) {
            Button("OK") {}
        } message: {
            Text("Your tip helps keep Lectern free and ad-free.")
        }
    }
}
