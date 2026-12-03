// Processos, Armazenamento, Limpeza e Inicialização.
import SwiftUI
import AppKit

private var iconCache: [String: NSImage] = [:]
func appIcon(_ path: String?) -> NSImage? {
  guard let path else { return nil }
  if let i = iconCache[path] { return i }
  let i = NSWorkspace.shared.icon(forFile: path)
  iconCache[path] = i
  return i
}

// ---------- processos ----------

struct ProcessesView: View {
  @EnvironmentObject var m: Monitor
  @State private var sortByMem = false
  @State private var search = ""
  @State private var confirm: ProcGroup?
  // Processos do sistema e protegidos ficam recolhidos: não dá para encerrá-los mesmo.
  @AppStorage("processos.mostrarSistema") private var showSystem = false
  @AppStorage("processos.mostrarSeus") private var showMine = true

  var rows: [ProcGroup] {
    let list = search.isEmpty ? m.processes : m.processes.filter { $0.name.localizedCaseInsensitiveContains(search) }
    return list.sorted { sortByMem ? $0.mem > $1.mem : $0.cpu > $1.cpu }
  }
  var mine: [ProcGroup] { rows.filter(\.canQuit) }
  // Escala da barra de uso: o maior valor da métrica que está ordenando a lista.
  var topUse: Double { rows.map { sortByMem ? $0.mem : $0.cpu }.max() ?? 0 }
  func use(_ g: ProcGroup) -> Double { topUse > 0 ? (sortByMem ? g.mem : g.cpu) / topUse : 0 }
  var system: [ProcGroup] { rows.filter { !$0.canQuit } }

  var body: some View {
    Page {
      PageHeader(breadcrumbs: ["Log Pose", "Monitorar", "Processos"], title: "Processos",
                 description: "Apps e processos agrupados pelo nome, atualizados a cada 6 segundos enquanto esta tela está aberta.",
                 meta: [PageMeta(icon: "square.stack.3d.up", label: "Grupos", value: "\(m.processes.count)"),
                        PageMeta(icon: "app", label: "Apps", value: "\(m.processes.filter(\.isApp).count)")])

      HStack(spacing: 12) {
        HStack(spacing: 8) {
          Image(systemName: "magnifyingglass").font(.system(size: 12)).foregroundStyle(CS.textTertiary)
          TextField("Buscar processo", text: $search).textFieldStyle(.plain).font(CS.body)
        }
        .padding(.horizontal, 10).frame(width: 260, height: 36)
        .background(CS.bgSurface, in: RoundedRectangle(cornerRadius: CS.radiusControl, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: CS.radiusControl, style: .continuous).strokeBorder(CS.borderStrong))
        Spacer()
        Text("Ordenar por").font(CS.bodySM).foregroundStyle(CS.textSecondary)
        SegmentedControl(selection: $sortByMem, items: [(false, "CPU"), (true, "Memória")])
      }

      Card(padding: 0) {
        VStack(spacing: 0) {
          TableHeaderRow {
            Text("Nome").frame(maxWidth: .infinity, alignment: .leading)
            Text(sortByMem ? "Uso · memória" : "Uso · CPU").frame(width: 140, alignment: .leading)
            Text("CPU").frame(width: 80, alignment: .trailing)
            Text("Memória").frame(width: 100, alignment: .trailing)
            Text("").frame(width: 100)
          }
          if m.processes.isEmpty {
            EmptyState(icon: "hourglass", title: "Lendo processos")
          } else if rows.isEmpty {
            EmptyState(icon: "magnifyingglass", title: "Nenhum processo com esse nome",
                       description: "Ajustar a busca amplia a lista.") {
              Button("Limpar busca") { search = "" }.buttonStyle(.ds(.secondary, .small))
            }
          }
          if !rows.isEmpty {
            // Com busca, os dois grupos abrem para o resultado não ficar escondido.
            let searching = !search.isEmpty
            ProcessSection(title: "Seus apps e processos", note: "Podem ser encerrados", groups: mine,
                           expanded: searching || showMine) { showMine.toggle() }
            if searching || showMine { ForEach(mine) { g in ProcessRow(g: g, use: use(g)) { confirm = g } } }
            ProcessSection(title: "Sistema e protegidos", note: "Do macOS ou essenciais, sem a opção Encerrar", groups: system,
                           expanded: searching || showSystem) { showSystem.toggle() }
            if searching || showSystem { ForEach(system.prefix(80)) { g in ProcessRow(g: g, use: use(g)) { confirm = g } } }
          }
        }
      }
    }
    .onAppear { m.watchProcesses = true; m.refreshProcesses() }
    .onDisappear { m.watchProcesses = false }
    .alert("Encerrar \(confirm?.name ?? "")?", isPresented: Binding(get: { confirm != nil }, set: { if !$0 { confirm = nil } })) {
      Button("Cancelar", role: .cancel) {}
      Button("Encerrar", role: .destructive) {
        if let g = confirm { m.perform({ Processes.quit(g) }) { m.refreshProcesses() } }
      }
    } message: {
      Text(confirm?.isApp == true ? "O app recebe o pedido de encerrar e pode perguntar se você quer salvar documentos."
                                  : "Os processos recebem o sinal para encerrar. Trabalho não salvo pode ser perdido.")
    }
  }
}

