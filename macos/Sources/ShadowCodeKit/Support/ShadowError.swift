import Foundation

/// Errors that reach the user carry a plain reason and, where one exists, a next step.
public enum ShadowError: Error, Sendable, Equatable, LocalizedError {
    case invalidInput(String)
    case notFound(String)
    case denied(String)
    case unavailable(reason: String, nextStep: String?)
    case processFailed(String)
    case timeout(String)
    case cancelled
    case storage(String)
    /// The selected backup failed validation before any library files moved.
    case rejectedBackup(String)
    /// A partial repair requires a human to check the original files.
    case incompleteRepair(String)
    /// Unreadable database content, as distinct from a permission, capacity or version error.
    case databaseDamaged(String)
    case budgetExceeded(String)
    case conflict(String)

    public var errorDescription: String? {
        switch self {
        case .invalidInput(let text), .notFound(let text), .denied(let text), .processFailed(let text),
             .storage(let text), .rejectedBackup(let text), .incompleteRepair(let text), .databaseDamaged(let text), .budgetExceeded(let text), .conflict(let text):
            return text
        case .timeout(let text): return text
        case .unavailable(let reason, _): return reason
        case .cancelled: return "Stopped."
        }
    }

    /// What the user can do about it, when there is something to do.
    public var nextStep: String? {
        if case .incompleteRepair = self { return LibraryRepair.instructions }
        if case .unavailable(_, let next) = self { return next }
        return nil
    }
}
