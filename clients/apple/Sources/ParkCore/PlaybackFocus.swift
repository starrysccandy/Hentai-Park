import Foundation

#if os(iOS)
  import AVFAudio
#endif

@MainActor public protocol PlaybackOwner: AnyObject {
  func interrupt()
}

public extension Notification.Name {
  static let parkPlaybackFocusClaimed = Notification.Name("park.playback.focus.claimed")
}

@MainActor public final class PlaybackFocus {
  public static let shared = PlaybackFocus()
  private weak var owner: (any PlaybackOwner)?
  private var managesAudioSession = false
  private init() {}

  public func claim(_ next: any PlaybackOwner, spoken: Bool) throws {
    guard owner !== next else { return }
    let previous = owner
    owner = next
    previous?.interrupt()
    managesAudioSession = true
    #if os(iOS)
      let session = AVAudioSession.sharedInstance()
      do {
        try session.setCategory(.playback, mode: spoken ? .spokenAudio : .moviePlayback)
        try session.setActive(true)
      } catch {
        release(next)
        throw error
      }
    #endif
    if owner === next { NotificationCenter.default.post(name:.parkPlaybackFocusClaimed,object:next) }
  }

  public func claimWeb(_ next: any PlaybackOwner) {
    guard owner !== next else { return }
    let previous = owner
    owner = next
    previous?.interrupt()
    endAudioSession()
    if owner === next { NotificationCenter.default.post(name:.parkPlaybackFocusClaimed,object:next) }
  }

  public func release(_ current: any PlaybackOwner) {
    guard owner === current else { return }
    owner = nil
    endAudioSession()
  }

  private func endAudioSession() {
    guard managesAudioSession else { return }
    managesAudioSession = false
    #if os(iOS)
      try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    #endif
  }
}
