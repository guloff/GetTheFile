import Foundation

/// Аргументы инструмента: их пишет модель, поэтому каждое значение проверяется, а ошибка объясняет, что исправить.
struct AgentArguments {
    private let values: [String: Any]

    init(_ values: [String: Any]) {
        self.values = values
    }

    func string(_ name: String) throws -> String? {
        guard let value = values[name], !(value is NSNull) else { return nil }
        guard let text = value as? String else { throw invalid(name, "must be a string") }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    func integer(_ name: String, in range: ClosedRange<Int>) throws -> Int? {
        guard let value = values[name], !(value is NSNull) else { return nil }
        guard let number = value as? Int, range.contains(number) else {
            throw invalid(name, "must be an integer from \(range.lowerBound) to \(range.upperBound)")
        }
        return number
    }

    func strings(_ name: String) throws -> [String]? {
        guard let value = values[name], !(value is NSNull) else { return nil }
        guard let list = value as? [String], !list.isEmpty else { throw invalid(name, "must be a non-empty array of strings") }
        return list
    }

    func choice<T: RawRepresentable & CaseIterable>(_ name: String, _ type: T.Type) throws -> T? where T.RawValue == String {
        guard let text = try string(name) else { return nil }
        guard let value = T(rawValue: text) else {
            throw invalid(name, "must be one of: " + T.allCases.map(\.rawValue).joined(separator: ", "))
        }
        return value
    }

    func link() throws -> String {
        guard let text = try string("url") else { throw invalid("url", "is required") }
        return try Self.checkedLink(text)
    }

    func links() throws -> [String] {
        guard let list = try strings("urls") else { throw invalid("urls", "is required") }
        guard list.count <= AgentTool.maxLinks else { throw invalid("urls", "takes at most \(AgentTool.maxLinks) links") }
        var seen = Set<String>()
        return try list.map { try Self.checkedLink($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
            .filter { seen.insert($0).inserted }
    }

    func identifiers() throws -> [UUID]? {
        try strings("ids")?.map(Self.identifier)
    }

    func identifier() throws -> UUID {
        guard let text = try string("id") else { throw invalid("id", "is required") }
        return try Self.identifier(text)
    }

    func headers() throws -> HLSHeaders {
        HLSHeaders(referer: try string("referer") ?? "", cookies: try string("cookies") ?? "",
                   baseURL: try string("base_url") ?? "")
    }

    func directory() throws -> String? {
        try string("directory").map { try Self.checkedDirectory($0, home: NSHomeDirectory()) }
    }

    func page() throws -> (offset: Int, limit: Int) {
        (try integer("offset", in: 0...Int.max) ?? 0,
         try integer("limit", in: 1...AgentTool.maxPage) ?? AgentTool.defaultPage)
    }

    // MARK: Проверки

    /// Только http(s): движок умеет читать и локальные .m3u8, но агенту чужие файлы через него не нужны.
    private static func checkedLink(_ text: String) throws -> String {
        guard let url = URL(string: text), let scheme = url.scheme?.lowercased(),
              ["http", "https"].contains(scheme), url.host?.isEmpty == false else {
            throw EngineError.message("Not an http(s) link: \(text)")
        }
        return text
    }

    private static func identifier(_ text: String) throws -> UUID {
        guard let id = UUID(uuidString: text) else {
            throw EngineError.message("Not a download id: \(text). Get ids from list_downloads.")
        }
        return id
    }

    /// Папка для загрузки по просьбе агента. Агента может обмануть текст с веб-страницы, поэтому закрыты места,
    /// где новый файл становится настройкой или автозапуском: ~/Library и скрытые папки.
    static func checkedDirectory(_ text: String, home: String) throws -> String {
        let expanded = (text as NSString).expandingTildeInPath
        guard expanded.hasPrefix("/") else {
            throw EngineError.message("directory must be an absolute or ~ path: \(text)")
        }
        let path = resolvingLinks(expanded)
        let homePath = resolvingLinks(home)
        // Диск macOS обычно не различает регистр: ~/library — та же папка
        let parts = (path.lowercased() as NSString).pathComponents
        let homeParts = (homePath.lowercased() as NSString).pathComponents

        let isInHome = parts.starts(with: homeParts)
        let isOnVolume = parts.count > 2 && parts[1] == "volumes"
        let isLibrary = isInHome && parts.dropFirst(homeParts.count).first == "library"
        let isHidden = parts.contains { $0.hasPrefix(".") }
        guard isInHome || isOnVolume, !isLibrary, !isHidden else {
            throw EngineError.message("Not allowed to save to \(text). Use a regular folder inside the home folder "
                + "or on an external volume (not ~/Library and not hidden folders).")
        }
        return path
    }

    /// Раскрывает символические ссылки в существующей части пути; остаток папок ещё предстоит создать.
    private static func resolvingLinks(_ path: String) -> String {
        var existing = URL(fileURLWithPath: path).standardizedFileURL
        var missing: [String] = []
        while !FileManager.default.fileExists(atPath: existing.path), existing.path != "/" {
            missing.insert(existing.lastPathComponent, at: 0)
            existing.deleteLastPathComponent()
        }
        return missing.reduce(existing.resolvingSymlinksInPath()) { $0.appendingPathComponent($1) }.path
    }

    private func invalid(_ name: String, _ problem: String) -> EngineError {
        .message("Argument `\(name)` \(problem).")
    }
}
