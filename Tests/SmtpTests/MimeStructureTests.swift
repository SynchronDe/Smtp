//
//  Regression tests for the MIME structure of emails with attachments.
//

import XCTest
import NIO
@testable import Smtp

final class MimeStructureTests: XCTestCase {

    private func render(attachments: Int, isBodyHtml: Bool) throws -> String {
        var email = try Email(from: EmailAddress(address: "sender@example.com", name: "Sender"),
                              to: [EmailAddress(address: "recipient@example.com", name: "Recipient")],
                              subject: "Document",
                              body: isBodyHtml ? "<p>Document attached.</p>" : "Document attached.",
                              isBodyHtml: isBodyHtml)
        for index in 0..<attachments {
            email.addAttachment(Attachment(name: "Document_\(index).pdf",
                                           contentType: "application/pdf",
                                           data: Attachments.text()))
        }
        var buffer = ByteBufferAllocator().buffer(capacity: 4096)
        email.write(to: &buffer)
        return buffer.getString(at: 0, length: buffer.readableBytes) ?? ""
    }

    private func boundaryParameter(of mime: String) -> String {
        guard let range = mime.range(of: "boundary=\"") else { return "" }
        return String(mime[range.upperBound...].prefix(while: { $0 != "\"" }))
    }

    /// One delimiter per part (body plus attachments), and the body ends with
    /// exactly one close delimiter, right before the end of the data.
    func testMultipartDelimiters() throws {
        for count in 1...3 {
            for isBodyHtml in [true, false] {
                let variant = "attachments=\(count), html=\(isBodyHtml)"
                let mime = try render(attachments: count, isBodyHtml: isBodyHtml)
                let boundary = boundaryParameter(of: mime)
                XCTAssertFalse(boundary.isEmpty, "Boundary not found (\(variant))")

                let closeDelimiters = mime.components(separatedBy: "--\(boundary)--").count - 1
                // Every delimiter, the close delimiter included.
                let delimiters = mime.components(separatedBy: "--\(boundary)").count - 1
                XCTAssertEqual(closeDelimiters, 1, variant)
                XCTAssertEqual(delimiters, count + 2, variant)
                XCTAssertTrue(mime.hasSuffix("--\(boundary)--\r\n\r\n."), "Close delimiter not at the end (\(variant))")
            }
        }
    }
}
