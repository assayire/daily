import Foundation

enum ZipWriter {
    struct Entry {
        var path: String
        var data: Data
        var modified: Date = .now
    }

    static func archive(_ entries: [Entry]) -> Data {
        var local = Data()
        var central = Data()
        var written: [(entry: Entry, offset: UInt32, name: Data)] = []

        for entry in entries {
            let name = Data(entry.path.utf8)
            let offset = UInt32(local.count)
            let crc = CRC32.checksum(entry.data)
            let size = UInt32(entry.data.count)
            let (time, date) = dosTimestamp(entry.modified)
            appendLocalHeader(
                to: &local,
                name: name,
                crc: crc,
                size: size,
                time: time,
                date: date
            )
            local.append(entry.data)
            written.append((entry, offset, name))
        }

        let centralOffset = UInt32(local.count)
        for item in written {
            let crc = CRC32.checksum(item.entry.data)
            let size = UInt32(item.entry.data.count)
            let (time, date) = dosTimestamp(item.entry.modified)
            appendCentralHeader(
                to: &central,
                name: item.name,
                crc: crc,
                size: size,
                time: time,
                date: date,
                offset: item.offset
            )
        }

        var archive = local
        archive.append(central)
        appendEndRecord(
            to: &archive,
            count: UInt16(written.count),
            centralSize: UInt32(central.count),
            centralOffset: centralOffset
        )
        return archive
    }

    private static func appendLocalHeader(
        to data: inout Data,
        name: Data,
        crc: UInt32,
        size: UInt32,
        time: UInt16,
        date: UInt16
    ) {
        data.appendUInt32(0x04034b50)
        data.appendUInt16(20)
        data.appendUInt16(0x0800)
        data.appendUInt16(0)
        data.appendUInt16(time)
        data.appendUInt16(date)
        data.appendUInt32(crc)
        data.appendUInt32(size)
        data.appendUInt32(size)
        data.appendUInt16(UInt16(name.count))
        data.appendUInt16(0)
        data.append(name)
    }

    private static func appendCentralHeader(
        to data: inout Data,
        name: Data,
        crc: UInt32,
        size: UInt32,
        time: UInt16,
        date: UInt16,
        offset: UInt32
    ) {
        data.appendUInt32(0x02014b50)
        data.appendUInt16(20)
        data.appendUInt16(20)
        data.appendUInt16(0x0800)
        data.appendUInt16(0)
        data.appendUInt16(time)
        data.appendUInt16(date)
        data.appendUInt32(crc)
        data.appendUInt32(size)
        data.appendUInt32(size)
        data.appendUInt16(UInt16(name.count))
        data.appendUInt16(0)
        data.appendUInt16(0)
        data.appendUInt16(0)
        data.appendUInt16(0)
        data.appendUInt32(0)
        data.appendUInt32(offset)
        data.append(name)
    }

    private static func appendEndRecord(
        to data: inout Data,
        count: UInt16,
        centralSize: UInt32,
        centralOffset: UInt32
    ) {
        data.appendUInt32(0x06054b50)
        data.appendUInt16(0)
        data.appendUInt16(0)
        data.appendUInt16(count)
        data.appendUInt16(count)
        data.appendUInt32(centralSize)
        data.appendUInt32(centralOffset)
        data.appendUInt16(0)
    }

    private static func dosTimestamp(_ date: Date) -> (UInt16, UInt16) {
        let calendar = Calendar(identifier: .gregorian)
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let year = UInt16(max(0, (parts.year ?? 1980) - 1980))
        let time = UInt16((parts.hour ?? 0) << 11 | (parts.minute ?? 0) << 5 | (parts.second ?? 0) / 2)
        let day = UInt16(year << 9 | UInt16(parts.month ?? 1) << 5 | UInt16(parts.day ?? 1))
        return (time, day)
    }
}

private enum CRC32 {
    static func checksum(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in data {
            crc = table[Int((crc ^ UInt32(byte)) & 0xFF)] ^ (crc >> 8)
        }
        return crc ^ 0xFFFF_FFFF
    }

    private static let table: [UInt32] = (0..<256).map { index in
        var value = UInt32(index)
        for _ in 0..<8 {
            value = (value & 1) == 1 ? (0xEDB8_8320 ^ (value >> 1)) : (value >> 1)
        }
        return value
    }
}

private extension Data {
    mutating func appendUInt16(_ value: UInt16) {
        var little = value.littleEndian
        append(Data(bytes: &little, count: 2))
    }

    mutating func appendUInt32(_ value: UInt32) {
        var little = value.littleEndian
        append(Data(bytes: &little, count: 4))
    }
}
