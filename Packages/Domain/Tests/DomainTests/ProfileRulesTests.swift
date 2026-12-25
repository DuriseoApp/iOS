import Foundation
import Testing
@testable import Domain

@Suite("프로필 규칙 (FR-AUTH-07, D-146, D-147, D-153)")
struct ProfileRulesTests {
    @Test("D-146 이름은 앞뒤 공백을 지우고 10자에서 멈춘다")
    func name() {
        #expect(ProfileRules.normalizeName("  주코 ") == "주코")
        #expect(!ProfileRules.isNameValid("   "))
        #expect(ProfileRules.nameLength(ProfileRules.limitName(String(repeating: "가", count: 12))) == 10)
    }

    @Test("D-147 형식은 앞 바이트로, 크기는 10MB까지 통과")
    func check() {
        let jpeg = Data([0xFF, 0xD8, 0xFF, 0xE0]) + Data(count: 10)
        let png = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) + Data(count: 10)
        #expect(ProfileRules.check(jpeg) == .ok(mimeType: "image/jpeg"))
        #expect(ProfileRules.check(png) == .ok(mimeType: "image/png"))
        #expect(ProfileRules.check(Data("GIF89a".utf8)) == .badType)
        var big = Data([0xFF, 0xD8, 0xFF])
        big.append(Data(count: ProfileRules.maxBytes - 3))
        #expect(ProfileRules.check(big) == .ok(mimeType: "image/jpeg"))
        big.append(0)
        #expect(ProfileRules.check(big) == .tooLarge)
    }

    @Test("D-153 25MP를 넘으면 비율을 지켜 25MP 안으로")
    func fittedSize() {
        #expect(ProfileRules.fittedSize(width: 4000, height: 3000) == nil)
        let fitted = ProfileRules.fittedSize(width: 8064, height: 6048)
        #expect(fitted != nil)
        if let fitted {
            #expect(fitted.width * fitted.height <= ProfileRules.maxPixels)
            #expect(abs(Double(fitted.width) / Double(fitted.height) - 8064.0 / 6048.0) < 0.01)
            #expect(fitted.width * fitted.height > 24_900_000)
        }
    }

    @Test("D-148 로그인 계정 줄")
    func accountLabel() {
        func me(guest: Bool, _ providers: [SocialProvider]) -> Me {
            Me(id: "u", accountType: guest ? .guest : .member, nickname: "주코", timeZone: "Asia/Seoul", providers: providers, hasProfileImage: false, profileImageVersion: nil, createdAt: .distantPast,
               space: MeSpace(id: "s", type: .personal, myColor: "pick-orange", partner: nil, togetherColor: nil, startDate: nil, linkedAt: nil, importPending: false, importCounts: nil))
        }
        #expect(ProfileRules.accountLabel(of: me(guest: true, [])) == .guest)
        #expect(ProfileRules.accountLabel(of: me(guest: false, [.kakao])) == .kakao)
        #expect(ProfileRules.accountLabel(of: me(guest: false, [.google, .kakao])) == .both)
    }

    @Test("사진 키는 사진이 있을 때만")
    func photoKey() {
        let me = Me(id: "u", accountType: .member, nickname: "주코", timeZone: "Asia/Seoul", providers: [.google], hasProfileImage: true, profileImageVersion: "v1", createdAt: .distantPast,
                    space: MeSpace(id: "s", type: .couple, myColor: "pick-orange", partner: MePartner(id: "p", nickname: "민지", color: "pick-blue", hasProfileImage: false, profileImageVersion: nil), togetherColor: "pick-purple", startDate: nil, linkedAt: nil, importPending: false, importCounts: nil))
        #expect(ProfilePhotoKey.mine(me) == ProfilePhotoKey(userId: "u", version: "v1"))
        #expect(ProfilePhotoKey.partner(me) == nil)
    }
}
