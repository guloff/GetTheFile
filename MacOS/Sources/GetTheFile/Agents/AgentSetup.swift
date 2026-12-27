import Foundation

/// Готовые строки для подключения агентов к этому экземпляру приложения.
enum AgentSetup {
    private static let serverName = "getthefile"

    private static var executable: String {
        Bundle.main.executablePath ?? "/Applications/GetTheFile.app/Contents/MacOS/GetTheFile"
    }

    static var claudeCodeCommand: String {
        "claude mcp add --scope user \(serverName) -- \(shellCommand)"
    }

    static var codexCommand: String {
        "codex mcp add \(serverName) -- \(shellCommand)"
    }

    /// Общий для большинства клиентов формат `mcpServers` (Claude Desktop, Cursor, Windsurf и другие).
    static var jsonConfig: String {
        """
        {
          "mcpServers": {
            "\(serverName)": {
              "command": "\(executable.replacingOccurrences(of: #"\"#, with: #"\\"#).replacingOccurrences(of: "\"", with: "\\\""))",
              "args": ["\(MCPServer.launchArgument)"]
            }
          }
        }
        """
    }

    private static var shellCommand: String {
        "'" + executable.replacingOccurrences(of: "'", with: #"'\''"#) + "' " + MCPServer.launchArgument
    }
}
