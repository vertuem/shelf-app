import CryptoKit
import Foundation

/// The fingerprint that decides whether a copy is new or a repeat of a card
/// already on the shelf.
///
/// SHA-256 over the pasteboard items in order, and within each item over its
/// types sorted by name. Apps list the same types in a different order from one
/// copy to the next (Arc and Conductor do, for links), and that order says
/// nothing about the content. Types in `PasteboardTypes.notContent` are left out:
/// they describe where or how something was copied, not what, and some change on
/// every copy (Chromium's frame token).
///
/// The order of the pasteboard items themselves still counts: several files
/// copied in another order are another copy.
public enum ContentHash {
    /// Stored in `meta.content_hash_version` once every item carries this fingerprint.
    /// Bump when the recipe below changes, so `Store.normalizeContentHashes` runs again.
    public static let version = 2

    public static func of(
        _ representations: [ClipRepresentation],
        promisedTypes: [String] = [],
        skippedTypes: [String] = []
    ) -> Data {
        var hasher = SHA256()
        let byItem = Dictionary(grouping: representations, by: \.itemIndex)
        for itemIndex in byItem.keys.sorted() {
            let types = byItem[itemIndex, default: []]
                .filter { !PasteboardTypes.notContent.contains($0.uti) }
                .sorted { $0.uti < $1.uti }
            for representation in types {
                hasher.update(data: Data("\(itemIndex):\(representation.uti)\u{0}".utf8))
                withUnsafeBytes(of: UInt64(representation.data.count).littleEndian) { hasher.update(bufferPointer: $0) }
                hasher.update(data: representation.data)
            }
        }
        for promised in Set(promisedTypes).subtracting(PasteboardTypes.notContent).sorted() {
            hasher.update(data: Data("promise:\(promised)\u{0}".utf8))
        }
        for skipped in Set(skippedTypes).subtracting(PasteboardTypes.notContent).sorted() {
            hasher.update(data: Data("skipped:\(skipped)\u{0}".utf8))
        }
        return Data(hasher.finalize())
    }
}
