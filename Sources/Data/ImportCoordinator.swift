import UIKit
import UniformTypeIdentifiers

/// 导入音频文件：弹出文件选择器，把选中的文件复制到应用沙盒的音乐目录。
final class ImportCoordinator: NSObject, UIDocumentPickerDelegate {

    var onFinished: (() -> Void)?

    private let destination: URL

    init(destination: URL = LocalFileSource.defaultDirectory) {
        self.destination = destination
        super.init()
    }

    @MainActor
    func present(from viewController: UIViewController) {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.audio], asCopy: true)
        picker.allowsMultipleSelection = true
        picker.delegate = self
        viewController.present(picker, animated: true)
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        let manager = FileManager.default
        try? manager.createDirectory(at: destination, withIntermediateDirectories: true)

        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer {
                if scoped { url.stopAccessingSecurityScopedResource() }
            }
            let target = uniqueURL(for: url.lastPathComponent)
            try? manager.copyItem(at: url, to: target)
        }

        onFinished?()
    }

    private func uniqueURL(for fileName: String) -> URL {
        var candidate = destination.appendingPathComponent(fileName)
        var suffix = 1
        while FileManager.default.fileExists(atPath: candidate.path) {
            let base = (fileName as NSString).deletingPathExtension
            let ext = (fileName as NSString).pathExtension
            let name = ext.isEmpty ? "\(base)-\(suffix)" : "\(base)-\(suffix).\(ext)"
            candidate = destination.appendingPathComponent(name)
            suffix += 1
        }
        return candidate
    }
}
