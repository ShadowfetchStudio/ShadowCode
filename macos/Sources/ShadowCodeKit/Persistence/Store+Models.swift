extension Store {
    /// Record the model and its initial selection together. A failed write must
    /// leave the import name unused. A failed exclusive link rolls back both rows.
    func registerModel(_ model: InstalledModel, publish: @Sendable () throws -> Void) throws {
        try db.transaction {
            try save(model)
            if try setting("local_model_id") == nil { try setSetting("local_model_id", model.id) }
            try publish()
        }
    }
}
