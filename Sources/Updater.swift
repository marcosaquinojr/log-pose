// Atualizações automáticas pelo Sparkle 2: feed (appcast) nos Releases do GitHub, assinado com EdDSA.
// O endereço do feed (SUFeedURL) e a chave pública (SUPublicEDKey) ficam no Info.plist, gerado pelo install.sh.
import SwiftUI
import Sparkle

final class Updater: ObservableObject {
  static let shared = Updater()
  let controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
  @Published var canCheck = false

  private init() {
    controller.updater.publisher(for: \.canCheckForUpdates).assign(to: &$canCheck)
  }

  var automatic: Bool {
    get { controller.updater.automaticallyChecksForUpdates }
    set { objectWillChange.send(); controller.updater.automaticallyChecksForUpdates = newValue }
  }

  func check() { controller.checkForUpdates(nil) }
}

/// Item "Procurar atualizações…" do menu do app.
struct CheckForUpdatesButton: View {
  @ObservedObject var updater = Updater.shared
  var body: some View {
    Button("Procurar atualizações…") { updater.check() }.disabled(!updater.canCheck)
  }
}
