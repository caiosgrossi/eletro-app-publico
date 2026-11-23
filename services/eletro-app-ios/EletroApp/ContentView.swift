import PhotosUI
import SwiftUI
import VisionKit

enum Phase {
    case idle
    case analyzing(UIImage)
    case done(UIImage, AnalysisResult)
    case failed(String)
}

struct ContentView: View {
    @AppStorage("serverURL") private var serverURL = APIClient.defaultURL
    @State private var phase: Phase = .idle
    @State private var showScanner = false
    @State private var showSettings = false
    @State private var pickerItem: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            Group {
                switch phase {
                case .idle:
                    home
                case let .analyzing(image):
                    AnalyzingView(image: image)
                case let .done(image, result):
                    ResultView(image: image, result: result, onRetry: reset)
                case let .failed(message):
                    ErrorView(message: message, onRetry: reset)
                }
            }
            .navigationTitle("eletro")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: { Image(systemName: "gearshape") }
                }
            }
            .sheet(isPresented: $showSettings) { SettingsView(serverURL: $serverURL) }
            .fullScreenCover(isPresented: $showScanner) {
                DocumentScanner { image in
                    showScanner = false
                    analyze(image)
                } onCancel: {
                    showScanner = false
                }
                .ignoresSafeArea()
            }
            .onChange(of: pickerItem) { _, item in
                guard let item else { return }
                pickerItem = nil
                Task { @MainActor in
                    if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                        analyze(image)
                    } else {
                        phase = .failed("Não foi possível abrir a imagem.")
                    }
                }
            }
        }
    }

    private var home: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "waveform.path.ecg")
                .font(.system(size: 64))
                .foregroundStyle(.red)
            Text("Fotografe um ECG de 12 derivações em papel")
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
            Text("Papel plano e inteiro no quadro, com boa luz e sem sombra forte.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Spacer()
            if VNDocumentCameraViewController.isSupported {
                Button { showScanner = true } label: {
                    Label("Escanear ECG", systemImage: "doc.viewfinder").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            PhotosPicker(selection: $pickerItem, matching: .images) {
                Label("Escolher da galeria", systemImage: "photo").frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            Text(Disclaimer.text)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }

    private func analyze(_ image: UIImage) {
        phase = .analyzing(image)
        Task { @MainActor in
            do {
                guard let url = URL(string: serverURL) else { throw APIError.invalidURL }
                guard let jpeg = ImagePrep.jpeg(from: image) else { throw APIError.encoding }
                phase = .done(image, try await APIClient(baseURL: url).analyze(jpeg: jpeg))
            } catch {
                phase = .failed(error.localizedDescription)
            }
        }
    }

    private func reset() { phase = .idle }
}

struct AnalyzingView: View {
    let image: UIImage

    var body: some View {
        VStack(spacing: 24) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 280)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            ProgressView("Analisando o traçado…")
        }
        .padding()
    }
}

struct ErrorView: View {
    let message: String
    let onRetry: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("Não foi possível analisar", systemImage: "wifi.exclamationmark")
        } description: {
            Text(message + "\n\nConfira a conexão e a URL do servidor nos ajustes.")
        } actions: {
            Button("Tentar de novo", action: onRetry).buttonStyle(.borderedProminent)
        }
    }
}
