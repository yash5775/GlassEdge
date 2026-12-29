import EdgeKit
import Foundation

/// Asks lrclib.net for the words of a song. It's free, needs no account, and learns nothing but the name of
/// the song and who sings it.
final class LyricsFinder {
    /// What was found lately, so that a song that is played again isn't asked for again. Only kept until
    /// GlassEdge quits.
    private var known: [Song: Lyrics?] = [:]
    private static let mostKnown = 60

    /// - Parameter songs: What to look for, the most likely first.
    func lyrics(for songs: [Song], duration: Double) async -> Lyrics? {
        guard let first = songs.first else { return nil }
        if let lyrics = known[first] { return lyrics }
        do {
            let lyrics = try await Self.find(songs, duration: duration)
            if known.count >= Self.mostKnown { known = [:] }
            known[first] = .some(lyrics)
            return lyrics
        } catch {
            // Offline, or stopped because the next song has started. That says nothing about this one.
            return nil
        }
    }

    /// Keeps no cookies and nothing on the disk.
    private nonisolated static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 20
        return URLSession(configuration: configuration)
    }()

    @concurrent private nonisolated static func find(_ songs: [Song], duration: Double) async throws -> Lyrics? {
        for song in songs {
            let names = song.artist.isEmpty
                ? ["q": song.title]
                : ["track_name": song.title, "artist_name": song.artist]
            let found = try await records(for: names)
            if let lyrics = LyricsRecord.best(of: found, title: song.title, duration: duration)?.lyrics { return lyrics }
        }
        return nil
    }

    private nonisolated static func records(for names: [String: String]) async throws -> [LyricsRecord] {
        var address = URLComponents(string: "https://lrclib.net/api/search")!
        address.queryItems = names.map { URLQueryItem(name: $0.key, value: $0.value) }
        // A plus sign would arrive as a space.
        address.percentEncodedQuery = address.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        let (data, response) = try await session.data(from: address.url!)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode([LyricsRecord].self, from: data)
    }
}
