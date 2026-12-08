import UIKit
import MobileCoreServices

/// Importa canciones desde la app Archivos (iCloud Drive, En mi iPhone, USB, Google Drive…) a la carpeta de MusicVox.
final class MusicImporter: NSObject, UIDocumentPickerDelegate {
    static let shared = MusicImporter()
    private weak var host: UIViewController?

    func present(from vc: UIViewController) {
        host = vc
        let picker = UIDocumentPickerViewController(documentTypes: [kUTTypeAudio as String, "org.xiph.flac", "public.mp3", "public.mpeg-4-audio"], in: .import)
        picker.allowsMultipleSelection = true
        picker.delegate = self
        vc.present(picker, animated: true)
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        let dest = LibraryStore.shared.documentsURL.appendingPathComponent("Importadas", isDirectory: true)
        let fm = FileManager.default
        try? fm.createDirectory(at: dest, withIntermediateDirectories: true)
        var count = 0
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            var target = dest.appendingPathComponent(url.lastPathComponent)
            var n = 2
            while fm.fileExists(atPath: target.path) {
                target = dest.appendingPathComponent("\(url.deletingPathExtension().lastPathComponent) \(n).\(url.pathExtension)")
                n += 1
            }
            if (try? fm.moveItem(at: url, to: target)) != nil || (try? fm.copyItem(at: url, to: target)) != nil { count += 1 }
        }
        LibraryStore.shared.reload()
        host?.toast(count == 1 ? "1 canción importada" : "\(count) canciones importadas")
    }
}
