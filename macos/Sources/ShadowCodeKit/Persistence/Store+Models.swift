extension Store {
    /// A failed write leaves no registration or selection. The receipt records
    /// the exact published item, in the same transaction as both rows.
    func registerModel(_ model: InstalledModel, receipt: String, publish: @Sendable () throws -> Void) throws {
        try db.transaction {
            try save(model)
            if try setting("local_model_id") == nil { try setSetting("local_model_id", model.id) }
            try setSetting(model.fileReceiptKey, receipt)
            try publish()
        }
    }

    /// Check the displayed row on the writer, after the coordinator's last
    /// suspension. Keep the item recoverable through SQLite's COMMIT.
    func removeModel(_ deletion: ModelDeletion, in directory: Int32) throws {
        let model = deletion.model
        var held: HeldModel?
        defer { held?.finish() }
        var selected = false
        do {
            try db.transaction {
                guard try installedModels().contains(model), try setting(model.fileReceiptKey) == deletion.receipt else {
                    throw ModelDeletion.changed
                }
                selected = try setting("local_model_id") == model.id
                try deleteModel(model.id)
                if selected { try setSetting("local_model_id", nil) }
                try setSetting(model.fileReceiptKey, nil)
                try deletion.check(directory)
                if let file = deletion.file, file.link != nil || deletion.source == nil {
                    held = try HeldModel(directory: directory, name: model.fileName, action: .remove(file))
                    try held?.verify()
                }
            }
        } catch {
            try held?.restore()
            throw error
        }
        do {
            try held?.discard()
        } catch {
            // A late filesystem refusal still leaves a usable installation.
            try held?.restore()
            try db.transaction {
                guard try !installedModels().contains(where: { $0.id == model.id }) else { throw ModelDeletion.changed }
                try save(model)
                try setSetting(model.fileReceiptKey, deletion.receipt)
                if selected, try setting("local_model_id") == nil { try setSetting("local_model_id", model.id) }
            }
            throw error
        }
    }
}
