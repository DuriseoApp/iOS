import CoreText
import Foundation

/// 앱에 넣은 글꼴 (tokens `font`): IBM Plex Sans KR 400·500·600·700, IBM Plex Mono 500. SIL OFL 1.1 (`Resources/Fonts/OFL-*.txt`, SCR-SET-05).
/// 파일은 IBM 배포본(woff2)을 TTF 형식으로만 바꾼 것이다(글리프·이름 변경 없음).
public enum DuriseoFonts {
    static let fileNames = [
        "IBMPlexSansKR-Regular", "IBMPlexSansKR-Medium", "IBMPlexSansKR-SemiBold", "IBMPlexSansKR-Bold", "IBMPlexMono-Medium",
    ]

    /// 앱 시작 때 한 번 부른다. 여러 번 불러도 한 번만 등록한다
    public static func register() {
        _ = registration
    }

    private static let registration: Void = {
        for name in fileNames {
            guard let url = Bundle.module.url(forResource: name, withExtension: "ttf")
                ?? Bundle.module.url(forResource: name, withExtension: "ttf", subdirectory: "Fonts") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }()

    /// 등록된 글꼴의 PostScript 이름 (IBM 배포본의 이름 그대로)
    static func postScriptName(family: DuriseoTextStyle.Family, weight: Int) -> String {
        switch family {
        case .mono:
            return "IBMPlexMono-Medm"
        case .sans:
            switch weight {
            case ..<450: return "IBMPlexSansKR"
            case 450..<550: return "IBMPlexSansKR-Medm"
            case 550..<650: return "IBMPlexSansKR-SmBld"
            default: return "IBMPlexSansKR-Bold"
            }
        }
    }
}
