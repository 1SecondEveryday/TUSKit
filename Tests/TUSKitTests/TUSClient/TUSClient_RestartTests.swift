import XCTest
import TUSKit // ⚠️ No testable import. Make sure we test the public api here, and not against internals. Please look at TUSClientInternalTests if you want a testable import version.

final class TUSClient_RestartTests: XCTestCase {

    var client: TUSClient!
    var tusDelegate: TUSMockDelegate!
    var relativeStoragePath: URL!
    var fullStoragePath: URL!
    var data: Data!
    var mockTestID: String!

    private var receivedRequests: [URLRequest] {
        MockURLProtocol.receivedRequests(testID: mockTestID)
    }

    override func setUp() {
        super.setUp()

        relativeStoragePath = URL(string: UUID().uuidString)!
        mockTestID = UUID().uuidString
        MockURLProtocol.reset(testID: mockTestID)

        let docDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        fullStoragePath = docDir.appendingPathComponent(relativeStoragePath.absoluteString)
        clearDirectory(dir: fullStoragePath)

        data = Data("abcdef".utf8)

        client = makeClient(storagePath: relativeStoragePath,
                            sessionIdentifier: "TEST-\(mockTestID!)",
                            mockTestID: mockTestID)
        tusDelegate = TUSMockDelegate()
        client.delegate = tusDelegate
        do {
            try client.reset()
        } catch {
            XCTFail("Could not reset \(error)")
        }
    }

    override func tearDown() {
        super.tearDown()
        MockURLProtocol.reset(testID: mockTestID)
        clearDirectory(dir: fullStoragePath)
    }

    func testRestartCreatesTheUploadAgainWithTheNewHeaders() throws {
        // Creation succeeds, so the failed upload has a remote destination it would otherwise resume from.
        prepareNetworkForSuccesfulUploads(data: data, testID: mockTestID)
        prepareNetworkForFailingUploads(testID: mockTestID)
        let id = try client.upload(data: data, customHeaders: ["AuthorizationSignature": "stale", "Old": "header"])
        waitForUploadsToFail()

        prepareNetworkForSuccesfulUploads(data: data, testID: mockTestID)
        resetReceivedRequests(testID: mockTestID)

        XCTAssertTrue(try client.restart(id: id, customHeaders: ["AuthorizationSignature": "fresh"]))
        waitForUploadsToFinish()

        let first = try XCTUnwrap(receivedRequests.first)
        XCTAssertEqual(first.httpMethod, "POST")
        XCTAssertEqual(first.value(forHTTPHeaderField: "AuthorizationSignature"), "fresh")
        XCTAssertNil(first.value(forHTTPHeaderField: "Old"))
        XCTAssertFalse(receivedRequests.contains { $0.httpMethod == "HEAD" })
        XCTAssertEqual(tusDelegate.finishedUploads.map(\.0), [id])
    }

    func testRestartedUploadIsNoLongerFailed() throws {
        prepareNetworkForErronousResponses(testID: mockTestID)
        let id = try client.upload(data: data)
        waitForUploadsToFail()
        XCTAssertEqual(try client.failedUploadIDs(), [id])

        prepareNetworkForSuccesfulUploads(data: data, testID: mockTestID)
        try client.restart(id: id, customHeaders: [:])

        XCTAssertEqual(try client.failedUploadIDs(), [])
        waitForUploadsToFinish()
    }

    func testRestartKeepsTheNewHeadersAcrossRelaunch() throws {
        prepareNetworkForErronousResponses(testID: mockTestID)
        let id = try client.upload(data: data, customHeaders: ["AuthorizationSignature": "stale"])
        waitForUploadsToFail()

        try client.restart(id: id, customHeaders: ["AuthorizationSignature": "fresh"])
        client.stopAndCancelAll()

        let upload = try XCTUnwrap(try client.getStoredUploads().first { $0.id == id })
        XCTAssertEqual(upload.customHeaders, ["AuthorizationSignature": "fresh"])
        XCTAssertNil(upload.remoteDestination)
        XCTAssertNil(upload.uploadedRange)
    }

    func testRestartReturnsFalseForAnUnknownUpload() throws {
        prepareNetworkForErronousResponses(testID: mockTestID)
        try client.upload(data: data)
        waitForUploadsToFail()

        XCTAssertFalse(try client.restart(id: UUID(), customHeaders: [:]))
    }

    // MARK: - Private helper methods

    private func waitForUploadsToFinish(_ amount: Int = 1) {
        let uploadExpectation = expectation(description: "Waiting for upload to finish")
        uploadExpectation.expectedFulfillmentCount = amount
        tusDelegate.finishUploadExpectation = uploadExpectation
        waitForExpectations(timeout: 6, handler: nil)
    }

    private func waitForUploadsToFail(_ amount: Int = 1) {
        let uploadFailedExpectation = expectation(description: "Waiting for upload to fail")
        uploadFailedExpectation.expectedFulfillmentCount = amount
        tusDelegate.uploadFailedExpectation = uploadFailedExpectation
        waitForExpectations(timeout: 6, handler: nil)
    }
}
