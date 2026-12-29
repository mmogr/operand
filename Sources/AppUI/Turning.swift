import SwiftUI

/// Which phones turn the app as they are turned: one that folds does, and any
/// other keeps it upright. Both are iPhones, so `Info.plist` cannot say which.
///
/// The system says that a phone has a hinge, but only once the app is on screen
/// and in use, and it wants to know before the first frame which ways up the app
/// may be. So the shape of the screen answers until then.
enum Turning {
    /// Whether a phone with a screen of `size`, either way up, is taken for one
    /// that folds before it is known to have a hinge. The screens of an iPhone Duo
    /// are under one and a half times as long as wide, closed and open, and that of
    /// every other iPhone is over one and three quarters.
    static func isShapedToFold(_ size: CGSize) -> Bool {
        max(size.width, size.height) < 1.6 * min(size.width, size.height)
    }
}

#if os(iOS)
    /// Gives each scene of the app the delegate that says which ways up it may be.
    /// SwiftUI has a delegate of its own there, which passes on to this one what
    /// the system tells it and asks it.
    public final class TurningDelegate: NSObject, UIApplicationDelegate {
        public func application(
            _ application: UIApplication, configurationForConnecting session: UISceneSession,
            options: UIScene.ConnectionOptions
        ) -> UISceneConfiguration {
            let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
            configuration.delegateClass = TurningScene.self
            return configuration
        }
    }

    final class TurningScene: NSObject, UIWindowSceneDelegate {
        /// Whether the system has told of a hinge, which it does whatever the
        /// hinge's angle. A phone that has one keeps it, so this is never undone.
        private var hasHinge = false
        private var hinge: UIHingeInteraction?

        /// Every way is what the system takes with no answer here. It leaves out
        /// upside down by itself.
        func supportedInterfaceOrientations(for scene: UIWindowScene) -> UIInterfaceOrientationMask {
            hasHinge || Turning.isShapedToFold(scene.screen.bounds.size) ? .all : .portrait
        }

        /// The hinge is asked after from here and no sooner: a phone on its side
        /// that is let turn the app before the app is in use leaves it drawn upright.
        func sceneDidBecomeActive(_ scene: UIScene) {
            guard let scene = scene as? UIWindowScene else { return }
            if hinge == nil, let window = scene.windows.first {
                let interaction = UIHingeInteraction { [weak self, weak window] _, update in
                    guard let self, update.hinge != nil, !hasHinge else { return }
                    hasHinge = true
                    window?.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
                }
                window.addInteraction(interaction)
                hinge = interaction
            }
            #if DEBUG
                // The simulator of an iPhone Duo does not tell the app that it is
                // turned, so a test of touch has the app ask the system to turn it,
                // which it does only where the app may be so.
                if ProcessInfo.processInfo.environment["OPERAND_TURNED"] != nil {
                    scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight))
                }
            #endif
        }
    }
#endif
