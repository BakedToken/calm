import Foundation

/// The settings file that makes a Mac encrypt its site-name lookups.
public enum DNSProfile {
    /// Uses Quad9 for the whole Mac, once the person approves it in System Settings.
    public static func quad9() throws -> Data {
        let lookups: [String: Any] = [
            "PayloadType": "com.apple.dnsSettings.managed",
            "PayloadVersion": 1,
            "PayloadIdentifier": "dev.calm.probe.lookups.quad9",
            "PayloadUUID": "7B0C9B7E-3C0B-4C52-9D7E-6A1D5C1F0A02",
            "PayloadDisplayName": "Encrypted lookups (Quad9)",
            "DNSSettings": [
                "DNSProtocol": "HTTPS",
                "ServerURL": "https://dns.quad9.net/dns-query",
                "ServerAddresses": ["9.9.9.9", "149.112.112.112", "2620:fe::fe", "2620:fe::9"],
            ] as [String: Any],
        ]
        let profile: [String: Any] = [
            "PayloadType": "Configuration",
            "PayloadVersion": 1,
            "PayloadScope": "System",
            "PayloadIdentifier": "dev.calm.probe.lookups",
            "PayloadUUID": "2E6B2C6A-8C43-4B0F-8C57-0D7B8E5A9F01",
            "PayloadDisplayName": "Calm Probe lookups",
            "PayloadDescription":
                "Encrypts this Mac's site-name lookups with Quad9. It covers the whole Mac. You can remove it at any time.",
            "PayloadContent": [lookups],
        ]
        return try PropertyListSerialization.data(fromPropertyList: profile, format: .xml, options: 0)
    }
}