// Linha de grupo recolhível, com o total de CPU e memória do grupo.
struct ProcessSection: View {
  let title: String
  let note: String
  let groups: [ProcGroup]
  let expanded: Bool
  let toggle: () -> Void
  @State private var hover = false

  var body: some View {
    Button(action: { withAnimation(.easeInOut(duration: 0.2)) { toggle() } }) {
      HStack(spacing: 12) {
        HStack(spacing: 8) {
          Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(CS.textTertiary)
            .rotationEffect(.degrees(expanded ? 90 : 0))
          Text(title.uppercased()).font(CS.mono(11.5, .semibold))
            .tracking(1.3).foregroundStyle(CS.textPrimary)
          Badge(text: "\(groups.count)", tone: .neutral)
          Text(note).font(CS.caption).foregroundStyle(CS.textTertiary).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        Color.clear.frame(width: 140, height: 1)
        Text(String(format: "%.1f%%", groups.reduce(0) { $0 + $1.cpu })).frame(width: 80, alignment: .trailing)
        Text(fmtMem(groups.reduce(0) { $0 + $1.mem })).frame(width: 100, alignment: .trailing)
        Text(expanded ? "Recolher" : "Mostrar").font(CS.mono(10.5, .semibold))
          .textCase(.uppercase).tracking(1).foregroundStyle(CS.textBrand)
          .frame(width: 100, alignment: .trailing)
      }
      .font(CS.bodySM.weight(.semibold)).monospacedDigit().foregroundStyle(CS.textSecondary)
      .padding(.horizontal, 16).frame(height: 40)
      .background(hover ? CS.bgHover : CS.bgSubtle)
      .overlay(alignment: .bottom) { Rectangle().fill(CS.border).frame(height: 1) }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .onHover { hover = $0 }
    .animation(CS.hover, value: hover)
    .accessibilityLabel("\(title), \(groups.count) itens, \(expanded ? "aberto" : "recolhido")")
  }
}

struct ProcessRow: View {
  let g: ProcGroup
  var use: Double = 0
  let onQuit: () -> Void

  var body: some View {
    TableRowView { hover in
      HStack(spacing: 10) {
        if let icon = appIcon(g.appPath) {
          Image(nsImage: icon).resizable().frame(width: 20, height: 20)
        } else {
          Image(systemName: "gearshape").font(.system(size: 11)).foregroundStyle(CS.textTertiary).frame(width: 20, height: 20)
            .background(CS.bgHover, in: RoundedRectangle(cornerRadius: 5))
        }
        Text(g.name).font(CS.inter(14, .medium)).foregroundStyle(CS.textPrimary).lineLimit(1)
        if g.pids.count > 1 { Badge(text: "\(g.pids.count)", tone: .neutral) }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      SegmentedBar(value: use, color: g.canQuit ? CS.accent : CS.textTertiary).frame(width: 140, height: 10)
      Text(String(format: "%.1f%%", g.cpu)).font(CS.dot(15)).frame(width: 80, alignment: .trailing)
        .foregroundStyle(g.cpu > 80 ? CS.dangerText : CS.textPrimary)
      Text(fmtMem(g.mem)).font(CS.dot(15)).frame(width: 100, alignment: .trailing).foregroundStyle(CS.textPrimary)
      HStack {
        if g.canQuit {
          Button("Encerrar", action: onQuit).buttonStyle(.ds(hover ? .danger : .ghost, .xs))
        } else {
          Image(systemName: "lock.fill").font(.system(size: 10)).foregroundStyle(CS.textTertiary.opacity(0.6))
            .help("Protegido ou do sistema")
        }
      }
      .frame(width: 100, alignment: .trailing)
    }
    .font(CS.bodySM).monospacedDigit()
  }
}

// ---------- armazenamento ----------

struct StorageView: View {
  @EnvironmentObject var m: Monitor

  var meta: [PageMeta] {
    if m.storageRunning { return [PageMeta(icon: "arrow.triangle.2.circlepath", label: "Medindo", value: m.storageCurrent ?? "…")] }
    if let at = m.storage.at { return [PageMeta(icon: "clock", label: "Última análise", value: at.formatted(date: .abbreviated, time: .shortened))] }
    return []
  }

  func items(_ list: [SizedItem]) -> [BarListItem] {
    list.map { BarListItem(id: $0.path, name: $0.name, value: $0.size, display: fmtBytes($0.size)) }
  }

  var body: some View {
    Page {
      PageHeader(breadcrumbs: ["Log Pose", "Monitorar", "Armazenamento"], title: "Armazenamento",
                 description: "O que ocupa espaço na sua pasta pessoal. Clique em um item para abrir no Finder.", meta: meta)

      // Total medido em destaque e a ação principal (analisar) logo abaixo.
      Card(padding: CS.chartPad + 4) {
        VStack(alignment: .leading, spacing: 18) {
          HStack(alignment: .bottom, spacing: 24) {
            VStack(alignment: .leading, spacing: 6) {
              Overline(text: "Pasta pessoal · total medido")
              BigNumber(text: m.storage.home.isEmpty ? "0,00 GB" : fmtBytes(m.storage.home.reduce(0) { $0 + $1.size }), dim: m.storage.home.isEmpty)
            }
            Spacer(minLength: 0)
            if let ov = m.overview, let d = ov.root {
              VStack(alignment: .trailing, spacing: 6) {
                Overline(text: "Disco livre")
                Text(fmtBytes(d.avail)).font(CS.dot(28)).foregroundStyle(CS.textPrimary)
              }
            }
          }
          // Pastas medidas uma a uma, sem total conhecido: a barra vazia só brilha para mostrar que está trabalhando.
          if m.storageRunning { SegmentedBar(value: 0, working: true).frame(height: 14) }
          BigActionButton(title: m.storageRunning ? "Analisando" : m.storage.at == nil ? "Analisar" : "Analisar de novo",
                          symbol: "arrow.clockwise") { m.analyzeStorage() }
            .disabled(m.storageRunning)
        }
      }

      HStack(alignment: .top, spacing: CS.gap) {
        Card(padding: CS.chartPad) {
          VStack(alignment: .leading, spacing: 24) {
            CardHeader(title: "Pasta pessoal", subtitle: "Pastas de primeiro nível")
            if m.storage.home.isEmpty {
              EmptyState(icon: "folder", title: "Nada medido ainda", description: "A primeira análise leva alguns minutos.")
            } else {
              BarList(items: items(m.storage.home), color: CS.chart1) { Maintenance.reveal($0.id) }
            }
          }
        }
        Card(padding: CS.chartPad) {
          VStack(alignment: .leading, spacing: 24) {
            CardHeader(title: "Biblioteca", subtitle: "As 10 maiores pastas")
            if m.storage.library.isEmpty {
              EmptyState(icon: "books.vertical", title: "Biblioteca não medida", description: "Aparece depois da análise.")
            } else {
              BarList(items: items(m.storage.library), color: CS.chart5) { Maintenance.reveal($0.id) }
            }
          }
        }
      }

      Card(padding: 0) {
        VStack(alignment: .leading, spacing: 0) {
          CardHeader(title: "Itens grandes", subtitle: "Acima de 200 MB em Downloads, Mesa e Filmes").padding(CS.chartPad)
          if m.storage.big.isEmpty {
            EmptyState(icon: "doc.text.magnifyingglass", title: "Nenhum item grande encontrado",
                       description: "Rodar a análise procura de novo.")
          } else {
            TableHeaderRow {
              Text("Nome").frame(maxWidth: .infinity, alignment: .leading)
              Text("Tamanho").frame(width: 100, alignment: .trailing)
              Text("").frame(width: 90)
            }
          }
          ForEach(m.storage.big) { it in
            TableRowView { _ in
              Image(nsImage: appIcon(it.path) ?? NSImage()).resizable().frame(width: 22, height: 22)
              VStack(alignment: .leading, spacing: 1) {
                Text(it.name).font(CS.inter(14, .medium)).foregroundStyle(CS.textPrimary).lineLimit(1)
                Text(it.path.replacingOccurrences(of: HOME, with: "~")).font(CS.caption).foregroundStyle(CS.textTertiary).lineLimit(1)
              }
              .frame(maxWidth: .infinity, alignment: .leading)
              .padding(.vertical, 8)
              Text(fmtBytes(it.size)).font(CS.dot(16)).foregroundStyle(CS.textPrimary).frame(width: 100, alignment: .trailing)
              Button("Mostrar") { Maintenance.reveal(it.path) }.buttonStyle(.ds(.ghost, .xs)).frame(width: 90, alignment: .trailing)
            }
          }
        }
      }
    }
  }
}

// ---------- limpeza ----------

struct CleanupView: View {
  @EnvironmentObject var m: Monitor
  @State private var confirmClean = false
  @State private var confirmTrash = false

  var body: some View {
    Page {
      if !m.scanned && m.targets.isEmpty {
        ScanHero()   // montando a lista: ainda não há itens para mostrar
      } else {
        CleanHero(confirmAll: {
          m.selected = m.selected.count == m.targets.count ? [] : Set(m.targets.map(\.id))
        })
        ForEach(Cleanup.groupOrder, id: \.self) { group in
          // Na análise, só os itens já na fila (caches pequenos ficam de fora).
          let items = m.targets.filter { $0.group == group && (!m.scanning || m.itemProgress[$0.id] != nil) }
          if !items.isEmpty { CleanGroup(title: group, items: items) }
        }
        if m.targets.isEmpty && !m.scanning {
          Card { EmptyState(icon: "checkmark.seal", title: "Nada relevante para limpar", description: "Caches e downloads estão em dia.") }
        }
      }
    }
    // Tema padrão: a ação principal fica fixa no rodapé, grande, na cor principal.
    .safeAreaInset(edge: .bottom, spacing: 0) {
      if m.scanned {
        HStack(spacing: 12) {
          // Painel da Lixeira à esquerda (o "destino" da referência) e a ação principal à direita.
          VStack(alignment: .leading, spacing: 10) {
            Overline(text: "Destino · Lixeira")
            HStack(spacing: 10) {
              if m.trashSize > 0 { DotValue(text: fmtBytes(m.trashSize), size: 20) }
              else { Text("Vazia").font(CS.mono(12, .semibold)).foregroundStyle(CS.textSecondary) }
              Spacer(minLength: 0)
              Button("Esvaziar Lixeira…") { confirmTrash = true }.buttonStyle(.ds(.danger, .xs)).disabled(m.trashSize == 0)
            }
          }
          .padding(16)
          .frame(width: 300, height: 88, alignment: .leading)
          .background(CS.bgSurface, in: RoundedRectangle(cornerRadius: CS.radiusCard))
          .overlay(RoundedRectangle(cornerRadius: CS.radiusCard).strokeBorder(CS.border))
          BigActionButton(title: m.cleaning ? "Limpando" : m.scanning ? "Analisando" : "Limpar selecionados",
                          value: m.cleaning || m.scanning ? nil : fmtBytes(m.selectedTotal), height: 88) { confirmClean = true }
            .disabled(m.selected.isEmpty || m.cleaning || m.scanning)
        }
        .padding(.horizontal, CS.gutter).padding(.vertical, 12)
        .background(CS.bgPageSolid.opacity(CS.glass ? 0.85 : 1))
      }
    }
    .alert("Limpar \(fmtBytes(m.selectedTotal))?", isPresented: $confirmClean) {
      Button("Cancelar", role: .cancel) {}
      Button("Limpar") { m.clean() }
    } message: {
      Text(cleanSummary)
    }
    .alert("Esvaziar a Lixeira?", isPresented: $confirmTrash) {
      Button("Cancelar", role: .cancel) {}
      Button("Esvaziar", role: .destructive) { m.emptyTrash() }
    } message: {
      Text("\(fmtBytes(m.trashSize)) serão apagados de vez. Não dá para desfazer.")
    }
  }
}

// Topo da limpeza no tema padrão: total encontrado enorme à esquerda, o selecionado à direita e as ações.
struct CleanHero: View {
  @EnvironmentObject var m: Monitor
  let confirmAll: () -> Void

  var found: Double { m.targets.reduce(0) { $0 + $1.size } }
  var groups: Int { Set(m.targets.filter { m.selected.contains($0.id) }.map(\.group)).count }

  var body: some View {
    Card(padding: 0) {
      HStack(alignment: .top, spacing: 0) {
        VStack(alignment: .leading, spacing: 10) {
          Overline(text: m.cleaning ? "Canal 03  ·  Limpando" : m.scanning ? "Canal 03  ·  Analisando" : "Canal 03  ·  Limpeza")
          // Na limpeza o número em LED conta o que falta liberar.
          BigNumber(text: fmtBytes(m.cleaning ? m.cleanRemaining : found))
          Text("Marque o que pode sair. Caches voltam sozinhos e arquivos de Downloads vão para a Lixeira.")
            .font(CS.bodySM).foregroundStyle(CS.textSecondary).fixedSize(horizontal: false, vertical: true)
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        Rectangle().fill(CS.border).frame(width: 1)
        VStack(alignment: .leading, spacing: 8) {
          Overline(text: "Selecionados")
          Text(fmtBytes(m.selectedTotal)).font(CS.inter(30, .bold)).foregroundStyle(CS.textPrimary).monospacedDigit()
          Text("\(m.selected.count) de \(m.targets.count) itens em \(groups) \(groups == 1 ? "categoria" : "categorias")")
            .font(CS.bodySM).foregroundStyle(CS.textSecondary)
        }
        .padding(22).padding(.top, 22)
        .frame(width: 260, alignment: .leading)
        VStack(alignment: .trailing, spacing: 8) {
          Button { m.scan() } label: { Label("Analisar de novo", systemImage: "arrow.clockwise") }
            .buttonStyle(.ds(.secondary, .small)).disabled(m.scanning || m.cleaning)
          Button(m.selected.count == m.targets.count ? "Desmarcar tudo" : "Marcar tudo", action: confirmAll)
            .buttonStyle(.ds(.secondary, .small))
        }
        .padding(22)
      }
    }
  }
}

// Hero da limpeza: antes da primeira análise.
struct ScanHero: View {
  @EnvironmentObject var m: Monitor
  @State private var pulse = false

  var body: some View {
    VStack(alignment: .leading, spacing: 20) {
      Overline(text: "Canal 03  ·  Limpeza  ·  Análise")
      Text("Limpeza inteligente").font(CS.headingXL).foregroundStyle(CS.textPrimary)
      Text("Procura caches, instaladores esquecidos e arquivos duplicados.\nNada é apagado sem você confirmar.")
        .font(CS.bodyLG).foregroundStyle(CS.textSecondary)
      Card(padding: CS.chartPad + 4) {
        VStack(alignment: .leading, spacing: 18) {
          Overline(text: m.scanning ? "Analisando" : "Selecionado para limpar")
          BigNumber(text: "0,00 GB", dim: true)
          // Brilha enquanto monta a lista; depois cada item ganha a sua barra.
          SegmentedBar(value: 0, working: m.scanning).frame(height: 14)
          BigActionButton(title: m.scanning ? "Analisando" : "Analisar", symbol: "sparkles") { m.scan() }
            .disabled(m.scanning)
        }
      }
      .frame(maxWidth: 560)
      if m.scanning {
        Text("A primeira análise pode pedir acesso à pasta Downloads.").font(CS.caption).foregroundStyle(CS.textTertiary)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

}

struct CleanGroup: View {
  @EnvironmentObject var m: Monitor
  let title: String
  let items: [CleanTarget]
  var top: Double { items.map(\.size).max() ?? 0 }

  var body: some View {
    Card(padding: 0) {
      VStack(alignment: .leading, spacing: 0) {
        CardHeader(title: title, subtitle: "\(items.count) \(items.count == 1 ? "item" : "itens")") {
          Text(fmtBytes(items.reduce(0) { $0 + $1.size })).font(CS.dot(20)).foregroundStyle(CS.textPrimary)
        }
        .padding(CS.chartPad)
        Rectangle().fill(CS.border).frame(height: 1)
        ForEach(items) { t in
          TableRowView { _ in
            Toggle(isOn: Binding(get: { m.selected.contains(t.id) },
                                 set: { if $0 { m.selected.insert(t.id) } else { m.selected.remove(t.id) } })) {
              HStack {
                VStack(alignment: .leading, spacing: 2) {
                  HStack(spacing: 6) {
                    Text(t.name).font(CS.inter(14, .medium)).foregroundStyle(CS.textPrimary)
                    Badge(text: t.isTrash ? "Vai p/ Lixeira" : t.isCommand ? "Comando oficial" : "Apaga", tone: .primary)
                    if let c = t.count { Badge(text: "\(c) \(c == 1 ? "item" : "itens")", tone: .neutral) }
                  }
                  Text(t.desc).font(CS.caption).foregroundStyle(CS.textTertiary).lineLimit(1)
                }
                Spacer()
                if (m.scanning || m.cleaning), let p = m.itemProgress[t.id] {
                  // Análise ou limpeza: a barra do item carrega de 0 a 100% na vez dele.
                  ItemProgressBar(done: p >= 1, active: m.activeItem == t.id, since: m.activeSince)
                    .frame(width: 240, height: 18)
                  DotValue(text: m.scanning && p < 1 ? "—" : fmtBytes(t.size), size: 24).frame(minWidth: 110, alignment: .trailing)
                } else {
                  SegmentedBar(value: top > 0 ? t.size / top : 0, color: m.selected.contains(t.id) ? CS.accent : CS.textTertiary)
                    .frame(width: 240, height: 18)
                  DotValue(text: fmtBytes(t.size), size: 24).frame(minWidth: 110, alignment: .trailing)
                }
              }
              .padding(.vertical, 10)
            }
            .toggleStyle(DSCheckbox())
          }
        }
      }
    }
  }
}

/// Barra de um item durante a análise ou a limpeza: vazia na fila, carregando na vez dele e cheia quando termina.
/// Enquanto carrega, avança com o tempo até perto do fim e completa quando o item termina de verdade.
struct ItemProgressBar: View {
  let done: Bool
  let active: Bool
  let since: Date

  var body: some View {
    if active && !done {
      TimelineView(.animation) { tl in
        let v = tl.date.timeIntervalSince(since) / Monitor.minItemTime
        // 0→85% na duração mínima; depois segue devagar até 97% se o item demorar.
        let fill = v < 1 ? 0.85 * v : 0.85 + 0.12 * (1 - exp(-(v - 1) / 4))
        SegmentedBar(value: fill, working: true)
      }
    } else {
      SegmentedBar(value: done ? 1 : 0)
    }
  }
}

// ---------- inicialização ----------

struct OptimizeView: View {
  @EnvironmentObject var m: Monitor
  @State private var login = LoginItem.enabled
  @State private var scope = "Todos"
  @AppStorage(CS.glassKey) private var glass = false
  @AppStorage(CS.liquidKey) private var liquid = false
  @AppStorage(LiquidPrefs.veil) private var lqVeil = 0.45
  @AppStorage(LiquidPrefs.blur) private var lqBlur = 0.8
  @AppStorage(LiquidPrefs.clearGlass) private var lqClear = false
  @AppStorage(LiquidPrefs.tint) private var lqTint = 0.0
  @AppStorage(LiquidPrefs.rim) private var lqRim = 0.5
  @AppStorage("inicializacao.tema.aberto") private var themeOpen = false
  @State private var island = NotchIsland.enabled
  @AppStorage(Alerts.enabledKey) private var alerts = true
  @AppStorage(HardwareInfo.nicknameKey) private var nickname = ""
  @State private var alertStatus = ""

  var shown: [LaunchItem] { scope == "Todos" ? m.launchItems : m.launchItems.filter { $0.scope == scope } }

  var body: some View {
    Page {
      PageHeader(breadcrumbs: ["Log Pose", "Otimizar", "Inicialização"], title: "Inicialização e manutenção",
                 description: "Agentes que abrem junto com o Mac e pequenas tarefas de manutenção.",
                 meta: [PageMeta(icon: "bolt", label: "Agentes", value: "\(m.launchItems.count)"),
                        PageMeta(icon: "play.circle", label: "Carregados", value: "\(m.launchItems.filter(\.running).count)")])
      Card(padding: 0) {
        VStack(alignment: .leading, spacing: 0) {
          UtilityHeader(title: "Tema", subtitle: "Também disponível em Visualizar › Tema.",
                        expanded: $themeOpen) {
            Image(systemName: "paintpalette").font(.system(size: 15, weight: .medium))
          } trailing: {
            SegmentedControl(selection: Binding(get: { _ = (glass, liquid); return AppTheme.current }, set: { $0.apply() }),
                             items: AppTheme.allCases.map { ($0, $0.title) })
          }
          if themeOpen {
            Rectangle().fill(CS.border).frame(height: 1)
            MaintRow(icon: "paintpalette", title: "Cor principal", text: "Destaques, números, barras e gráficos. Escolha em Ajustes (⌘,).") {
              SettingsLink { Text("Escolher cor…") }.buttonStyle(.ds(.secondary, .small))
            }
            if liquid {
          MaintRow(icon: "circle.lefthalf.filled", title: "Opacidade do fundo", text: "Véu sobre a área de trabalho. Mais alto, mais fácil de ler; mais baixo, mais transparente.") {
            ValueSlider(value: $lqVeil, range: 0...0.9, step: 0.05, label: pct(lqVeil))
          }
          MaintRow(icon: "drop", title: "Desfoque do fundo", text: "Quanto a área de trabalho fica borrada atrás da janela. Zero mostra a imagem nítida.") {
            ValueSlider(value: $lqBlur, range: 0...1, step: 0.05, label: pct(lqBlur))
          }
          MaintRow(icon: "square.on.square", title: "Vidro dos cartões", text: "Fosco segura a leitura; transparente deixa ver mais o que está atrás.") {
            SegmentedControl(selection: $lqClear, items: [(false, "Fosco"), (true, "Transparente")])
          }
          MaintRow(icon: "paintbrush", title: "Tom do vidro", text: "Tinge os cartões com a cor principal.") {
            ValueSlider(value: $lqTint, range: 0...0.5, step: 0.05, label: pct(lqTint))
          }
          MaintRow(icon: "light.max", title: "Brilho da borda", text: "Reflexo de luz na quina de cima dos cartões.") {
            ValueSlider(value: $lqRim, range: 0...1, step: 0.05, label: pct(lqRim))
          }
          MaintRow(icon: "arrow.counterclockwise", title: "Ajustes do Liquid Glass", text: "Volta opacidade, desfoque, vidro, tom e brilho ao padrão.") {
            Button("Restaurar padrão") { LiquidPrefs.reset() }.buttonStyle(.ds(.secondary, .small))
          }
            } else {
              Text("Os ajustes de opacidade, desfoque, vidro, tom e brilho são do Liquid Glass. Escolha esse tema para ver.")
                .font(CS.bodySM).foregroundStyle(CS.textSecondary).padding(CS.chartPad)
            }
          }
        }
      }
      Card(padding: 0) {
        VStack(alignment: .leading, spacing: 0) {
          CardHeader(title: "Manutenção rápida", subtitle: "Ajustes que resolvem travamentos comuns").padding(CS.chartPad)
          Rectangle().fill(CS.border).frame(height: 1)
          MaintRow(icon: "power", title: "Log Pose ao iniciar", text: "Abre só na barra de menus quando o Mac liga.") {
            Toggle("", isOn: $login).toggleStyle(.switch).labelsHidden().tint(CS.accent)
              .onChange(of: login) { _, on in LoginItem.set(on) }
          }
          MaintRow(icon: "character.cursor.ibeam", title: "Apelido do computador", text: "Nome mostrado no Log Pose e na barra de menus. Vazio, usa o nome do macOS (\(HardwareInfo.systemName)), que não é alterado.") {
            TextField(HardwareInfo.systemName, text: $nickname).textFieldStyle(.roundedBorder).frame(width: 200)
          }
          MaintRow(icon: "capsule.portrait", title: "Mostrar ilha dinâmica", text: "Pílula discreta no recorte da tela com a CPU. Passe o mouse para ver os números; clique para abrir o painel. Liga e desliga na hora.") {
            Toggle("", isOn: $island).toggleStyle(.switch).labelsHidden().tint(CS.accent)
              .onChange(of: island) { _, on in NotchIsland.shared.setEnabled(on) }
          }
          MaintRow(icon: "bell.badge", title: "Alertas do macOS",
                   text: "Avisa na Central de Notificações: CPU acima de 85% por 1 min, pressão de memória acima de 70%, menos de 20 GB livres e bateria em 15%. No máximo um aviso igual a cada 30 min (disco a cada 6 h)." + alertStatus) {
            HStack(spacing: 10) {
              if !alertStatus.isEmpty {
                // Negado uma vez, o macOS não pergunta de novo: só a chave nos Ajustes do Sistema libera.
                Button("Abrir Ajustes") {
                  NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(Bundle.main.bundleIdentifier ?? "")")!)
                }
                .buttonStyle(.ds(.primary, .small))
              } else {
              Button("Enviar teste") {
                Alerts.shared.requestPermission { _ in
                  Alerts.shared.post(id: "teste", title: "Log Pose", body: "Os alertas estão funcionando.", section: .overview)
                  refreshAlertStatus()
                }
              }
              .buttonStyle(.ds(.secondary, .small)).disabled(!alerts)
              }
              Toggle("", isOn: $alerts).toggleStyle(.switch).labelsHidden().tint(CS.accent)
                .onChange(of: alerts) { _, on in if on { Alerts.shared.requestPermission { _ in refreshAlertStatus() } } }
            }
          }
          MaintRow(icon: "eye", title: "Cache do Quick Look", text: "Corrige miniaturas e pré-visualizações erradas no Finder.") {
            Button("Executar") { m.perform(Maintenance.quickLook) }.buttonStyle(.ds(.secondary, .small))
          }
          MaintRow(icon: "dock.rectangle", title: "Recarregar a Dock", text: "Resolve a Dock travada ou com ícones duplicados.") {
            Button("Executar") { m.perform(Maintenance.reloadDock) }.buttonStyle(.ds(.secondary, .small))
          }
        }
      }
      Card(padding: 0) {
        VStack(alignment: .leading, spacing: 0) {
          CardHeader(title: "Agentes de inicialização", subtitle: "\(shown.count) itens") {
            SegmentedControl(selection: $scope, items: [("Todos", "Todos"), ("Usuário", "Usuário"),
                                                        ("Todos os usuários", "Todos os usuários"), ("Sistema", "Sistema")])
          }
          .padding(CS.chartPad)
          TableHeaderRow {
            Text("Identificador").frame(maxWidth: .infinity, alignment: .leading)
            Text("Escopo").frame(width: 150, alignment: .leading)
            Text("Estado").frame(width: 110, alignment: .leading)
            Text("").frame(width: 28)
          }
          ForEach(shown) { it in
            TableRowView { _ in
              Text(it.label).font(CS.mono(13)).foregroundStyle(CS.textPrimary).lineLimit(1).truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
              Text(it.scope).font(CS.bodySM).foregroundStyle(CS.textSecondary).frame(width: 150, alignment: .leading)
              Badge(text: it.running ? "Carregado" : "Parado", tone: it.running ? .success : .neutral, dot: true)
                .frame(width: 110, alignment: .leading)
              IconButton(symbol: "magnifyingglass", help: "Mostrar no Finder") { Maintenance.reveal(it.file) }
            }
          }
          HStack(spacing: 8) {
            Image(systemName: "info.circle").foregroundStyle(CS.textBrand)
            Text("Para desativar um item, use Ajustes do Sistema › Geral › Itens de Início, ou desinstale o app que o criou.")
          }
          .font(CS.bodySM).foregroundStyle(CS.textSecondary)
          .padding(CS.chartPad)
        }
      }
    }
    .onAppear { m.loadLaunchItems(); login = LoginItem.enabled; refreshAlertStatus() }
    // Volta dos Ajustes do Sistema já com o estado novo.
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refreshAlertStatus() }
  }
}

extension OptimizeView {
  // Mostra quando o macOS bloqueou as notificações do app (aí só os Ajustes do Sistema liberam).
  func refreshAlertStatus() {
    Alerts.shared.status { s in
      alertStatus = s == .denied ? " Notificações bloqueadas: libere em Ajustes do Sistema › Notificações › Log Pose." : ""
    }
  }
}

struct MaintRow<Trailing: View>: View {
  let icon: String
  let title: String
  let text: String
  @ViewBuilder var trailing: Trailing

  var body: some View {
    TableRowView { _ in
      Image(systemName: icon).font(.system(size: 13, weight: .medium)).foregroundStyle(CS.textBrand)
        .frame(width: 32, height: 32).background(CS.accentSoft, in: RoundedRectangle(cornerRadius: CS.radiusSmall))
        .overlay(RoundedRectangle(cornerRadius: CS.radiusSmall).strokeBorder(CS.accent.opacity(0.25)))
      VStack(alignment: .leading, spacing: 2) {
        Text(title).font(CS.inter(14, .semibold)).foregroundStyle(CS.textPrimary)
        Text(text).font(CS.bodySM).foregroundStyle(CS.textSecondary)
      }
      .padding(.vertical, 12)
      Spacer()
      trailing
    }
  }
}

// Só para a tag da linha: o que vai para a Lixeira em vez de ser apagado.
extension CleanTarget {
  var isTrash: Bool { if case .trash = kind { return true } else { return false } }
  var isCommand: Bool { if case .command = kind { return true } else { return false } }
}

extension CleanupView {
  // Texto da confirmação: quanto vai para a Lixeira, quanto some de vez e o que roda por comando da própria ferramenta.
  var cleanSummary: String {
    let chosen = m.targets.filter { m.selected.contains($0.id) }
    let trash = chosen.filter(\.isTrash), cmd = chosen.filter(\.isCommand)
    let gone = chosen.count - trash.count - cmd.count
    var parts: [String] = []
    if !trash.isEmpty { parts.append("\(trash.count) para a Lixeira (\(fmtBytes(trash.reduce(0) { $0 + $1.size })))") }
    if gone > 0 { parts.append("\(gone) apagados de vez (caches e logs que se recriam)") }
    if !cmd.isEmpty { parts.append("\(cmd.count) pelo comando da ferramenta: " + cmd.map(\.name).joined(separator: ", ")) }
    return "\(chosen.count) itens. " + parts.joined(separator: "; ") + "."
  }
}
