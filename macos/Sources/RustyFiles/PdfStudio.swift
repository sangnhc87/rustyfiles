import AppKit
import WebKit

/// Sang PDF Studio in a window of its own. Its built web files are copied into the app by
/// macos/build.sh when they are on this Mac (they are not part of this repository); they are
/// served from the app itself, so editing works without a network.
@MainActor
final class PdfStudio: NSObject, NSWindowDelegate, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate, WKURLSchemeHandler {
    static let scheme = "sangpdf"
    static var folder: URL? {
        guard let dir = Bundle.main.resourceURL?.appendingPathComponent("pdfstudio"),
            FileManager.default.fileExists(atPath: dir.appendingPathComponent("index.html").path)
        else { return nil }
        return dir
    }

    private static var open: [PdfStudio] = []
    private let root: URL
    private let files: [URL]
    private var window: NSWindow!
    private(set) var web: WKWebView!
    private var handedOver = false
    private var downloads: [ObjectIdentifier: URL] = [:]

    @discardableResult
    static func show(_ files: [URL]) -> PdfStudio? {
        guard let root = folder else { return nil }
        let studio = PdfStudio(root: root, files: files)
        open.append(studio)
        return studio
    }

    private init(root: URL, files: [URL]) {
        self.root = root
        self.files = files
        super.init()
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(self, forURLScheme: Self.scheme)
        web = WKWebView(frame: NSRect(x: 0, y: 0, width: 1280, height: 820), configuration: config)
        web.navigationDelegate = self
        web.uiDelegate = self
        window = NSWindow(contentRect: web.frame, styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.title = files.first.map { "Sang PDF Studio — \($0.lastPathComponent)" } ?? "Sang PDF Studio"
        window.contentView = web
        window.delegate = self
        window.center()
        window.makeKeyAndOrderFront(nil)
        web.load(URLRequest(url: URL(string: "\(Self.scheme)://localhost/index.html")!))
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        let alert = NSAlert()
        alert.messageText = "Đóng Sang PDF Studio?"
        alert.informativeText = "Hãy chắc là bạn đã bấm Lưu: phần chưa lưu sẽ không được ghi ra tệp."
        alert.addButton(withTitle: "Đóng")
        alert.addButton(withTitle: "Ở lại")
        return alert.runModal() == .alertFirstButtonReturn
    }

    func windowWillClose(_ notification: Notification) {
        web.stopLoading()
        Self.open.removeAll { $0 === self }
    }

    // MARK: the app's files, and the ones to open

    private static let types: [String: String] = [
        "html": "text/html; charset=utf-8", "js": "text/javascript", "mjs": "text/javascript", "css": "text/css",
        "json": "application/json", "webmanifest": "application/manifest+json", "wasm": "application/wasm",
        "pdf": "application/pdf", "svg": "image/svg+xml", "png": "image/png", "jpg": "image/jpeg", "jpeg": "image/jpeg",
        "woff": "font/woff", "woff2": "font/woff2", "ttf": "font/ttf", "otf": "font/otf", "txt": "text/plain; charset=utf-8",
    ]

    func webView(_ webView: WKWebView, start task: any WKURLSchemeTask) {
        guard let url = task.request.url else { return task.didFailWithError(URLError(.badURL)) }
        let path = url.path
        let file: URL?
        if path.hasPrefix("/__open/") {
            file = Int(path.dropFirst("/__open/".count)).flatMap { files.indices.contains($0) ? files[$0] : nil }
        } else {
            let wanted = root.appendingPathComponent(path == "/" ? "index.html" : String(path.dropFirst())).standardizedFileURL
            // nothing outside the studio's own folder
            file = wanted.path.hasPrefix(root.standardizedFileURL.path + "/") ? wanted : nil
        }
        let data = file.flatMap { try? Data(contentsOf: $0) }
        let type = file.flatMap { Self.types[$0.pathExtension.lowercased()] } ?? "application/octet-stream"
        let response = HTTPURLResponse(
            url: url, statusCode: data == nil ? 404 : 200, httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": type, "Content-Length": "\(data?.count ?? 0)"])!
        task.didReceive(response)
        task.didReceive(data ?? Data())
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: any WKURLSchemeTask) {}

    /// Once the page is up, the chosen files go into the studio's own file input.
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard !handedOver, !files.isEmpty else { return }
        handedOver = true
        let list = files.enumerated().map { i, u in
            ["index": "\(i)", "name": u.lastPathComponent,
             "type": u.pathExtension.lowercased() == "pdf" ? "application/pdf" : (Self.types[u.pathExtension.lowercased()] ?? "")]
        }
        let script = """
            await new Promise(r => setTimeout(r, 600));
            const input = document.getElementById('fileIn');
            const transfer = new DataTransfer();
            for (const f of list) {
                const answer = await fetch('/__open/' + f.index);
                if (!answer.ok) throw new Error(f.name);
                transfer.items.add(new File([await answer.blob()], f.name, { type: f.type }));
            }
            input.files = transfer.files;
            input.dispatchEvent(new Event('change'));
            """
        web.callAsyncJavaScript(script, arguments: ["list": list], in: nil, in: .page) { result in
            if case .failure(let error) = result { NSAlert(error: error).runModal() }
        }
    }

    // MARK: links, file choosers, downloads

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void) {
        if action.shouldPerformDownload { return decisionHandler(.download) }
        // web links leave for the browser; the studio stays on its page
        if action.targetFrame?.isMainFrame == true, let url = action.request.url, ["http", "https"].contains(url.scheme ?? "") {
            NSWorkspace.shared.open(url)
            return decisionHandler(.cancel)
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = action.request.url, ["http", "https"].contains(url.scheme ?? "") { NSWorkspace.shared.open(url) }
        return nil
    }

    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping @MainActor @Sendable ([URL]?) -> Void) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.directoryURL = files.first?.deletingLastPathComponent()
        panel.beginSheetModal(for: window) { completionHandler($0 == .OK ? panel.urls : nil) }
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) { download.delegate = self }

    // Saved to a scratch file at once (the page frees its data after a few seconds), then
    // moved to the place chosen in the save panel.
    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String, completionHandler: @escaping @MainActor @Sendable (URL?) -> Void) {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("sangpdf-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let place = dir.appendingPathComponent((suggestedFilename as NSString).lastPathComponent)
        downloads[ObjectIdentifier(download)] = place
        completionHandler(place)
    }

    func downloadDidFinish(_ download: WKDownload) {
        guard let temp = downloads.removeValue(forKey: ObjectIdentifier(download)) else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = temp.lastPathComponent
        panel.directoryURL = files.first?.deletingLastPathComponent()
        panel.beginSheetModal(for: window) { answer in
            defer { try? FileManager.default.removeItem(at: temp.deletingLastPathComponent()) }
            guard answer == .OK, let target = panel.url else { return }
            do {
                // the panel has already asked before replacing a file
                if FileManager.default.fileExists(atPath: target.path) {
                    _ = try FileManager.default.replaceItemAt(target, withItemAt: temp)
                } else {
                    try FileManager.default.moveItem(at: temp, to: target)
                }
            } catch { NSAlert(error: error).runModal() }
        }
    }

    func download(_ download: WKDownload, didFailWithError error: any Error, resumeData: Data?) {
        downloads[ObjectIdentifier(download)] = nil
        NSAlert(error: error).runModal()
    }
}
