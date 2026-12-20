import BarKit
import BarKitGallery
import SwiftUI

@main
@MainActor
struct BarKitExampleApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = GalleryModel.shared

    var body: some Scene {
        MenuBarScene(model: model) {
            GalleryMenu(model: model)
        }
    }
}
