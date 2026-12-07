import UIKit
import Capacitor

/// Bridge view controller for Pocket Rescue. Registers the app-local
/// PocketBridge plugin (the iOS counterpart of the Android shell's
/// BillingBridge + Android alarm surface) before the page loads.
class ViewController: CAPBridgeViewController {
    override func capacitorDidLoad() {
        bridge?.registerPluginInstance(PocketBridgePlugin())
    }
}
