import Foundation
import Testing
@testable import GISToolsFIT

/// The compressed timestamp header as the FIT protocol lays it out: bit 7 set, the local message type in bits 5 and 6
/// (0 to 3), and the time offset in bits 0 to 4. Bit 6 is part of the local message type, not of the marker.
struct CompressedTimestampHeaderTests {

    /// Each local message type from 0 to 3 reads with its own definition. The three definitions differ in size, so a
    /// header read with another type's definition loses the byte alignment of every message after it.
    @Test
    func eachLocalMessageTypeReadsWithItsOwnDefinition() async throws {
        let reference: UInt32 = 1_000_000_000

        var body = Data()
        body.append(FITTestBuilder.definition(
            local: 0, global: 20, fields: [(253, 4, 0x86), (0, 4, 0x85), (1, 4, 0x85)]))
        body.append(FITTestBuilder.definition(
            local: 2, global: 20, fields: [(253, 4, 0x86), (3, 1, 0x02)]))
        body.append(FITTestBuilder.definition(
            local: 3, global: 20, fields: [(253, 4, 0x86), (4, 1, 0x02), (3, 1, 0x02)]))

        // A regular record sets the reference time.
        body.append(FITTestBuilder.dataHeader(local: 2))
        body.append(FITTestBuilder.le32(reference))
        body.append(120)

        // Local type 3, two seconds later: cadence, then heart rate.
        body.append(0xE2)  // 1 11 00010: compressed, local type 3, offset 2
        body.append(80)
        body.append(130)

        // Local type 2, three seconds later.
        body.append(0xC3)  // 1 10 00011: compressed, local type 2, offset 3
        body.append(140)

        // Local type 0, whose header has bit 6 clear, four seconds later.
        body.append(0x84)  // 1 00 00100: compressed, local type 0, offset 4
        body.append(FITTestBuilder.sint32(FITTestBuilder.semicircles(47.0)))
        body.append(FITTestBuilder.sint32(FITTestBuilder.semicircles(11.0)))

        // The test builder writes the same layout.
        #expect(FITTestBuilder.compressedHeader(local: 0, offset: 4) == 0x84)
        #expect(FITTestBuilder.compressedHeader(local: 2, offset: 3) == 0xC3)
        #expect(FITTestBuilder.compressedHeader(local: 3, offset: 2) == 0xE2)

        let records = try FITDecoder.decode(data: FITTestBuilder.file(body: body), verifyCRC: true)
            .filter { $0.globalMessageNumber == 20 }
        #expect(records.count == 4)
        guard records.count == 4 else { return }
        #expect(records[1].fields[253] as? UInt32 == reference + 2)
        #expect(records[1].fields[4] as? UInt8 == 80)
        #expect(records[1].fields[3] as? UInt8 == 130)
        #expect(records[2].fields[253] as? UInt32 == reference + 3)
        #expect(records[2].fields[3] as? UInt8 == 140)
        #expect(records[3].fields[253] as? UInt32 == reference + 4)
        #expect(records[3].fields[0] as? Int32 == FITTestBuilder.semicircles(47.0))
        #expect(records[3].fields[1] as? Int32 == FITTestBuilder.semicircles(11.0))
    }
}
