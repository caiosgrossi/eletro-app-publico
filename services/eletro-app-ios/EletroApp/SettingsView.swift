import SwiftUI

struct SettingsView: View {
    @Binding var serverURL: String
    @Environment(\.dismiss) private var dismiss
    @State private var status: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(APIClient.defaultURL, text: $serverURL)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("Servidor")
                } footer: {
                    Text("No simulador, localhost aponta para o Mac. No iPhone, use o IP do servidor na mesma Wi-Fi "
                        + "ou o endereço HTTPS do Tailscale.")
                }
                Section {
                    Button("Testar conexão") { Task { await check() } }
                    if let status {
                        Text(status).font(.footnote)
                    }
                }
            }
            .navigationTitle("Ajustes")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } }
            }
        }
    }

    @MainActor
    private func check() async {
        status = "Testando…"
        do {
            guard let url = URL(string: serverURL) else { throw APIError.invalidURL }
            let health = try await APIClient(baseURL: url).health()
            status = health.mock ? "Conectado (modo mock: resposta fixa)" : "Conectado"
        } catch {
            status = error.localizedDescription
        }
    }
}
