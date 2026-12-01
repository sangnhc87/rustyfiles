import AppKit
import PDFKit

/// PDF jobs on the selected files, done with PDFKit. The originals are never changed: every
/// result is a new file beside them, under a name that is still free.
enum PdfTools {
    struct Failure: LocalizedError {
        let errorDescription: String?
        init(_ text: String) { errorDescription = text }
    }

    static let imageTypes: Set<String> = ["png", "jpg", "jpeg", "heic", "tif", "tiff", "gif", "bmp", "webp"]
    static func isPdf(_ u: URL) -> Bool { u.pathExtension.lowercased() == "pdf" }
    static func isImage(_ u: URL) -> Bool { imageTypes.contains(u.pathExtension.lowercased()) }

    static func free(_ dir: URL, _ stem: String, _ ext: String) -> URL {
        let make = { (n: Int) in dir.appendingPathComponent(n == 1 ? stem : "\(stem) \(n)").appendingPathExtension(ext) }
        var n = 1
        while FileManager.default.fileExists(atPath: make(n).path) { n += 1 }
        return make(n)
    }

    private static func open(_ u: URL) throws -> PDFDocument {
        guard let d = PDFDocument(url: u) else { throw Failure("Không đọc được “\(u.lastPathComponent)”.") }
        if d.isLocked { throw Failure("“\(u.lastPathComponent)” có mật khẩu: hãy mở khoá trước.") }
        return d
    }

    private static func write(_ d: PDFDocument, to u: URL) throws {
        guard d.pageCount > 0, d.write(to: u) else { throw Failure("Không ghi được “\(u.lastPathComponent)”.") }
    }

    /// PDFs and pictures, in the order given, into one PDF.
    static func merge(_ urls: [URL], name: String = "Gộp") throws -> URL {
        let out = PDFDocument()
        // the sources stay alive until the result is written: its pages still read from them
        var sources: [PDFDocument] = []
        for u in urls {
            if isImage(u) {
                guard let image = NSImage(contentsOf: u), let page = PDFPage(image: image) else {
                    throw Failure("Không đọc được ảnh “\(u.lastPathComponent)”.")
                }
                out.insert(page, at: out.pageCount)
            } else {
                let d = try open(u)
                sources.append(d)
                for i in 0..<d.pageCount {
                    if let page = d.page(at: i)?.copy() as? PDFPage { out.insert(page, at: out.pageCount) }
                }
            }
        }
        let made = free(urls[0].deletingLastPathComponent(), name, "pdf")
        try withExtendedLifetime(sources) { try write(out, to: made) }
        return made
    }

    /// Every page into its own file, in a new folder.
    static func split(_ u: URL) throws -> URL {
        let d = try open(u)
        let stem = u.deletingPathExtension().lastPathComponent
        var dir = u.deletingLastPathComponent().appendingPathComponent("\(stem) - từng trang")
        var n = 2
        while FileManager.default.fileExists(atPath: dir.path) {
            dir = u.deletingLastPathComponent().appendingPathComponent("\(stem) - từng trang \(n)")
            n += 1
        }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: false)
        let width = max(String(d.pageCount).count, 2)
        for i in 0..<d.pageCount {
            let one = PDFDocument()
            guard let page = d.page(at: i)?.copy() as? PDFPage else { continue }
            one.insert(page, at: 0)
            let number = String(format: "%0*d", width, i + 1)
            try write(one, to: dir.appendingPathComponent("\(stem) - trang \(number).pdf"))
        }
        return dir
    }

    /// A copy with every page turned by `degrees` (90, 180 or 270, clockwise).
    static func rotate(_ u: URL, by degrees: Int) throws -> URL {
        let d = try open(u)
        for i in 0..<d.pageCount {
            if let page = d.page(at: i) { page.rotation = (page.rotation + degrees) % 360 }
        }
        let made = free(u.deletingLastPathComponent(), "\(u.deletingPathExtension().lastPathComponent) - đã xoay", "pdf")
        try write(d, to: made)
        return made
    }
}
