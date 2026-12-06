import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController

    let defaultWidth: CGFloat = 1280
    let defaultHeight: CGFloat = 720
    let targetSize: NSSize
    if let visibleFrame = self.screen?.visibleFrame ?? NSScreen.main?.visibleFrame {
      targetSize = NSSize(
        width: min(defaultWidth, visibleFrame.width * 0.9),
        height: min(defaultHeight, visibleFrame.height * 0.9)
      )
    } else {
      targetSize = NSSize(width: defaultWidth, height: defaultHeight)
    }

    self.setContentSize(targetSize)
    self.minSize = NSSize(width: 480, height: 600)
    self.title = "QingSpace"
    self.center()

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
