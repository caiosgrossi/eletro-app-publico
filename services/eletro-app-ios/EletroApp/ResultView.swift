import SwiftUI

struct ResultView: View {
    let image: UIImage
    let result: AnalysisResult
    let onRetry: () -> Void
    @AppStorage("rotulosEmPortugues") private var emPortugues = true
    @State private var aberto: String?

    private let colunas = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)

    var body: some View {
        List {
            Section {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 200)
                    .frame(maxWidth: .infinity)
            }
            if result.isOK {
                ForEach(Aneis.grupos) { grupo in
                    Section(grupo.titulo) {
                        LazyVGrid(columns: colunas, spacing: 16) {
                            ForEach(grupo.codigos, id: \.self) { codigo in
                                if let rotulo = Catalogo.porCodigo[codigo] {
                                    Button { aberto = codigo } label: {
                                        CelulaAnel(rotulo: rotulo, prob: result.prob(codigo), emPortugues: emPortugues)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(.vertical, 8)
                    }
                }
                Section {
                    NavigationLink {
                        TodosRotulosView(result: result)
                    } label: {
                        Label("Todos os \(Catalogo.todos.count) rótulos", systemImage: "list.bullet")
                    }
                } footer: {
                    Text("Cada anel é a probabilidade estimada pelo modelo, sem calibração clínica. Toque num anel "
                        + "para ver o que o rótulo significa e um exemplo de livro-texto.")
                }
            } else {
                Section {
                    Label(Rejection.title(for: result.reason), systemImage: "exclamationmark.triangle.fill")
                        .font(.headline)
                        .foregroundStyle(.orange)
                    Text(Rejection.hint(for: result.reason))
                }
            }
            Section("Qualidade da leitura") {
                LabeledContent("Formato", value: result.layout ?? "—")
                if let cost = result.layoutCost {
                    LabeledContent("Custo do encaixe", value: cost, format: .number.precision(.fractionLength(3)))
                }
                if let detail = result.detail {
                    LabeledContent("Detalhe", value: detail)
                }
            }
            Section {
                Text(result.disclaimer)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Section {
                Button(result.isOK ? "Analisar outro ECG" : "Tirar outra foto", action: onRetry)
            }
        }
        .navigationDestination(item: $aberto) { codigo in
            RotuloView(codigo: codigo, prob: result.prob(codigo))
        }
    }
}

struct TodosRotulosView: View {
    let result: AnalysisResult
    @AppStorage("rotulosEmPortugues") private var emPortugues = true
    @State private var busca = ""
    @State private var ordem = Ordem.probabilidade

    enum Ordem: String, CaseIterable, Identifiable {
        case probabilidade = "Probabilidade"
        case tipo = "Tipo"
        var id: Self { self }
    }

    struct Secao: Identifiable {
        let titulo: String
        let rotulos: [Rotulo]
        var id: String { titulo }
    }

    private var filtrados: [Rotulo] {
        let termo = busca.trimmingCharacters(in: .whitespaces)
        return Catalogo.todos
            .filter {
                termo.isEmpty || $0.pt.localizedCaseInsensitiveContains(termo)
                    || $0.en.localizedCaseInsensitiveContains(termo) || $0.id.localizedCaseInsensitiveContains(termo)
            }
            .sorted { (result.prob($0.id) ?? 0) > (result.prob($1.id) ?? 0) }
    }

    private var secoes: [Secao] {
        let lista = filtrados
        guard ordem == .tipo else { return [Secao(titulo: "", rotulos: lista)] }
        let classes: [ClasseDiagnostica] = [.norm, .mi, .sttc, .cd, .hyp]
        return ([Secao(titulo: TipoRotulo.ritmo.titulo, rotulos: lista.filter { $0.tipo == .ritmo })]
            + classes.map { c in Secao(titulo: c.titulo, rotulos: lista.filter { $0.classe == c }) }
            + [Secao(titulo: TipoRotulo.forma.titulo, rotulos: lista.filter { $0.tipo == .forma })])
            .filter { !$0.rotulos.isEmpty }
    }

    var body: some View {
        List {
            Section {
                Picker("Ordenar por", selection: $ordem) {
                    ForEach(Ordem.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            ForEach(secoes) { secao in
                Section {
                    ForEach(secao.rotulos) { rotulo in
                        NavigationLink {
                            RotuloView(codigo: rotulo.id, prob: result.prob(rotulo.id))
                        } label: {
                            LinhaRotulo(rotulo: rotulo, prob: result.prob(rotulo.id), emPortugues: emPortugues)
                        }
                    }
                } header: {
                    if !secao.titulo.isEmpty { Text(secao.titulo) }
                }
            }
        }
        .searchable(text: $busca, prompt: "Buscar rótulo ou código")
        .navigationTitle("Rótulos")
        .navigationBarTitleDisplayMode(.inline)
    }
}
