import SwiftUI

extension Exemplo: Identifiable {
    var id: String { asset }
}

struct RotuloView: View {
    let codigo: String
    let prob: Double?
    @AppStorage("rotulosEmPortugues") private var emPortugues = true
    @State private var ampliado: Exemplo?

    var body: some View {
        if let rotulo = Catalogo.porCodigo[codigo] {
            conteudo(rotulo)
        } else {
            ContentUnavailableView("Rótulo desconhecido", systemImage: "questionmark.circle", description: Text(codigo))
        }
    }

    private func conteudo(_ rotulo: Rotulo) -> some View {
        List {
            Section {
                HStack(spacing: 16) {
                    Anel(prob: prob, diametro: 76, espessura: 9)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(rotulo.nome(emPortugues: emPortugues))
                            .font(.title3.weight(.semibold))
                        Text(rotulo.nome(emPortugues: !emPortugues))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text(rotulo.id)
                            .font(.caption.monospaced())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(.quaternary, in: Capsule())
                    }
                }
                .padding(.vertical, 4)
            } footer: {
                Text("Probabilidade estimada pelo modelo neste ECG, sem calibração clínica. Não é um diagnóstico.")
            }
            Section("O que é") {
                Text(rotulo.resumo)
                LabeledContent("Tipo", value: rotulo.classe.map { "\(rotulo.tipo.titulo) · \($0.titulo)" }
                    ?? rotulo.tipo.titulo)
            }
            if let exemplo = rotulo.exemplo {
                Section {
                    Button { ampliado = exemplo } label: {
                        Image(exemplo.asset)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .overlay(alignment: .bottomTrailing) {
                                Image(systemName: "arrow.up.left.and.arrow.down.right")
                                    .font(.footnote.weight(.semibold))
                                    .padding(8)
                                    .background(.ultraThinMaterial, in: Circle())
                                    .padding(6)
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Ampliar exemplo")
                    Link(destination: exemplo.pagina) {
                        Label("Imagem: LITFL, CC BY-NC-SA 4.0", systemImage: "arrow.up.right.square")
                    }
                    .font(.footnote)
                } header: {
                    Text("Exemplo de referência")
                } footer: {
                    Text(exemplo.aproximado
                        ? "Exemplo de livro-texto de um padrão relacionado. Não é o seu ECG."
                        : "Exemplo de livro-texto. Não é o seu ECG.")
                }
            } else {
                Section("Exemplo de referência") {
                    Text("Ainda não temos um exemplo de livro-texto para este rótulo.")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle(rotulo.nomeCurto(emPortugues: emPortugues))
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $ampliado) { exemplo in
            ImagemAmpliada(asset: exemplo.asset, titulo: rotulo.nome(emPortugues: emPortugues))
        }
    }
}

/// Exemplo em tela cheia: pinça para ampliar, toque duplo alterna entre 1× e 2,5×.
struct ImagemAmpliada: View {
    let asset: String
    let titulo: String
    @Environment(\.dismiss) private var dismiss
    @State private var escala: CGFloat = 1
    @State private var escalaBase: CGFloat = 1

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                ScrollView([.horizontal, .vertical]) {
                    Image(asset)
                        .resizable()
                        .scaledToFit()
                        .frame(width: geo.size.width * escala)
                        .frame(minHeight: geo.size.height)
                }
                .gesture(
                    MagnifyGesture()
                        .onChanged { escala = min(max(escalaBase * $0.magnification, 1), 5) }
                        .onEnded { _ in escalaBase = escala }
                )
                .onTapGesture(count: 2) {
                    withAnimation {
                        escala = escala > 1 ? 1 : 2.5
                        escalaBase = escala
                    }
                }
            }
            .navigationTitle(titulo)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } }
            }
        }
    }
}
