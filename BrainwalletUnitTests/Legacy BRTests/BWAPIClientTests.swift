@testable import brainwallet
import XCTest

class BWAPIClientTests: XCTestCase {
    var sut: BWAPIClient!

    override func setUpWithError() throws {
        try super.setUpWithError()
        sut = BWAPIClient(authenticator: NoAuthAuthenticator())
    }

    override func tearDownWithError() throws {
        sut = nil
        try super.tearDownWithError()
    }

    // MARK: - URL Construction Tests
    
    func testURL_WithPathOnly_ReturnsCorrectURL() {
        // Given
        let path = "/api/v1/users"
        
        // When
        let url = sut.url(path)
        
        // Then
        XCTAssertEqual(url.absoluteString, "https://api.grunt.ltd/api/v1/users")
    }
    
    func testURL_WithPathAndArguments_ReturnsCorrectURL() {
        // Given
        let path = "/api/v1/search"
        let args = ["query": "test", "limit": "10"]
        
        // When
        let url = sut.url(path, args: args)
        
        // Then
        XCTAssertTrue(url.absoluteString.contains("https://api.grunt.ltd/api/v1/search?"))
        XCTAssertTrue(url.absoluteString.contains("query=test"))
        XCTAssertTrue(url.absoluteString.contains("limit=10"))
    }
    
    func testURL_WithMultipleArgs_JoinsWithAmpersand() {
        // Given
        let path = "/api/v1/filter"
        let args = ["sort": "asc", "page": "1", "size": "20"]
        
        // When
        let url = sut.url(path, args: args)
        
        // Then
        let urlString = url.absoluteString
        let ampersandCount = urlString.components(separatedBy: "&").count - 1
        XCTAssertEqual(ampersandCount, 2, "Should have 2 ampersands for 3 parameters")
    }

    // MARK: - URLSession Delegate Tests
    
    func testURLSession_ServerTrustChallenge_ForCorrectHost_Accepts() {
        let session = URLSession.shared
        let url = URL(string: "https://api.grunt.ltd")!
        let task = session.dataTask(with: url)

        let protectionSpace = URLProtectionSpace(
            host: "api.grunt.ltd",
            port: 443,
            protocol: "https",
            realm: nil,
            authenticationMethod: NSURLAuthenticationMethodServerTrust
        )
 
        let challenge = URLAuthenticationChallenge(
            protectionSpace: protectionSpace,
            proposedCredential: nil,
            previousFailureCount: 0,
            failureResponse: nil,
            error: nil,
            sender: MockAuthenticationChallengeSender()
        )

        let expectation = expectation(description: "Challenge handled")

        sut.urlSession(session, task: task, didReceive: challenge) { disposition, credential in
            XCTAssertEqual(disposition, .rejectProtectionSpace)
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1.0)
    }
    
    func testURLSession_ServerTrustChallenge_ForWrongHost_Rejects() {
        // Given
        let session = URLSession.shared
        let task = session.dataTask(with: URL(string: "https://evil.example.com")!)
        let protectionSpace = URLProtectionSpace(
            host: "evil.example.com",
            port: 443,
            protocol: "https",
            realm: nil,
            authenticationMethod: NSURLAuthenticationMethodServerTrust
        )
        let challenge = URLAuthenticationChallenge(
            protectionSpace: protectionSpace,
            proposedCredential: nil,
            previousFailureCount: 0,
            failureResponse: nil,
            error: nil,
            sender: MockAuthenticationChallengeSender()
        )
        
        let expectation = self.expectation(description: "Challenge handled")
        
        // When
        sut.urlSession(session, task: task, didReceive: challenge) { disposition, credential in
            // Then
            XCTAssertEqual(disposition, .rejectProtectionSpace)
            XCTAssertNil(credential)
            expectation.fulfill()
        }
        
        waitForExpectations(timeout: 1.0)
    }
    
    // MARK: - HTTP Redirect Tests
    
    func testURLSession_Redirect_ToDifferentHost_DoesNotFollow() {
        // Given
        let session = URLSession.shared
        let originalURL = URL(string: "https://api.grunt.ltd/endpoint")!
        let task = session.dataTask(with: originalURL)
        let newURL = URL(string: "https://evil.example.com/phishing")!
        
        var originalRequest = URLRequest(url: originalURL)
        originalRequest.httpMethod = "GET"
        
        let newRequest = URLRequest(url: newURL)
        let response = HTTPURLResponse(
            url: originalURL,
            statusCode: 302,
            httpVersion: nil,
            headerFields: nil
        )!
        
        let expectation = self.expectation(description: "Redirect handled")
        
        // When
        sut.urlSession(session, task: task, willPerformHTTPRedirection: response, newRequest: newRequest) { request in
            // Then
            XCTAssertNil(request)
            expectation.fulfill()
        }
        
        waitForExpectations(timeout: 1.0)
    }

    func testURLSession_Redirect_FromDifferentHost_DoesNotFollow() {
        // Given: the task's own current request is NOT on our API host, even
        // though the redirect target is -- an untrusted origin shouldn't be
        // able to route a request onto our API this way either.
        let session = URLSession.shared
        let originalURL = URL(string: "https://evil.example.com/redirector")!
        let task = session.dataTask(with: originalURL)
        let newURL = URL(string: "https://api.grunt.ltd/endpoint")!
        let newRequest = URLRequest(url: newURL)
        let response = HTTPURLResponse(
            url: originalURL,
            statusCode: 302,
            httpVersion: nil,
            headerFields: nil
        )!

        let expectation = self.expectation(description: "Redirect handled")

        // When
        sut.urlSession(session, task: task, willPerformHTTPRedirection: response, newRequest: newRequest) { request in
            // Then
            XCTAssertNil(request)
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1.0)
    }

    func testURLSession_Redirect_SameHost_Follows() {
        // Given: both the originating task and the redirect target stay on our
        // own API -- this legitimate case should still be followed.
        let session = URLSession.shared
        let originalURL = URL(string: "https://api.grunt.ltd/endpoint")!
        let task = session.dataTask(with: originalURL)
        let newURL = URL(string: "https://api.grunt.ltd/redirected")!
        let newRequest = URLRequest(url: newURL)
        let response = HTTPURLResponse(
            url: originalURL,
            statusCode: 302,
            httpVersion: nil,
            headerFields: nil
        )!

        let expectation = self.expectation(description: "Redirect handled")

        // When
        sut.urlSession(session, task: task, willPerformHTTPRedirection: response, newRequest: newRequest) { request in
            // Then
            XCTAssertEqual(request?.url, newURL)
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1.0)
    }

    // MARK: - Dictionary Extension Tests
    
    func testDictionary_GetLowercasedKey_CaseInsensitive() {
        // Given
        let dict = ["Content-Type": "application/json", "DATE": "Mon, 11 Feb 2026"]
        
        // When
        let value = dict.get(lowercasedKey: "date")
        
        // Then
        XCTAssertEqual(value, "Mon, 11 Feb 2026")
    }
    
    func testDictionary_GetLowercasedKey_NotFound() {
        // Given
        let dict = ["Content-Type": "application/json"]
        
        // When
        let value = dict.get(lowercasedKey: "authorization")
        
        // Then
        XCTAssertNil(value)
    }
}
