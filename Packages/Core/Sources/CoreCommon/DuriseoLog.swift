import OSLog

/// 앱 로그 (OSLog). Release 빌드에서는 토큰·개인 정보를 남기지 않는다 (NFR-SEC-01, 루트 CLAUDE.md 규칙 5).
public enum DuriseoLog {
    public static let subsystem = "com.duriseo.ios"
    public static let app = Logger(subsystem: subsystem, category: "app")
    public static let network = Logger(subsystem: subsystem, category: "network")
    public static let database = Logger(subsystem: subsystem, category: "database")
    public static let ads = Logger(subsystem: subsystem, category: "ads")
}
