import Foundation

struct JSONFileStore<T: Codable> {
    private let fileURL: URL

    private static var decoder: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }

    private static var encoder: JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }

    init(filename: String) {
        fileURL = URL.documentsDirectory.appending(path: filename)
    }

    func exists() -> Bool {
        FileManager.default.fileExists(atPath: fileURL.path())
    }

    func load() throws -> T {
        let data = try Data(contentsOf: fileURL)
        return try Self.decoder.decode(T.self, from: data)
    }

    func save(_ value: T) throws {
        let data = try Self.encoder.encode(value)
        try data.write(to: fileURL, options: .atomic)
    }
}
