import Foundation
import SQLite3

/// A closed store's file, read with SQLite, to check what's in it and not what SwiftData says of it.
struct StoreFile {
    struct Failure: Error {
        let message: String
    }

    let url: URL

    /// Each row of a query, by column, as text: a blob as hexadecimal, and a number with all its digits. A NULL is left
    /// out.
    func rows(_ sql: String) throws -> [[String: String]] {
        var database: OpaquePointer?
        defer { sqlite3_close(database) }
        guard sqlite3_open_v2(url.path(percentEncoded: false), &database, SQLITE_OPEN_READONLY, nil) == SQLITE_OK
        else { throw Failure(message: String(cString: sqlite3_errmsg(database))) }
        // A store that has just closed can still be tidying its file.
        sqlite3_busy_timeout(database, 5000)
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK
        else { throw Failure(message: String(cString: sqlite3_errmsg(database))) }
        var rows: [[String: String]] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            var row: [String: String] = [:]
            for column in 0..<sqlite3_column_count(statement) {
                guard let value = value(of: column, in: statement) else { continue }
                row[String(cString: sqlite3_column_name(statement, column))] = value
            }
            rows.append(row)
        }
        return rows
    }

    private func value(of column: Int32, in statement: OpaquePointer?) -> String? {
        switch sqlite3_column_type(statement, column) {
        case SQLITE_NULL: nil
        // As text it would end at its first zero byte.
        case SQLITE_BLOB:
            UnsafeRawBufferPointer(
                start: sqlite3_column_blob(statement, column), count: Int(sqlite3_column_bytes(statement, column))
            ).map { String(format: "%02x", $0) }.joined()
        case SQLITE_FLOAT: String(sqlite3_column_double(statement, column))
        default: String(cString: sqlite3_column_text(statement, column))
        }
    }

    /// One column of a query.
    func values(_ column: String, _ sql: String) throws -> [String] {
        try rows(sql).compactMap { $0[column] }
    }

    /// The columns of each index on the check-in table, in their order.
    func checkInIndexColumns() throws -> Set<[String]> {
        let names = try values("name", "SELECT name FROM sqlite_master WHERE type = 'index' AND tbl_name = 'ZCHECKIN'")
        return Set(try names.map { try values("name", "SELECT name FROM pragma_index_info('\($0)') ORDER BY seqno") })
    }
}
