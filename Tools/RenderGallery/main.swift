import BarKitGallery
import BarKitPreviewRender

// Renders every gallery state in light and dark appearance to PNG files.
// Usage: swift run RenderGallery <output-directory>   (default: build/gallery)

let out = CommandLine.arguments.dropFirst().first ?? "build/gallery"
PreviewRenderer.prepareForCommandLineUse()
try PreviewRenderer.renderAll(GalleryState.self, to: out) { state in
    GalleryMenu(model: .preview(state), state: state)
}
