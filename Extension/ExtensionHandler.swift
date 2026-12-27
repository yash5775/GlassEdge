import Foundation

/// Safari needs a class to talk to in every extension. The work is done by the script in the page.
final class ExtensionHandler: NSObject, NSExtensionRequestHandling {
    func beginRequest(with context: NSExtensionContext) {
        context.completeRequest(returningItems: nil)
    }
}
