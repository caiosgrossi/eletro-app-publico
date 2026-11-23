import UIKit

enum APIError: LocalizedError {
    case invalidURL
    case encoding
    case http(Int, String?)

    var errorDescription: String? {
        switch self {
        case .invalidURL: "URL do servidor inválida. Confira nos ajustes."
        case .encoding: "Não foi possível preparar a imagem."
        case .http(413, _): "A imagem é grande demais."
        case .http(415, _): "Formato de imagem não suportado."
        case let .http(code, detail): "Erro do servidor (\(code))" + (detail.map { ": \($0)" } ?? "")
        }
    }
}

struct APIClient {
    static let defaultURL = "http://localhost:8000"

    let baseURL: URL

    func health() async throws -> Health {
        let (data, response) = try await URLSession.shared.data(from: baseURL.appending(path: "health"))
        try check(response, data)
        return try JSONDecoder().decode(Health.self, from: data)
    }

    func analyze(jpeg: Data) async throws -> AnalysisResult {
        // a digitalização leva ~5 s na GPU; a folga cobre upload lento e fila no servidor
        var request = URLRequest(url: baseURL.appending(path: "v1/analyze"), timeoutInterval: 90)
        request.httpMethod = "POST"
        let boundary = "Boundary-\(UUID().uuidString)"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        body.append(Data("--\(boundary)\r\n".utf8))
        body.append(Data("Content-Disposition: form-data; name=\"image\"; filename=\"ecg.jpg\"\r\n".utf8))
        body.append(Data("Content-Type: image/jpeg\r\n\r\n".utf8))
        body.append(jpeg)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))

        let (data, response) = try await URLSession.shared.upload(for: request, from: body)
        try check(response, data)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(AnalysisResult.self, from: data)
    }

    private func check(_ response: URLResponse, _ data: Data) throws {
        struct ErrorBody: Decodable { let detail: String }
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        guard http.statusCode == 200 else {
            throw APIError.http(http.statusCode, (try? JSONDecoder().decode(ErrorBody.self, from: data))?.detail)
        }
    }
}

enum ImagePrep {
    static let maxSide: CGFloat = 4032

    /// JPEG com os pixels já na orientação certa: o servidor (torchvision) ignora a orientação do EXIF.
    /// Fotos de 48 MP são reduzidas para caber no limite de 15 MB do servidor.
    static func jpeg(from image: UIImage) -> Data? {
        let pixels = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        let factor = min(1, maxSide / max(pixels.width, pixels.height))
        let size = CGSize(width: (pixels.width * factor).rounded(), height: (pixels.height * factor).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let upright = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return upright.jpegData(compressionQuality: 0.9)
    }
}
