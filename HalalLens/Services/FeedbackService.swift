import Foundation
import UIKit

/// Sends feedback to the app owner's inbox through Web3Forms, the same way as the website.
enum FeedbackService {
    enum Outcome { case sent, failed, offline }

    private struct Reply: Decodable { var success: Bool? }

    @MainActor
    static func send(kind: String, message: String, email: String, details: String?, language: String) async -> Outcome {
        var body = ["access_key": AppConfig.feedbackKey, "subject": "Halal Hai? feedback: \(kind)", "from_name": "Halal Hai?", "type": kind,
                    "message": message, "app_language": language, "phone": "\(UIDevice.current.model) app, version \(UIDevice.current.systemVersion)"]
        if !email.isEmpty { body["email"] = email }
        if let details { body["product_details"] = details }

        var request = URLRequest(url: URL(string: "https://api.web3forms.com/submit")!, timeoutInterval: 20)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try? JSONEncoder().encode(body)
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let accepted = (try? JSONDecoder().decode(Reply.self, from: data))?.success == true
            return (response as? HTTPURLResponse)?.statusCode == 200 && accepted ? .sent : .failed
        } catch let error as URLError where [.notConnectedToInternet, .networkConnectionLost, .dataNotAllowed].contains(error.code) {
            return .offline
        } catch {
            return .failed
        }
    }
}
