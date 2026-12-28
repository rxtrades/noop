#if os(iOS)
import SwiftUI
import PhotosUI
import FoodLog

enum FoodCaptureSource: Identifiable {
    case camera, library
    var id: Int { self == .camera ? 0 : 1 }
    static var cameraAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }
}

struct FoodCapturedPhoto: Identifiable {
    let id = UUID()
    let image: UIImage
    let jpeg: Data
}

/// Presents the camera (or the photo library when there's no camera, e.g. Simulator) and then the scan
/// result. Attach once per screen; set `source` to start.
struct FoodCaptureModifier: ViewModifier {
    @Binding var source: FoodCaptureSource?
    var onLogged: (Meal) -> Void

    @State private var cameraShown = false
    @State private var libraryShown = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var captured: FoodCapturedPhoto?

    func body(content: Content) -> some View {
        content
            .onChange(of: source?.id) { _, _ in
                guard let s = source else { return }
                source = nil
                if s == .camera && FoodCaptureSource.cameraAvailable { cameraShown = true } else { libraryShown = true }
            }
            .fullScreenCover(isPresented: $cameraShown) {
                FoodCameraPicker { image in
                    cameraShown = false
                    if let image { accept(image) }
                }
                .ignoresSafeArea()
            }
            .photosPicker(isPresented: $libraryShown, selection: $pickerItem, matching: .images)
            .onChange(of: pickerItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let img = UIImage(data: data) {
                        accept(img)
                    }
                    pickerItem = nil
                }
            }
            .fullScreenCover(item: $captured) { photo in
                FoodScanView(image: photo.image, jpeg: photo.jpeg,
                             onClose: { captured = nil },
                             onLogged: { meal in captured = nil; onLogged(meal) })
            }
    }

    private func accept(_ image: UIImage) {
        guard let jpeg = FoodPhotoEncoder.jpeg(from: image), let normalized = UIImage(data: jpeg) else { return }
        // Delay one runloop so the dismissing picker and the scan cover don't collide.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            captured = FoodCapturedPhoto(image: normalized, jpeg: jpeg)
        }
    }
}

extension View {
    func foodCapture(source: Binding<FoodCaptureSource?>, onLogged: @escaping (Meal) -> Void = { _ in }) -> some View {
        modifier(FoodCaptureModifier(source: source, onLogged: onLogged))
    }
}

/// Minimal UIImagePickerController camera wrapper (photo only, no editing).
struct FoodCameraPicker: UIViewControllerRepresentable {
    var completion: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(completion: completion) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let completion: (UIImage?) -> Void
        init(completion: @escaping (UIImage?) -> Void) { self.completion = completion }
        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            completion(info[.originalImage] as? UIImage)
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { completion(nil) }
    }
}
#endif
