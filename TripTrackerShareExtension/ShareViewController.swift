// TripTrackerShareExtension/ShareViewController.swift
// Share Extension ONLY. Do NOT add SwiftData or ModelContainer here — extension sandbox has no CloudKit access (Pitfall 2).
// This is a thin trigger: load the shared URL, write it to the App Group queue, and exit immediately.
// All extraction and processing happens in the main TripTracker app.

import UIKit
import UniformTypeIdentifiers

final class ShareViewController: UIViewController {

    override func viewDidLoad() {
        super.viewDidLoad()
        guard
            let item = extensionContext?.inputItems.first as? NSExtensionItem,
            let provider = item.attachments?.first
        else {
            finish()
            return
        }

        // UTType.url.identifier = "public.url" — NOT the deprecated kUTTypeURL string constant.
        provider.loadItem(forTypeIdentifier: UTType.url.identifier) { [weak self] item, _ in
            if let url = item as? URL {
                self?.enqueue(url)
            }
            self?.finish()
        }
    }

    /// Appends the URL string to the App Group pending import queue.
    /// Uses the same JSON-encoded [String] format that ImportQueueManager reads.
    /// NOTE: Do NOT call defaults?.synchronize() — deprecated and unreliable.
    private func enqueue(_ url: URL) {
        let defaults = UserDefaults(suiteName: "group.lauterstar.TripTracker")
        var current: [String] = []
        if let data = defaults?.data(forKey: "pendingImportURLs"),
           let decoded = try? JSONDecoder().decode([String].self, from: data) {
            current = decoded
        }
        current.append(url.absoluteString)
        if let encoded = try? JSONEncoder().encode(current) {
            defaults?.set(encoded, forKey: "pendingImportURLs")
        }
    }

    /// Completes the extension request and returns control to the host app.
    private func finish() {
        extensionContext?.completeRequest(returningItems: [], completionHandler: nil)
    }
}
