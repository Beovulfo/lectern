import UIKit

/// The system share sheet, presented from UIKit at full height so share extensions behave.
/// On iPad and Mac it opens as a popover, which UIKit requires an anchor for (it stops the app
/// without one), so it is anchored at the bottom centre of the screen with no arrow.
@MainActor
enum ShareSheet {
    static func present(_ items: [Any],
                        completion: UIActivityViewController.CompletionWithItemsHandler? = nil) -> Bool {
        let scene = UIApplication.shared.connectedScenes
            .first { $0.activationState == .foregroundActive } as? UIWindowScene
        guard var top = scene?.keyWindow?.rootViewController else { return false }
        while let next = top.presentedViewController { top = next }
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.completionWithItemsHandler = completion
        if let popover = controller.popoverPresentationController {
            let bounds = top.view.bounds
            popover.sourceView = top.view
            popover.sourceRect = CGRect(x: bounds.midX, y: bounds.maxY - 80, width: 1, height: 1)
            popover.permittedArrowDirections = []
        }
        top.present(controller, animated: true)
        return true
    }
}
