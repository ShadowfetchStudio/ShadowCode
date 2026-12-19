import Foundation
import Testing
@testable import ShadowCodeKit

extension StoreTests {
    @Test func cursorFailureReleasesTheSnapshotAndReusesTheStatement() throws {
        let path = temporaryDirectory().appendingPathComponent("cursor.sqlite").path
        let writer = try SQLiteConnection(path: path)
        try writer.execute("CREATE TABLE delivery(id INTEGER PRIMARY KEY, body TEXT)")
        try writer.execute("INSERT INTO delivery VALUES(1, 'first'), (2, 'second')")
        let reader = try SQLiteConnection(path: path, readOnly: true)
        let sql = "SELECT body FROM delivery WHERE id > ? ORDER BY id"
        #expect(throws: CancellationError.self) {
            try reader.transaction(readOnly: true) {
                try reader.forEachRow(sql, [0]) { _ in throw CancellationError() }
            }
        }
        #expect(!reader.hasOpenTransaction)
        try writer.execute("INSERT INTO delivery VALUES(3, 'third')")
        #expect(writer.checkpoint())
        var rows: [String] = []
        try reader.forEachRow(sql, [1]) { rows.append($0.string("body") ?? "") }
        #expect(rows == ["second", "third"])
    }

    @Test func cachedStatementsReleaseInputsOnSuccessAndError() throws {
        let db = try SQLiteConnection(path: ":memory:")
        try db.execute("CREATE TABLE example (id INTEGER PRIMARY KEY, payload BLOB NOT NULL)")
        let insert = "INSERT INTO example VALUES (?, ?)"
        try db.run(insert, [1, Data()])
        let initial = try #require(db.statementBytes)
        let body = Data(repeating: 1, count: 4 * 1024 * 1024)
        #expect(try db.query("SELECT length(?) AS bytes", [body]).first?.int("bytes") == body.count)
        #expect(throws: ShadowError.self) { try db.run(insert, [1, body]) }
        #expect(try #require(db.statementBytes) - initial < 256 * 1024)
        #expect(try db.run(insert, [2, Data([2])]) == 1)
    }

    @Test func missingOrExtraParametersCannotMakePartialWrites() throws {
        let db = try SQLiteConnection(path: ":memory:")
        try db.execute("CREATE TABLE example (name TEXT, detail TEXT)")
        let insert = "INSERT INTO example VALUES (?, ?)"
        #expect(throws: ShadowError.self) { try db.run(insert, ["one"]) }
        #expect(throws: ShadowError.self) { try db.run(insert, ["two", "b", "extra"]) }
        #expect(try db.query("SELECT * FROM example").isEmpty)
        try db.run(insert, ["three", "c"])
        #expect(try db.query("SELECT * FROM example").first?.string("detail") == "c")
    }

    @Test func cachedColumnNamesFollowAutomaticRecompilation() throws {
        let db = try SQLiteConnection(path: ":memory:")
        let query = "SELECT * FROM example"
        try db.execute("CREATE TABLE example (name TEXT)")
        try db.run("INSERT INTO example VALUES (?)", ["retained"])
        #expect(try db.query(query).first?.string("name") == "retained")
        try db.execute("ALTER TABLE example RENAME COLUMN name TO title")
        let row = try #require(try db.query(query).first)
        #expect(row.string("name") == nil)
        #expect(row.string("title") == "retained")
        try db.execute("ALTER TABLE example ADD COLUMN count INTEGER DEFAULT 42")
        #expect(try db.query(query).first?.int("count") == 42)
    }

    @Test func rowsKeepValuesAndNamesAcrossStatementReuse() throws {
        let db = try SQLiteConnection(path: ":memory:")
        try db.execute("CREATE TABLE example (name TEXT, payload BLOB)")
        let first = "Snow 🦉\u{0}fall"
        let second = Data([0, 1, 255])
        try db.run("INSERT INTO example VALUES (?, ?), (?, ?)", [first, Data(), "Two", second])
        let query = "SELECT *, 0 AS repeated, 1 AS repeated, NULL AS blank FROM example ORDER BY rowid"
        let original = try db.query(query)
        try #require(original.count == 2)
        #expect(original[0].string("name") == first)
        #expect(original[1].string("name") == "Two")
        #expect(original[0]["payload"] == .blob(Data()))
        #expect(original[1]["payload"] == .blob(second))
        #expect(original[1]["blank"] == .null)
        #expect(original[0]["missing"] == .null)
        #expect(original[0].int("repeated") == 1)

        try db.execute("DELETE FROM example")
        try db.execute("ALTER TABLE example RENAME COLUMN name TO title")
        #expect(try db.query(query).isEmpty)
        try db.execute("ALTER TABLE example ADD COLUMN priority INTEGER DEFAULT 42")
        try db.run("INSERT INTO example(title) VALUES (?)", ["New"])
        let refreshed = try #require(try db.query(query).first)
        #expect(refreshed.string("title") == "New")
        #expect(refreshed["name"] == .null)
        #expect(refreshed.int("priority") == 42)
        #expect(refreshed.int("repeated") == 1)
        #expect(original[0]["title"] == .null)
        #expect(original[0].string("name") == first)
        #expect(original[1]["payload"] == .blob(second))
        #expect(original[1]["priority"] == .null)
    }
}
