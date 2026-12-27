# GetTheFile

A downloader for Mac: videos from YouTube, VK, Rutube, TikTok and hundreds of other sites, `.m3u8` (HLS) streams and any file from a direct link — multi-threaded and resumable. No ads, no accounts, no data collection.

**Download:** the latest notarized `.dmg` is on the [Releases](https://github.com/guloff/GetTheFile/releases/latest) page. macOS 14 or later, Apple Silicon and Intel.

- Video by link: preview, quality up to 8K, MP4 / WEBM / MP3 / M4A
- Any file from a direct link: up to 16 threads, resumes after a dropped connection, pause or restart
- Batch downloads: paste many links at once, or open a playlist or a link list (`.txt`, `.md`)
- HLS with separate audio and AES-128
- MCP server for AI agents: Claude, Codex, Cursor and others
- Python, ffmpeg and the yt-dlp engine are installed by the app on first launch — no Terminal, no admin password

## Source code

Native macOS app: SwiftUI shell (Swift Package, no third-party packages) plus a Python engine built on yt-dlp.

| Path | What |
|------|------|
| `MacOS/Sources/GetTheFile/` | SwiftUI app: queue, history, settings, environment setup |
| `MacOS/Sources/GetTheFile/Agents/` | MCP server: lets AI agents use the app's download queue |
| `MacOS/Resources/Engine/` | Python engine: `engine.py` (yt-dlp), `hls.py` (`.m3u8`), `direct.py` (multi-threaded resumable file downloads) |
| `MacOS/Tools/` | build, DMG, notarization and release scripts |

Build: `cd MacOS && swift build` (debug) or `Tools/build-app.sh` (signed universal `.app`). Details, self-tests and the release process are in [MacOS/README.md](MacOS/README.md) (in Russian). Notarization credentials are read from the environment or a local `Tools/notary.local` that is not committed (see `Tools/notary.local.example`).

## AI agents (MCP)

The app is also a local [MCP](https://modelcontextprotocol.io) server. Copy the ready-made command or JSON from *Settings → AI agents* («ИИ-агенты»), or add it by hand:

```sh
claude mcp add --scope user getthefile -- /Applications/GetTheFile.app/Contents/MacOS/GetTheFile --mcp
```

```json
{ "mcpServers": { "getthefile": { "command": "/Applications/GetTheFile.app/Contents/MacOS/GetTheFile", "args": ["--mcp"] } } }
```

Agents can inspect links, download videos, playlists, streams and files, follow and manage the queue, and search the history. Everything stays on your Mac: no network port is opened, the app starts in the background when needed, and access can be turned off in Settings.

Website: [rustamguloff.com/en/page/projects/getthefile](https://rustamguloff.com/en/page/projects/getthefile) · [Support](https://rustamguloff.com/en/page/projects/getthefile/support) · [Privacy Policy](https://rustamguloff.com/en/page/projects/getthefile/privacy-policy)

---

**По-русски.** Загрузчик для Mac: видео с сотен сайтов, потоки `.m3u8` и любые файлы по прямой ссылке — в несколько потоков и с докачкой. Нотаризованный `.dmg` — на странице [Releases](https://github.com/guloff/GetTheFile/releases/latest). Страница проекта: [rustamguloff.com/ru/page/projects/getthefile](https://rustamguloff.com/ru/page/projects/getthefile).

## License

[MIT](LICENSE) © 2026 Rustam Gulov

---

Only download content you have the rights to. GetTheFile is not affiliated with YouTube, VK or any other service mentioned; their names are trademarks of their owners. DRM-protected video is not supported.
