import CoreDesignSystem
import Domain
import Foundation
import Observation

/// SCR-SET-04 내 프로필 (FR-AUTH-07 AC3~AC8, D-146~D-149). 원래 이름·사진은 기기의 내 정보다.
/// 저장이 중간에 실패해도 된 것은 기기의 내 정보가 바뀌어 원래 값이 되므로, 다시 누르면 남은 것만 저장된다 (D-146)
public struct ProfileEditState: Equatable, Sendable {
    /// 아바타에 보이는 사진의 선택 (저장 전에는 기기에서 고르기만 한다)
    public enum PhotoSelection: Equatable, Sendable {
        /// 건드리지 않음: 서버에 있는 사진(없으면 글자 아바타)
        case keep
        case picked(PickedPhoto)
        /// [기본 이미지로 변경]: 저장하면 서버의 사진을 지운다
        case defaultImage
    }

    /// [저장]이 서버에 보낼 사진 일
    public enum PhotoChange: Equatable, Sendable {
        case none
        case upload(PickedPhoto)
        case delete
    }

    public var me: Me?
    /// 입력 중인 이름. 아직 건드리지 않았으면 nil이라 기기의 이름을 보인다
    public var editedName: String?
    public var selection: PhotoSelection = .keep
    public var isSheetOpen = false
    /// 카메라가 있다. 없으면(시뮬레이터 등) 시트에서 [사진 찍기]를 숨긴다
    public var cameraAvailable: Bool
    /// 고른 사진을 읽는 중
    public var isPreparing = false
    public var isLoading = false
    public var snackbar: SnackbarMessage?

    public init(me: Me? = nil, editedName: String? = nil, selection: PhotoSelection = .keep, isSheetOpen: Bool = false, cameraAvailable: Bool = true, isPreparing: Bool = false, isLoading: Bool = false, snackbar: SnackbarMessage? = nil) {
        self.me = me
        self.editedName = editedName
        self.selection = selection
        self.isSheetOpen = isSheetOpen
        self.cameraAvailable = cameraAvailable
        self.isPreparing = isPreparing
        self.isLoading = isLoading
        self.snackbar = snackbar
    }

    public var name: String { editedName ?? me?.nickname ?? "" }
    public var nameLength: Int { ProfileRules.nameLength(name) }
    /// 앞뒤 공백을 지운 뒤 비면 오류 문구를 보이고 저장할 수 없다
    public var isNameError: Bool { me != nil && !ProfileRules.isNameValid(name) }
    /// 공백만 다른 이름은 바뀐 것이 아니다
    public var nameChanged: Bool {
        guard let me else { return false }
        return ProfileRules.normalizeName(name) != ProfileRules.normalizeName(me.nickname)
    }

    public var savedPhoto: ProfilePhotoKey? { me.flatMap(ProfilePhotoKey.mine) }

    /// 기본 이미지로 바꿨는데 원래 사진이 없었으면 바뀐 것이 아니다
    public var photoChange: PhotoChange {
        switch selection {
        case .keep: .none
        case .picked(let photo): .upload(photo)
        case .defaultImage: savedPhoto == nil ? .none : .delete
        }
    }

    /// 아바타에 그릴 서버 사진 (고른 사진·기본 이미지가 아닐 때)
    public var shownPhoto: ProfilePhotoKey? {
        selection == .keep ? savedPhoto : nil
    }

    public var pickedPhoto: PickedPhoto? {
        if case .picked(let photo) = selection { return photo }
        return nil
    }

    /// 사진이 보이는지 (아바타 접근성 "선택한 프로필 사진"·"기본 프로필 이미지")
    public var hasPhoto: Bool { pickedPhoto != nil || shownPhoto != nil }

    /// [저장]은 바뀐 게 있고 이름이 비지 않았을 때만 활성이다 (D-146)
    public var canSave: Bool {
        me != nil && !isLoading && !isPreparing && !isNameError && (nameChanged || photoChange != .none)
    }

    /// "상대에게 이렇게 보여요"의 이름. 비면 화면이 "이름 없음"을 쓴다
    public var previewName: String { ProfileRules.normalizeName(name) }

    public var accountLabel: ProfileRules.AccountLabel? { me.map(ProfileRules.accountLabel) }
}

public enum ProfileEditIntent: Sendable {
    case appeared
    case nameChanged(String)
    /// 카메라 버튼·[사진 변경]
    case tapPhoto
    case dismissSheet
    case tapAlbum
    case tapCamera
    case tapDefaultImage
    /// 사진 선택기·카메라가 바이트를 건넸다
    case photoPicked(Data)
    /// 사진 선택기가 고른 사진을 읽지 못했다
    case photoLoadFailed
    case tapSave
    case tapBack
    case snackbarDismissed
}

public enum ProfileEditEffect: Equatable, Sendable {
    /// 이름·사진이 모두 저장됐다 → 전체 메뉴로 (보드 [저장] → Menu). 뒤로 가기도 같다
    case close
    /// 기기 사진 선택기를 연다
    case openAlbum
    /// 카메라를 연다 (처음이면 시스템이 권한을 묻는다, 사용자 결정 2026-12-24)
    case openCamera
}

@MainActor @Observable
public final class ProfileEditStore {
    public private(set) var state: ProfileEditState
    public let effects: AsyncStream<ProfileEditEffect>

    private let meRepository: any MeRepository
    private let profile: any ProfileRepository
    private let preparer: any PhotoPreparing
    private let effectContinuation: AsyncStream<ProfileEditEffect>.Continuation
    @ObservationIgnored private var observeTask: Task<Void, Never>?
    @ObservationIgnored private var prepareTask: Task<Void, Never>?
    @ObservationIgnored private var requestTask: Task<Void, Never>?

