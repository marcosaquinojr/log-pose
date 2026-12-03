// Testes da primeira abertura e das Novidades (./test.sh). Sem framework: cada check falha com exit 1.
import Foundation

var falhas = 0
func check(_ ok: Bool, _ msg: String, line: Int = #line) {
  if !ok { falhas += 1; print("FALHOU (linha \(line)): \(msg)") }
}

// Qual tela abre.
check(Novidades.screen(onboarded: false, seen: nil, current: "1.0.0") == .onboarding, "instalação nova: onboarding")
check(Novidades.screen(onboarded: false, seen: "0.9.0", current: "1.0.0") == .onboarding, "onboarding vem antes das Novidades")
check(Novidades.screen(onboarded: true, seen: "1.0.0", current: "1.0.0") == nil, "mesma versão: nada")
check(Novidades.screen(onboarded: true, seen: "1.0.0", current: "1.1.0") == .whatsNew, "versão nova: Novidades")
check(Novidades.screen(onboarded: true, seen: nil, current: "1.0.0") == .whatsNew, "sem versão vista: Novidades")

// Notas tiradas do CHANGELOG.
let exemplo = """
# Changelog
## [1.1.0] - 2027-01-01
- Novo A
- Novo B
## [1.0.0] - 2026-12-03
- Primeira
"""
check(Novidades.notes(for: "1.1.0", in: exemplo) == ["Novo A", "Novo B"], "seção da versão")
check(Novidades.notes(for: "1.0.0", in: exemplo) == ["Primeira"], "última seção")
check(Novidades.notes(for: "2.0.0", in: exemplo).isEmpty, "versão sem seção")

// A versão do install.sh precisa ter seção no CHANGELOG.md de verdade.
let raiz = URL(fileURLWithPath: CommandLine.arguments[1])
let install = try! String(contentsOf: raiz.appendingPathComponent("install.sh"), encoding: .utf8)
let versao = install.components(separatedBy: "\n").first { $0.hasPrefix("VERSION=") }?
  .replacingOccurrences(of: "VERSION=", with: "").replacingOccurrences(of: "\"", with: "") ?? ""
let changelog = try! String(contentsOf: raiz.appendingPathComponent("CHANGELOG.md"), encoding: .utf8)
check(!versao.isEmpty && !Novidades.notes(for: versao, in: changelog).isEmpty, "CHANGELOG tem a versão \(versao)")

print(falhas == 0 ? "ok: todos os testes passaram" : "\(falhas) teste(s) falharam")
exit(falhas == 0 ? 0 : 1)
