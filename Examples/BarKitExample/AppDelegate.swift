import BarKit
import BarKitGallery

/// Starts and stops the shared model with the app; a reopen brings a hidden
/// menu bar item back. Everything else is `MenuBarAppDelegate`.
final class AppDelegate: MenuBarAppDelegate {
    override var model: (any MenuBarAppModel)? { GalleryModel.shared }
}
