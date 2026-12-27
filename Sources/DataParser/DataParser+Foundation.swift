//
//  DataParser+Foundation.swift
//  
//
//  Created by Charles Srstka on 3/10/22.
//

#if Foundation
#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

extension DataParser {
    public mutating func readData(count: some BinaryInteger, advance: Bool = true) throws(DataParserError) -> Data {
        let count = Int(count)
        let ptr = UnsafeMutablePointer<UInt8>.allocate(capacity: count)
        let data: Data

        do {
            try self.copyToPointer(ptr, count: count, advance: advance)

            data = Data(bytesNoCopy: ptr, count: count, deallocator: .custom { ptr, _ in
                ptr.deallocate()
            })
        } catch {
            ptr.deallocate()
            throw error
        }

        return data
    }

    public mutating func readDataToEnd(advance: Bool = true) throws(DataParserError) -> Data {
        return try self.readData(count: self.bytesLeft, advance: advance)
    }

    public mutating func readString(
        byteCount: some BinaryInteger,
        encoding: String.Encoding,
        advance: Bool = true
    ) throws(DataParserError) -> String {
        try self._makeAtomic(advance: advance) { parser throws(DataParserError) in
            let data = try parser.readData(count: byteCount, advance: advance)
            guard let string = String(data: data, encoding: encoding) else {
                throw DataParserError.invalidData
            }

            return string
        }
    }

    public mutating func readCString(encoding: String.Encoding, advance: Bool = true) throws(DataParserError) -> String {
        try self._makeAtomic(advance: advance) { parser throws(DataParserError) in
            let data = try parser.readCStringBytes(advance: advance)
            return try parser.string(from: data, requireNullTerminator: false, encoding: encoding)
        }
    }

    public mutating func readCString(
        byteCount: some BinaryInteger,
        requireNullTerminator: Bool = true,
        encoding: String.Encoding,
        advance: Bool = true
    ) throws(DataParserError) -> String {
        try self._makeAtomic(advance: advance) { parser throws(DataParserError) in
            let data = try parser.readData(count: byteCount, advance: advance)
            return try parser.string(from: data, requireNullTerminator: requireNullTerminator, encoding: encoding)
        }
    }

    private mutating func readCStringBytes(advance: Bool) throws(DataParserError) -> Data {
        try self._makeAtomic(advance: advance) { parser throws(DataParserError) in
            let (length: byteCount, hasTerminator: hasTerminator) = try parser.getCStringLength()

            let bytes = try parser.readData(count: byteCount, advance: advance)

            if advance && hasTerminator {
                try parser.skipBytes(1)
            }

            return bytes
        }
    }
    
    private func string(
        from data: Data,
        requireNullTerminator: Bool,
        encoding: String.Encoding
    ) throws(DataParserError) -> String {
        let nullIdx: Data.Index = try { () throws(DataParserError) in
            guard let idx = data.firstIndex(where: { $0 == 0 }) else {
                if requireNullTerminator {
                    throw DataParserError.invalidData
                }

                return data.endIndex
            }

            return idx
        }()

        switch encoding {
        case .utf8:
            return String(decoding: data[..<nullIdx], as: UTF8.self)
        default:
            guard let string = String(bytes: data[..<nullIdx], encoding: encoding) else {
                throw DataParserError.invalidData
            }

            return string
        }
    }

    public mutating func readFileSystemRepresentation(
        isDirectory: Bool? = nil,
        advance: Bool = true
    ) throws(DataParserError) -> URL {
        try self._makeAtomic(advance: advance) { parser throws(DataParserError) in
            var bytes = try parser.readCStringBytes(advance: true)
            guard !bytes.isEmpty else { throw DataParserError.invalidData }

            bytes.append(0)

            let url = try bytes.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) -> URL? in
                if let isDirectory {
                    guard let path = bytes.bindMemory(to: Int8.self).baseAddress else { return nil }

                    return URL(fileURLWithFileSystemRepresentation: path, isDirectory: isDirectory, relativeTo: nil)
                }

                let path = FileManager.default.string(
                    withFileSystemRepresentation: bytes.bindMemory(to: Int8.self).baseAddress!,
                    length: bytes.count - 1
                )

                return if #available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, macCatalyst 16.0, *) {
                    URL(filePath: path, directoryHint: .checkFileSystem)
                } else {
                    URL(fileURLWithPath: path)
                }
            }

            guard let url else { throw DataParserError.invalidData }
            return url
        }
    }

    public mutating func readPascalString(
        encoding: String.Encoding,
        advance: Bool = true
    ) throws(DataParserError) -> String {
        try self._makeAtomic(advance: advance) { parser throws(DataParserError) in
            let count: UInt8 = try parser.readByte(advance: true)
            return try parser.readString(byteCount: Int(count), encoding: encoding, advance: advance)
        }
    }

    public mutating func readUUID(advance: Bool = true) throws(DataParserError) -> UUID {
        var uuid = uuid_t(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
        try withUnsafeMutableBytes(of: &uuid) { buf throws(DataParserError) in
            try self.copyToBuffer(buf, byteCount: MemoryLayout<uuid_t>.size, advance: advance)
        }

        return UUID(uuid: uuid)
    }
}

#endif
