import Foundation

/// What the menu bar icon is saying, decided apart from how it is drawn.
struct StatusIconState: Equatable {
    enum Cube: Equatable {
        case ready
        /// Asked to keep the Mac awake, and waiting: on battery, say.
        case held
        case awake, lidClosed
    }

    /// A dot beside the cube, for something that wants a click.
    enum Badge: Equatable { case update, permission }

    let cube: Cube
    let badge: Badge?

    /// The lid-closed hold keeps the Mac up on its own, so it shows whether or
    /// not keep-awake is also on. A missing permission outranks an update: one
    /// stops the app working, the other can wait.
    init(awake: Bool, wanted: Bool, lidClosed: Bool, updateReady: Bool, permissionMissing: Bool) {
        if lidClosed {
            cube = .lidClosed
        } else if awake {
            cube = .awake
        } else {
            cube = wanted ? .held : .ready
        }
        badge = permissionMissing ? .permission : updateReady ? .update : nil
    }
}
