import CoreDesignSystem
import Domain
import PhotosUI
import SwiftUI
import UIKit

/// SCR-SET-04를 Store·기기 사진 선택기·카메라와 잇는다 (D-149).
/// 앨범은 시스템 사진 선택기라 저장소 권한을 묻지 않는다. 카메라는 iOS가 처음 열 때 권한을 묻는다 (사용자 결정 2026-12-24, Docs 후속).
/// iPhone 앨범 사진은 HEIC가 흔해서 호환 인코딩(`.compatible`)으로 JPEG로 받는다 (단위 8-1 결정)
public struct ProfileEditView: View {
    @State private var store: ProfileEditStore
    @State private var isAlbumOpen = false
    @State private var isCameraOpen = false
    @State private var albumItem: PhotosPickerItem?
    private let onClose: () -> Void

    public init(dependencies: SettingsDependencies, onClose: @escaping () -> Void) {
        _store = State(initialValue: ProfileEditStore(
            me: dependencies.me,
            profile: dependencies.profile,
            preparer: LivePhotoPreparer(),
            cameraAvailable: UIImagePickerController.isSourceTypeAvailable(.camera)
        ))
        self.onClose = onClose
    }

    public var body: some View {
        ProfileEditScreen(state: store.state, send: store.send)
            .toolbar(.hidden, for: .navigationBar)
            .task {
                store.send(.appeared)
                for await effect in store.effects {
                    switch effect {
                    case .close: onClose()
                    case .openAlbum: isAlbumOpen = true
                    case .openCamera: isCameraOpen = true
                    }
                }
            }
            .photosPicker(isPresented: $isAlbumOpen, selection: $albumItem, matching: .images, preferredItemEncoding: .compatible)
            .onChange(of: albumItem) { _, item in
                guard let item else { return }
                albumItem = nil
                Task {
                    do {
                        if let data = try await item.loadTransferable(type: Data.self) {
                            store.send(.photoPicked(data))
                        } else {
                            store.send(.photoLoadFailed)
                        }
                    } catch {
                        store.send(.photoLoadFailed)
                    }
                }
            }
            .fullScreenCover(isPresented: $isCameraOpen) {
                CameraPicker { image in
                    isCameraOpen = false
                    guard let image else { return }
                    if let data = LivePhotoPreparer.cameraJPEG(image) {
                        store.send(.photoPicked(data))
                    } else {
                        store.send(.photoLoadFailed)
                    }
                }
                .ignoresSafeArea()
            }
            .snackbarAutoDismiss(store.state.snackbar) { store.send(.snackbarDismissed) }
    }
}

/// 기기 카메라 (`UIImagePickerController`). 찍으면 그림을, 취소하면 nil을 넘긴다
struct CameraPicker: UIViewControllerRepresentable {
    let onFinish: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.allowsEditing = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onFinish: onFinish)
    }

    @MainActor final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onFinish: (UIImage?) -> Void

        init(onFinish: @escaping (UIImage?) -> Void) {
            self.onFinish = onFinish
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            onFinish(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onFinish(nil)
        }
    }
}
