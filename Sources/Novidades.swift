// Primeira abertura e Novidades: o que mostrar ao abrir, e as notas da versão tiradas do CHANGELOG.md.
// Só Foundation, para os testes (test.sh) compilarem este arquivo sozinho.
import Foundation

enum LaunchScreen: Equatable { case onboarding, whatsNew }

enum Novidades {
  static let onboardedKey = "onboarding.concluido"
  static let seenVersionKey = "versao.vista"

  static var currentVersion: String {
    Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
  }

  /// Instalação nova: onboarding. Versão diferente da última vista: Novidades. Senão, nada.
  static func screen(onboarded: Bool, seen: String?, current: String) -> LaunchScreen? {
    if !onboarded { return .onboarding }
    return seen == current ? nil : .whatsNew
  }

  /// Itens da seção "## [versão]" do CHANGELOG, sem o "- " do começo.
  static func notes(for version: String, in changelog: String) -> [String] {
    var inSection = false, out: [String] = []
    for line in changelog.components(separatedBy: .newlines) {
      if line.hasPrefix("## ") {
        if inSection { break }
        inSection = line.hasPrefix("## [\(version)]")
      } else if inSection, line.hasPrefix("- ") {
        out.append(String(line.dropFirst(2)))
      }
    }
    return out
  }

  static var bundledNotes: [String] {
    guard let url = Bundle.main.url(forResource: "CHANGELOG", withExtension: "md"),
          let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
    return notes(for: currentVersion, in: text)
  }
}
