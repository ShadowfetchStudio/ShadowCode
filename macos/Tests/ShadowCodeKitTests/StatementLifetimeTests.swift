import Foundation
import Testing
@testable import ShadowCodeKit

extension StoreTests {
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
}
