import AppKit

@MainActor
enum Sound {
    static let copied = sound(at: "/System/Library/Sounds/Tink.aiff", volume: 0.4)
    static let awakeStarted = sound(at: "/System/Library/Sounds/Pop.aiff", volume: 1)
    static let awakeEnded =
        sound(at: awakeEndedPath, volume: 1) ?? sound(at: "/System/Library/Sounds/Hero.aiff", volume: 1)

    // This folder is private to macOS, so a later version can move the file.
    private static let awakeEndedPath =
        "/System/Library/PrivateFrameworks/ToneLibrary.framework/Versions/A/Resources/AlertTones/Modern/Circles.m4r"

    private static func sound(at path: String, volume: Float) -> NSSound? {
        guard let sound = NSSound(contentsOfFile: path, byReference: true) else {
            logger.error("Sound could not be loaded: \(path, privacy: .public)")
            return nil
        }
        sound.volume = volume
        return sound
    }
}

extension NSSound {
    func restart() {
        stop()
        play()
    }
}
