/// Switches for showing the app to people.
@MainActor
enum Demo {
    /// Every album starts sealed, even ones you have listened to, and they are
    /// sealed again each time the app starts. Set to `false` for the real rule:
    /// only albums you have never listened to are sealed, and each only once.
    static let sealsEveryAlbum = true

    /// Shows on a grey cover why the real one is missing.
    static let explainsMissingCovers = true

    /// The albums peeled since the app started.
    static var peeled = OpenedAlbums()
}
