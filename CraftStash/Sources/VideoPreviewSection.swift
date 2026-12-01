import SwiftUI

/// MOCK-UP for user testing: what the crafting video row will look like.
/// Nothing here is fetched from YouTube; the cards are clearly labelled as samples.
/// Tapping a card opens a real YouTube search on its topic. See the roadmap for
/// the real version (default channels, then Google sign-in with a crafting filter).
struct VideoPreviewSection: View {
    @Binding var webPage: WebPage?
    @State private var showingConnectInfo = false

    private struct SampleVideo: Identifiable {
        let id = UUID()
        let channel: String
        let topic: String
        let length: String
        let colours: [Color]
        let symbol: String
    }

    private let samples: [SampleVideo] = [
        .init(channel: "Tim Holtz", topic: "Winter tags with Distress Oxide", length: "18:42",
              colours: [.blue, .teal], symbol: "snowflake"),
        .init(channel: "Ranger Ink", topic: "Blending Distress inks", length: "9:15",
              colours: [.red, .orange], symbol: "drop.fill"),
        .init(channel: "Sizzix", topic: "Layered Christmas die cuts", length: "12:03",
              colours: [.green, .mint], symbol: "scissors"),
        .init(channel: "Stampers Anonymous", topic: "Stamping a vintage card", length: "15:27",
              colours: [.brown, .orange], symbol: "seal.fill"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HomeSectionHeader(title: "New crafting videos", subtitle: "Preview: sample videos for now") {
                Button {
                    showingConnectInfo = true
                } label: {
                    Label("Connect YouTube", systemImage: "play.rectangle")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 12) {
                    ForEach(samples) { video in
                        Button {
                            if let url = IdeaSearch.youTube.url(for: "\(video.channel) \(video.topic)") {
                                webPage = WebPage(url: url)
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                ZStack(alignment: .bottomTrailing) {
                                    LinearGradient(colors: video.colours.map { $0.opacity(0.75) },
                                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                                        .overlay {
                                            Image(systemName: video.symbol)
                                                .font(.system(size: 34))
                                                .foregroundStyle(.white.opacity(0.9))
                                        }
                                        .overlay(alignment: .topLeading) {
                                            Text("SAMPLE")
                                                .font(.caption2.bold())
                                                .padding(.horizontal, 6).padding(.vertical, 2)
                                                .background(.black.opacity(0.45), in: Capsule())
                                                .foregroundStyle(.white)
                                                .padding(6)
                                        }
                                    Text(video.length)
                                        .font(.caption2.monospacedDigit().bold())
                                        .padding(.horizontal, 5).padding(.vertical, 2)
                                        .background(.black.opacity(0.7), in: RoundedRectangle(cornerRadius: 4))
                                        .foregroundStyle(.white)
                                        .padding(6)
                                }
                                .frame(width: 220, height: 124)
                                .clipShape(RoundedRectangle(cornerRadius: 12))

                                Text(video.topic)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.primary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                Text(video.channel)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(width: 220, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
            }
        }
        .alert("Connect YouTube", isPresented: $showingConnectInfo) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Coming soon: sign in with Google so this row shows new crafting videos from the channels you follow and like, filtered to crafting only.")
        }
    }
}
