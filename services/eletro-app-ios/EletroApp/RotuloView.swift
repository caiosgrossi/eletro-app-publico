import SwiftUI
import UIKit

struct RotuloView: View {
    let codigo: String
    let prob: Double?
    @AppStorage("rotulosEmPortugues") private var emPortugues = true
    @State private var ampliada: Figura?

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
            ForEach([Figura.Secao.comoReconhecer, .exemplos], id: \.self) { secao in
                let figuras = rotulo.figuras.filter { $0.secao == secao }
                if !figuras.isEmpty {
                    Section(secao.rawValue) {
                        ForEach(figuras) { figura in
                            FiguraView(figura: figura) { ampliada = figura }
                        }
                    }
                }
            }
            if rotulo.figuras.isEmpty {
                Section("Exemplos") {
                    Text("Ainda não temos um exemplo de livro-texto para este rótulo.")
                        .foregroundStyle(.secondary)
                }
            } else {
                Section {
                    ForEach(fontes(rotulo), id: \.pagina) { figura in
                        Link(destination: figura.pagina) {
                            Label("LITFL: \(figura.fonte)", systemImage: "arrow.up.right.square")
                        }
                        .font(.footnote)
                    }
                } header: {
                    Text("Fonte")
                } footer: {
                    Text((rotulo.exemplosAproximados ? "Os exemplos mostram padrões relacionados, não exatamente "
                        + "este rótulo. " : "") + "Imagens de livro-texto do LITFL (CC BY-NC-SA 4.0); nenhuma "
                        + "delas é o seu ECG.")
                }
            }
        }
        .navigationTitle(rotulo.nomeCurto(emPortugues: emPortugues))
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $ampliada) { figura in
            ImagemAmpliada(figura: figura)
        }
    }

    /// Uma figura por página de origem, na ordem em que aparecem.
    private func fontes(_ rotulo: Rotulo) -> [Figura] {
        var vistas = Set<URL>()
        return rotulo.figuras.filter { vistas.insert($0.pagina).inserted }
    }
}

/// Figura na largura da linha, sem ampliar mais que 2× (várias imagens do LITFL são pequenas e ficariam borradas).
struct FiguraView: View {
    let figura: Figura
    let ampliar: () -> Void
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let imagem = UIImage(named: figura.asset) {
                Button(action: ampliar) {
                    Image(uiImage: imagem)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: imagem.size.width * imagem.scale / displayScale * 2)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay(alignment: .bottomTrailing) {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.footnote.weight(.semibold))
                                .padding(8)
                                .background(.ultraThinMaterial, in: Circle())
                                .padding(6)
                        }
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Ampliar: \(figura.legenda)")
            }
            Text(figura.legenda)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 6)
    }
}

/// Tela cheia com o zoom do UIScrollView: pinça centrada nos dedos e toque duplo para ampliar onde tocou.
struct ImagemAmpliada: View {
    let figura: Figura
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let imagem = UIImage(named: figura.asset) {
                    ImagemZoomavel(imagem: imagem)
                }
                Text(figura.legenda)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } }
            }
        }
    }
}

struct ImagemZoomavel: UIViewRepresentable {
    let imagem: UIImage

    func makeUIView(context: Context) -> ScrollDeZoom { ScrollDeZoom(imagem: imagem) }
    func updateUIView(_ view: ScrollDeZoom, context: Context) {}
}

final class ScrollDeZoom: UIScrollView, UIScrollViewDelegate {
    private let imagemView: UIImageView
    private var tamanhoAnterior = CGSize.zero

    init(imagem: UIImage) {
        imagemView = UIImageView(image: imagem)
        super.init(frame: .zero)
        delegate = self
        minimumZoomScale = 1
        maximumZoomScale = 6
        showsHorizontalScrollIndicator = false
        showsVerticalScrollIndicator = false
        contentInsetAdjustmentBehavior = .never
        imagemView.contentMode = .scaleAspectFit
        addSubview(imagemView)
        let toque = UITapGestureRecognizer(target: self, action: #selector(toqueDuplo(_:)))
        toque.numberOfTapsRequired = 2
        addGestureRecognizer(toque)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) não é usado") }

    override func layoutSubviews() {
        super.layoutSubviews()
        // reencaixa só quando a área muda; durante o zoom o UIScrollView cuida do tamanho
        if bounds.size != tamanhoAnterior, let imagem = imagemView.image, imagem.size.width > 0, bounds.width > 0 {
            tamanhoAnterior = bounds.size
            zoomScale = 1
            let escala = min(bounds.width / imagem.size.width, bounds.height / imagem.size.height)
            imagemView.frame = CGRect(x: 0, y: 0, width: imagem.size.width * escala, height: imagem.size.height * escala)
            contentSize = imagemView.frame.size
        }
        centralizar()
    }

    private func centralizar() {
        let dx = max((bounds.width - contentSize.width) / 2, 0)
        let dy = max((bounds.height - contentSize.height) / 2, 0)
        contentInset = UIEdgeInsets(top: dy, left: dx, bottom: dy, right: dx)
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { imagemView }

    func scrollViewDidZoom(_ scrollView: UIScrollView) { centralizar() }

    @objc private func toqueDuplo(_ gesto: UITapGestureRecognizer) {
        if zoomScale > minimumZoomScale {
            setZoomScale(minimumZoomScale, animated: true)
        } else {
            let ponto = gesto.location(in: imagemView)
            let largura = bounds.width / 3, altura = bounds.height / 3
            zoom(to: CGRect(x: ponto.x - largura / 2, y: ponto.y - altura / 2, width: largura, height: altura),
                 animated: true)
        }
    }
}
