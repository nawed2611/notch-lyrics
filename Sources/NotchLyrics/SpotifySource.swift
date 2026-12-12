import Foundation

/// Reads playback state from the Spotify desktop app via AppleScript.
struct SpotifySource: PlaybackSource {
    let name = "Spotify"

    private static let script = """
    if application id "com.spotify.client" is not running then return ""
    tell application id "com.spotify.client"
        if player state is stopped then return ""
        set t to name of current track
        set a to artist of current track
        set al to album of current track
        set p to player position
        set d to (duration of current track) / 1000
        set i to id of current track
        set s to player state as string
        set art to artwork url of current track
        return t & "|||" & a & "|||" & al & "|||" & p & "|||" & d & "|||" & i & "|||" & s & "|||" & art
    end tell
    """

    func fetch() -> NowPlayingInfo? {
        guard let raw = ScriptTarget.spotify.run(Self.script), !raw.isEmpty else { return nil }
        let parts = raw.components(separatedBy: "|||")
        guard parts.count >= 7,
              let pos = Double(parts[3].replacingOccurrences(of: ",", with: ".")),
              let dur = Double(parts[4].replacingOccurrences(of: ",", with: "."))
        else { return nil }
        let artURL = parts.count >= 8 ? parts[7] : ""
        return NowPlayingInfo(
            id: "spotify:" + parts[5].replacingOccurrences(of: "spotify:track:", with: ""),
            title: parts[0],
            artist: parts[1],
            album: parts[2],
            duration: dur,
            elapsedAtCapture: pos,
            captureTimestamp: Date(),
            isPlaying: parts[6] == "playing",
            artworkData: nil,
            artworkURL: artURL.isEmpty ? nil : artURL,
            sourceName: name,
            kind: .music,
            spotifyTrackID: spotifyTrackID(from: parts[5])
        )
    }
}

enum AppleScriptRunner {
    static func run(_ source: String) -> String? {
        runReportingError(source).value
    }

    /// The result, or nil and the script's error number.
    static func runReportingError(_ source: String) -> (value: String?, errorNumber: Int?) {
        var error: NSDictionary?
        guard let script = NSAppleScript(source: source) else { return (nil, nil) }
        let descriptor = script.executeAndReturnError(&error)
        if let error {
            return (nil, error[NSAppleScript.errorNumber] as? Int)
        }
        return (descriptor.stringValue, nil)
    }
}
