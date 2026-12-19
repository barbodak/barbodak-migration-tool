import AppKit

public enum SearchField: String {
    case service, username
}

/// Only the two displayed login labels are eligible for Passwords search.
@MainActor
public final class SearchClipboard {
    private let board: NSPasteboard
    private var writeCount: Int?

    public init(board: NSPasteboard) {
        self.board = board
    }

    public var isCurrent: Bool {
        guard let writeCount else { return false }
        return board.changeCount == writeCount
    }

    @discardableResult
    public func copy(_ field: SearchField, from account: Account) -> Bool {
        let value: String
        switch field {
        case .service: value = account.service
        case .username: value = account.username
        }
        guard !value.isEmpty else { return false }
        let item = NSPasteboardItem()
        guard item.setString(value, forType: .string) else { return false }
        item.setData(Data(), forType: NSPasteboard.PasteboardType("org.nspasteboard.TransientType"))
        board.prepareForNewContents(with: .currentHostOnly)
        guard board.writeObjects([item]) else { return false }
        writeCount = board.changeCount
        return true
    }

    public func clear() {
        if isCurrent { board.clearContents() }
        writeCount = nil
    }
}