    public init(me: any MeRepository, profile: any ProfileRepository, preparer: any PhotoPreparing, cameraAvailable: Bool) {
        meRepository = me
        self.profile = profile
        self.preparer = preparer
        state = ProfileEditState(cameraAvailable: cameraAvailable)
        (effects, effectContinuation) = AsyncStream.makeStream()
    }

    deinit {
        observeTask?.cancel()
        prepareTask?.cancel()
        requestTask?.cancel()
        effectContinuation.finish()
    }

    public func send(_ intent: ProfileEditIntent) {
        switch intent {
        case .appeared:
            guard observeTask == nil else { return }
            let stream = meRepository.observeMe()
            observeTask = Task { [weak self] in
                for await me in stream { self?.state.me = me }
            }
        case .nameChanged(let text):
            guard !state.isLoading else { return }
            // 10자에서 더 입력되지 않는다 (D-146)
            state.editedName = ProfileRules.limitName(text)
        case .tapPhoto:
            guard !state.isLoading else { return }
            state.isSheetOpen = true
        case .dismissSheet:
            state.isSheetOpen = false
        case .tapAlbum:
            state.isSheetOpen = false
            effectContinuation.yield(.openAlbum)
        case .tapCamera:
            state.isSheetOpen = false
            // 카메라가 없으면 시트가 이 줄을 숨긴다. 그래도 들어오면 아무것도 하지 않는다
            if state.cameraAvailable { effectContinuation.yield(.openCamera) }
        case .tapDefaultImage:
            state.isSheetOpen = false
            state.selection = .defaultImage
        case .photoPicked(let data):
            prepare(data)
        case .photoLoadFailed:
            state.snackbar = SnackbarMessage(DataError.api(.internalError()).message)
        case .tapSave:
            save()
        case .tapBack:
            // 뒤로 가기는 저장하지 않고 닫는다 (보드 뒤로 → Menu)
            guard !state.isLoading else { return }
            effectContinuation.yield(.close)
        case .snackbarDismissed:
            state.snackbar = nil
        }
    }

    /// 고른 사진을 검사하고 줄인다. 통과하면 기기 미리보기만 바꾸고 올리지 않는다. 걸리면 아바타는 원래 모습 그대로다 (D-147)
    private func prepare(_ data: Data) {
        prepareTask?.cancel()
        state.isPreparing = true
        let preparer = self.preparer
        prepareTask = Task { [weak self] in
            let result = await preparer.prepare(data)
            guard let self, !Task.isCancelled else { return }
            state.isPreparing = false
            switch result {
            case .ready(let photo):
                if !state.isLoading { state.selection = .picked(photo) }
            case .tooLarge:
                state.snackbar = SnackbarMessage(String(localized: "profile.photo.tooLarge", bundle: .module))
            case .badType:
                state.snackbar = SnackbarMessage(String(localized: "profile.photo.badType", bundle: .module))
            case .failed:
                state.snackbar = SnackbarMessage(DataError.api(.internalError()).message)
            }
        }
    }

    /// [저장] (D-146): 이름이 바뀌었으면 이름 → 사진이 바뀌었으면 사진(기본 이미지면 삭제). 도는 동안 "요청 중"으로 덮는다(D-115).
    /// 중간에 실패하면 거기서 멈추고 오류를 보인다. 모두 성공하면 닫는다. 오프라인이면 리포지토리가 요청 없이 `.offline`을 던진다 (NFR-OFF-02)
    private func save() {
        guard state.canSave else { return }
        state.isLoading = true
        let nameChanged = state.nameChanged
        let name = ProfileRules.normalizeName(state.name)
        let photoChange = state.photoChange
        let profile = self.profile
        requestTask = Task { [weak self] in
            var failure: DataError?
            var photoDone = false
            do throws(DataError) {
                if nameChanged {
                    try await profile.updateNickname(name)
                }
                switch photoChange {
                case .none: break
                case .upload(let photo): try await profile.uploadPhoto(photo.data, mimeType: photo.mimeType)
                case .delete: try await profile.deletePhoto()
                }
                photoDone = true
            } catch {
                failure = error
            }
            guard let self else { return }
            state.isLoading = false
            // 입력한 이름은 그대로 둔다. 이름이 저장됐으면 기기의 이름이 같아져 바뀐 것이 아니게 된다
            guard let failure else {
                if photoDone { state.selection = .keep }
                effectContinuation.yield(.close)
                return
            }
            state.snackbar = Self.message(for: failure).map { SnackbarMessage($0) }
            // 서버가 사진을 거부했으면(413·415) 같은 사진으로는 다시 실패하므로 고른 것을 버리고 원래 모습으로 돌린다
            if case .api(let api) = failure, api.knownCode == .imageTooLarge || api.knownCode == .imageTypeNotAllowed {
                state.selection = .keep
            }
        }
    }

    /// 사진 오류는 D-147 문구, 나머지는 공통 문구. 세션이 끊긴 오류는 안내 없이 시작 화면으로 간다
    static func message(for error: DataError) -> String? {
        if case .api(let api) = error {
            switch api.knownCode {
            case .imageTooLarge: return String(localized: "profile.photo.tooLarge", bundle: .module)
            case .imageTypeNotAllowed: return String(localized: "profile.photo.badType", bundle: .module)
            default: break
            }
        }
        return error.snackbarMessage
    }

    func waitForWork() async {
        await prepareTask?.value
        await requestTask?.value
    }
}
